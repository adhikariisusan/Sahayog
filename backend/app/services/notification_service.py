from sqlalchemy.orm import Session

from app.models import Notification, NotificationType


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
    return notification
