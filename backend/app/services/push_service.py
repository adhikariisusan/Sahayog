"""Sends a real OS push (Firebase Cloud Messaging) alongside the in-app
Notification row notify() already creates.

Direct FCM HTTP v1 calls via `google-auth` + `requests` — no Firebase Admin
SDK, mirroring the exact call this codebase already made for Google
Sign-In (see app/services/google_auth_service.py's docstring for why: no
service-account credential to manage beyond what's strictly needed, no
Firestore/Storage/gRPC pulled in for what is, underneath, one HTTPS POST).

Fires only after the enclosing DB transaction actually commits (see the
`after_commit` listener below) — never before, so a rolled-back action
never produces a push about something that didn't happen. Never raises:
a push is a best-effort side effect, and a misconfigured or unreachable
FCM must not be able to break the request that triggered it.
"""

from __future__ import annotations

import json
import logging

import requests
from google.auth.transport.requests import Request as GoogleAuthRequest
from google.oauth2 import service_account
from sqlalchemy import delete, event, select
from sqlalchemy.orm import Session

from app.config import settings
from app.models import DeviceToken

logger = logging.getLogger(__name__)

_SCOPES = ["https://www.googleapis.com/auth/firebase.messaging"]
_PENDING_KEY = "pending_pushes"


def queue_push(
    db: Session, *, user_id: int, title: str, body: str, reference_id: int | None = None
) -> None:
    """Called from notification_service.notify() — stages a push to
    actually send once this transaction commits. Never sends immediately:
    notify() runs inside the caller's still-open transaction, and a push
    for a change that gets rolled back would be a push about a lie."""
    db.info.setdefault(_PENDING_KEY, []).append(
        {"user_id": user_id, "title": title, "body": body, "reference_id": reference_id}
    )


# ponytail: runs synchronously inside the request that triggered it (FCM's
# HTTP call blocks the response) — fine at this app's current request
# volume and typical 0-1 device tokens per notify() call; move to a
# background task/queue if push volume or FCM latency ever makes this a
# real problem.
@event.listens_for(Session, "after_commit")
def _flush_pending_pushes(session: Session) -> None:
    pending = session.info.pop(_PENDING_KEY, None)
    if not pending:
        return
    if not settings.push_configured:
        return
    for item in pending:
        try:
            _send_to_user(session, **item)
        except Exception:
            logger.exception("Failed to send push notification to user_id=%s", item.get("user_id"))


def _credentials() -> service_account.Credentials:
    info = json.loads(settings.firebase_service_account_json)
    return service_account.Credentials.from_service_account_info(info, scopes=_SCOPES)


def _project_id() -> str:
    return json.loads(settings.firebase_service_account_json)["project_id"]


def _send_to_user(db: Session, *, user_id: int, title: str, body: str, reference_id: int | None) -> None:
    tokens = list(db.scalars(select(DeviceToken).where(DeviceToken.user_id == user_id)))
    if not tokens:
        return

    credentials = _credentials()
    credentials.refresh(GoogleAuthRequest())
    url = f"https://fcm.googleapis.com/v1/projects/{_project_id()}/messages:send"
    headers = {
        "Authorization": f"Bearer {credentials.token}",
        "Content-Type": "application/json",
    }

    dead_token_ids: list[int] = []
    for device in tokens:
        data = {"reference_id": str(reference_id)} if reference_id is not None else {}
        payload: dict = {
            "message": {
                "token": device.token,
                "notification": {"title": title, "body": body},
                "data": data,
            }
        }
        response = requests.post(url, headers=headers, json=payload, timeout=10)
        # FCM returns 404/400 (UNREGISTERED/INVALID_ARGUMENT) for a token
        # the OS has since revoked (app uninstalled, token rotated) — clean
        # those up so this list doesn't grow with dead entries forever.
        if response.status_code in (400, 404):
            dead_token_ids.append(device.id)
        elif response.status_code >= 400:
            logger.warning(
                "FCM send failed for device_token_id=%s: %s %s",
                device.id,
                response.status_code,
                response.text,
            )

    if dead_token_ids:
        db.execute(delete(DeviceToken).where(DeviceToken.id.in_(dead_token_ids)))
        db.commit()
