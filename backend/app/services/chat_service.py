from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models import Conversation, Job, Message, User


def create_conversation_for_job(db: Session, job: Job, provider_id: int) -> Conversation:
    """A conversation is created automatically the moment a bid is accepted
    (see app/services/bid_service.accept_bid) — there is no endpoint to
    open a conversation directly, so one can never exist without a
    legitimate accepted-job relationship between the two participants.

    Returns the existing conversation if one is somehow already there
    (conversations.job_id is unique), so a retried acceptance can't trip
    over its own earlier attempt.
    """
    existing = db.scalar(select(Conversation).where(Conversation.job_id == job.id))
    if existing is not None:
        return existing

    conversation = Conversation(job_id=job.id, client_id=job.client_id, provider_id=provider_id)
    db.add(conversation)
    db.flush()
    return conversation


def post_system_message(db: Session, *, conversation: Conversation, sender_id: int, body: str) -> Message:
    """Record a fact in the thread — the agreed price, a status change.

    Flagged `is_system` so the UI renders it as a notice rather than
    attributing it to a person, and so it is obvious in the data which
    lines the app wrote and which a human typed.
    """
    message = Message(
        conversation_id=conversation.id, sender_id=sender_id, body=body, is_system=True
    )
    db.add(message)
    db.flush()
    return message


def can_access_conversation(conversation: Conversation, user_id: int) -> bool:
    return user_id in (conversation.client_id, conversation.provider_id)


def other_participant(db: Session, conversation: Conversation, viewer_id: int) -> User | None:
    """The person on the *other* side of a thread, from `viewer_id`'s point
    of view.

    This is what the chat header needs, and it is derived from the
    conversation's real participants — which in turn come from the accepted
    bid — so it is correct in both directions (client sees the provider who
    took the job, provider sees the client) without either screen having to
    guess who it is talking to.
    """
    other_id = (
        conversation.provider_id if viewer_id == conversation.client_id else conversation.client_id
    )
    return db.get(User, other_id)


def unread_message_predicates(viewer_id: int) -> tuple:
    """What counts as an unread message for `viewer_id`.

    Defined once because three different queries ask it, and they have to
    agree: your own messages are never unread to you, and a system notice is
    not a message someone sent you — the job-progress notification for the
    same event already covers it, and counting both would light up two dots
    for one thing that happened.
    """
    return (
        Message.sender_id != viewer_id,
        Message.is_system.is_(False),
        Message.read_at.is_(None),
    )


def unread_message_count(db: Session, conversation_id: int, viewer_id: int) -> int:
    return (
        db.scalar(
            select(func.count())
            .select_from(Message)
            .where(Message.conversation_id == conversation_id, *unread_message_predicates(viewer_id))
        )
        or 0
    )


def mark_conversation_read(db: Session, conversation_id: int, viewer_id: int) -> int:
    """Marks the other party's messages in this thread as read, and returns
    how many were newly marked. Called when the viewer actually opens the
    thread — the red dot has to represent something that happened, not a
    widget rebuild."""
    result = db.query(Message).filter(
        Message.conversation_id == conversation_id,
        *unread_message_predicates(viewer_id),
    ).update({Message.read_at: func.now()}, synchronize_session=False)
    return int(result or 0)
