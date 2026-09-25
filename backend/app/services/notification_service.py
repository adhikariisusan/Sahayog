"""Notifications, and the read-state that the app's red dots are made of.

A dot is only honest if it stands for a row in this table: something
actually happened, it is addressed to this user, and it has not been read
yet. That makes it survive a restart, disappear only when the user really
looked, and never leak across accounts — none of which a widget-local
boolean can promise.
"""

from __future__ import annotations

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models import Notification, NotificationType
from app.services.push_service import queue_push

# Notification types that are *about a job's progress*, as opposed to chat
# traffic. The job-level dot in the UI counts these; the Messages tab's
# count comes from unread messages themselves (see chat_service), so a new
# message never lights up two different dots for the same event.
JOB_EVENT_TYPES: frozenset[NotificationType] = frozenset(
    {
        NotificationType.OFFER_RECEIVED,
        NotificationType.COUNTER_OFFER_RECEIVED,
        NotificationType.OFFER_ACCEPTED,
        NotificationType.OFFER_REJECTED,
        NotificationType.JOB_ACCEPTED,
        NotificationType.JOB_STARTED,
        NotificationType.JOB_COMPLETED,
        NotificationType.PAYMENT_CONFIRMED,
    }
)


def notify(
    db: Session,
    *,
    user_id: int,
    type: NotificationType,
    title: str,
    body: str,
    reference_id: int | None = None,
) -> Notification:
    notification = Notification(
        user_id=user_id, type=type, title=title, body=body, reference_id=reference_id
    )
    db.add(notification)
    db.flush()
    # Staged, not sent — see push_service.queue_push's docstring for why a
    # real OS push waits for this transaction to actually commit.
    queue_push(db, user_id=user_id, title=title, body=body, reference_id=reference_id)
    return notification


def unread_count(db: Session, user_id: int) -> int:
    return (
        db.scalar(
            select(func.count())
            .select_from(Notification)
            .where(Notification.user_id == user_id, Notification.is_read.is_(False))
        )
        or 0
    )


def unread_counts_by_job(db: Session, user_id: int) -> dict[int, int]:
    """Unread job-progress notifications grouped by the job they refer to —
    what the per-job dot on a job card is drawn from."""
    rows = db.execute(
        select(Notification.reference_id, func.count())
        .where(
            Notification.user_id == user_id,
            Notification.is_read.is_(False),
            Notification.reference_id.is_not(None),
            Notification.type.in_(JOB_EVENT_TYPES),
        )
        .group_by(Notification.reference_id)
    ).all()
    return {int(job_id): int(count) for job_id, count in rows if job_id is not None}


def mark_read(
    db: Session,
    *,
    user_id: int,
    notification_ids: list[int] | None = None,
    job_id: int | None = None,
    types: frozenset[NotificationType] | None = None,
    all_for_user: bool = False,
) -> int:
    """Mark this user's notifications read, scoped by whichever selector was
    given, and return how many were newly marked.

    Always filtered by `user_id`, so no request can clear (or read) another
    account's state, whichever selector it passes.
    """
    query = db.query(Notification).filter(
        Notification.user_id == user_id, Notification.is_read.is_(False)
    )
    if notification_ids:
        query = query.filter(Notification.id.in_(notification_ids))
    elif job_id is not None:
        query = query.filter(Notification.reference_id == job_id)
    elif not all_for_user:
        return 0

    if types is not None:
        # Opening a chat clears chat notifications, not the "you have a new
        # counter-offer" dot on the same job — those are different things
        # the user has to see separately.
        query = query.filter(Notification.type.in_(types))

    updated = query.update({Notification.is_read: True}, synchronize_session=False)
    return int(updated or 0)
