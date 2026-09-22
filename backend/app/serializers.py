"""Turning ORM rows into API payloads.

Kept out of the endpoints because several of these fields are *derived*
(the agreed price, whether a job matches the caller's services, unread
counts) and deriving them in each endpoint is how two endpoints end up
disagreeing about the same job.
"""

from __future__ import annotations

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models import Bid, Conversation, Job, Message, User
from app.schemas import BidRead, ConversationRead, JobRead, ParticipantRead
from app.services.chat_service import other_participant, unread_message_count
from app.services.job_query_service import pending_offer_counts, provider_category_ids


def participant(user: User | None) -> ParticipantRead | None:
    return None if user is None else ParticipantRead.model_validate(user)


def bid_read(bid: Bid, *, include_provider: bool = True) -> BidRead:
    payload = BidRead.model_validate(bid)
    if include_provider and bid.provider is not None:
        payload.provider = participant(bid.provider)
    else:
        payload.provider = None
    return payload


def job_read(
    job: Job,
    *,
    matches_my_services: bool = False,
    open_offer_count: int = 0,
) -> JobRead:
    payload = JobRead.model_validate(job)
    accepted = job.accepted_bid
    # The agreed price is the accepted offer's amount and nothing else. It
    # stays null while a negotiation is open, so no screen can mistake an
    # asking price for a settled one.
    payload.agreed_amount = accepted.amount if accepted is not None else None
    payload.accepted_provider = participant(accepted.provider) if accepted is not None else None
    payload.client = participant(job.client)
    payload.matches_my_services = matches_my_services
    payload.open_offer_count = open_offer_count
    payload.job_done_confirmed = job.payment is not None and job.payment.client_confirmed_at is not None
    payload.payment_received_confirmed = (
        job.payment is not None and job.payment.provider_confirmed_at is not None
    )
    payload.rating_stars = job.rating.stars if job.rating is not None else None
    return payload


def job_reads(
    db: Session,
    jobs: list[Job],
    viewer: User,
    *,
    matches: dict[int, bool] | None = None,
    with_offer_counts: bool = False,
) -> list[JobRead]:
    """Serializes a list of jobs with the per-viewer fields filled in, using
    one aggregate query for the offer counts and one for the viewer's
    categories rather than a query per row."""
    if matches is None:
        mine = provider_category_ids(db, viewer.id)
        matches = {job.id: job.category_id in mine for job in jobs}
    counts = pending_offer_counts(db, [job.id for job in jobs]) if with_offer_counts else {}
    return [
        job_read(
            job,
            matches_my_services=matches.get(job.id, False),
            open_offer_count=counts.get(job.id, 0),
        )
        for job in jobs
    ]


def conversation_read(db: Session, conversation: Conversation, viewer: User) -> ConversationRead:
    payload = ConversationRead.model_validate(conversation)
    payload.other_participant = participant(other_participant(db, conversation, viewer.id))
    job = conversation.job
    if job is not None:
        payload.job_title = job.title
        payload.job_status = job.status
        payload.agreed_amount = job.accepted_bid.amount if job.accepted_bid is not None else None
    payload.unread_count = unread_message_count(db, conversation.id, viewer.id)
    payload.last_message_at = db.scalar(
        select(func.max(Message.created_at)).where(Message.conversation_id == conversation.id)
    )
    return payload
