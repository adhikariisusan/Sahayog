"""Verifies a Google Sign-In ID token from the mobile app.

Mirrors app/services/geocoding_service.py's shape: an external-identity
wrapper gets its own service file, config comes from `Settings`, and a
missing config is a distinct error from the token itself being invalid.

Verification is done directly against Google's own public keys via the
`google-auth` library — no Firebase Admin SDK, no service-account
credential to manage on this backend. See progress-tracker.md's Session
Notes for why this was chosen over the full Firebase stack.
"""
from __future__ import annotations

from google.auth.transport import requests as google_requests
from google.oauth2 import id_token as google_id_token

from app.config import settings


class GoogleSignInNotConfiguredError(Exception):
    """GOOGLE_WEB_CLIENT_ID isn't set (HTTP 503 at the route)."""


class InvalidGoogleTokenError(Exception):
    """The token failed verification, is expired, or its email isn't verified (HTTP 401)."""


def verify_google_id_token(id_token_str: str) -> dict:
    """Returns {"email": str, "full_name": str, "avatar_url": str | None}.

    Raises InvalidGoogleTokenError if the token is malformed/expired/signed
    for a different client, or if Google hasn't verified the email — we're
    trusting this claim in place of a password, so an unverified email is
    not good enough to log in or link an account.
    """
    if not settings.google_signin_configured:
        raise GoogleSignInNotConfiguredError(
            "Google sign-in is not configured — set GOOGLE_WEB_CLIENT_ID before calling /auth/google."
        )

    try:
        claims = google_id_token.verify_oauth2_token(
            id_token_str, google_requests.Request(), audience=settings.google_web_client_id
        )
    except ValueError as exc:
        raise InvalidGoogleTokenError("Invalid Google sign-in token.") from exc

    if not claims.get("email_verified"):
        raise InvalidGoogleTokenError("Google account email is not verified.")

    email = claims.get("email")
    if not email:
        raise InvalidGoogleTokenError("Google sign-in token has no email.")

    return {
        "email": email,
        "full_name": claims.get("name") or email.split("@")[0],
        "avatar_url": claims.get("picture"),
    }
