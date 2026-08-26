from sqlalchemy.orm import Session

from app.models import Conversation, Job


def create_conversation_for_job(db: Session, job: Job, provider_id: int) -> Conversation:
    """A conversation is created automatically the moment a bid is accepted
    (see app/services/bid_service.accept_bid) — there is no endpoint to
    open a conversation directly, so one can never exist without a
    legitimate accepted-job relationship between the two participants."""
    conversation = Conversation(job_id=job.id, client_id=job.client_id, provider_id=provider_id)
    db.add(conversation)
    db.flush()
    return conversation


def can_access_conversation(conversation: Conversation, user_id: int) -> bool:
    return user_id in (conversation.client_id, conversation.provider_id)
