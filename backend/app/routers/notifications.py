from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Conversation, Message, Notification, User
from app.schemas import (
    NotificationRead,
    NotificationReadRequest,
    NotificationSummaryRead,
)
from app.security import get_current_user
from app.services.chat_service import unread_message_predicates
from app.services.notification_service import (
    mark_read,
    unread_count,
    unread_counts_by_job,
)

router = APIRouter(tags=["notifications"])


@router.get("/notifications", response_model=list[NotificationRead])
def list_notifications(
    unread_only: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Notification]:
    query = select(Notification).where(Notification.user_id == current_user.id)
    if unread_only:
        query = query.where(Notification.is_read.is_(False))
    return list(db.scalars(query.order_by(Notification.created_at.desc(), Notification.id.desc())))


@router.get("/notifications/summary", response_model=NotificationSummaryRead)
def get_notification_summary(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> NotificationSummaryRead:
    """Everything the app's unread indicators are drawn from, in one call.

    Server-side and scoped to `current_user`, which is what makes a red dot
    survive a restart, disappear only when something was genuinely read, and
    never carry over from the account that was signed in before.
    """
    unread_messages = (
        db.scalar(
            select(func.count())
            .select_from(Message)
            .join(Conversation, Conversation.id == Message.conversation_id)
            .where(
                (Conversation.client_id == current_user.id)
                | (Conversation.provider_id == current_user.id),
                *unread_message_predicates(current_user.id),
            )
        )
        or 0
    )
    return NotificationSummaryRead(
        unread_total=unread_count(db, current_user.id),
        unread_messages=int(unread_messages),
        unread_by_job={str(k): v for k, v in unread_counts_by_job(db, current_user.id).items()},
    )


@router.post("/notifications/read", response_model=NotificationSummaryRead)
def mark_notifications_read(
    payload: NotificationReadRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> NotificationSummaryRead:
    """Mark notifications read — by id, by the job they refer to, or all of
    them — and return the refreshed summary so the caller's indicators come
    straight from the server rather than from a local guess about what it
    just changed.

    Always scoped to the caller, so no request can clear another account's
    state. Idempotent: marking read twice changes nothing the second time.
    """
    if mark_read(
        db,
        user_id=current_user.id,
        notification_ids=payload.notification_ids or None,
        job_id=payload.job_id,
        all_for_user=payload.all,
    ):
        db.commit()
    return get_notification_summary(db=db, current_user=current_user)


@router.post("/notifications/{notification_id}/read", response_model=NotificationRead)
def mark_notification_read(
    notification_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Notification:
    notification = db.get(Notification, notification_id)
    if notification is None or notification.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Notification not found")
    notification.is_read = True
    db.commit()
    db.refresh(notification)
    return notification
