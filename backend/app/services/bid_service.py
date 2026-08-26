from sqlalchemy import update
from sqlalchemy.orm import Session

from app.models import Bid, BidStatus, Job, JobStatus, NotificationType
from app.services.chat_service import create_conversation_for_job
from app.services.notification_service import notify


class InvalidBidTransitionError(Exception):
    def __init__(self, message: str) -> None:
        super().__init__(message)


class JobAlreadyDecidedError(Exception):
    """Raised when a job already has an accepted bid — at most one bid per
    job may ever be accepted."""


def accept_bid(db: Session, job: Job, bid: Bid) -> Bid:
    """Accept `bid` on `job`: the client's counterpart to a provider's offer.

    Sets `job.accepted_bid_id`/`job.status` and `bid.status` atomically via
    conditional UPDATEs (`WHERE ... IS NULL` / `WHERE status = PENDING`)
    rather than a read-modify-write, so two concurrent accept attempts on
    the same job can't both succeed — Postgres re-evaluates each UPDATE's
    WHERE clause against the committed row, so the loser always affects 0
    rows instead of racing past a Python-level `if` check.
    """
    if job.status != JobStatus.BIDS_RECEIVED:
        raise InvalidBidTransitionError(
            f"Cannot accept a bid while the job is {job.status.value}"
        )
    if bid.status != BidStatus.PENDING:
        raise InvalidBidTransitionError(f"Bid is {bid.status.value}, not PENDING")

    job_result = db.execute(
        update(Job)
        .where(Job.id == job.id, Job.accepted_bid_id.is_(None))
        .values(accepted_bid_id=bid.id, status=JobStatus.ACCEPTED)
    )
    if job_result.rowcount == 0:
        raise JobAlreadyDecidedError(f"Job {job.id} already has an accepted bid")

    bid_result = db.execute(
        update(Bid)
        .where(Bid.id == bid.id, Bid.status == BidStatus.PENDING)
        .values(status=BidStatus.ACCEPTED)
    )
    if bid_result.rowcount == 0:
        # Bid changed underneath us between the check above and this UPDATE
        # (e.g. withdrawn) — leave nothing half-applied.
        raise InvalidBidTransitionError("Bid was no longer PENDING when it was accepted")

    # Chat only ever exists for a legitimate accepted-job relationship —
    # created here, in the same transaction as the acceptance, never via a
    # standalone "start a conversation" endpoint.
    create_conversation_for_job(db, job, bid.provider_id)
    notify(
        db,
        user_id=bid.provider_id,
        type=NotificationType.OFFER_ACCEPTED,
        title="Your offer was accepted",
        body=f"Your offer of {bid.amount} on \"{job.title}\" was accepted.",
        reference_id=job.id,
    )

    db.commit()
    db.refresh(job)
    db.refresh(bid)
    return bid


def reject_bid(db: Session, bid: Bid) -> Bid:
    """Reject a single pending bid. Doesn't touch the job or any other bid
    on it — the client can keep considering the rest."""
    result = db.execute(
        update(Bid).where(Bid.id == bid.id, Bid.status == BidStatus.PENDING).values(status=BidStatus.REJECTED)
    )
    if result.rowcount == 0:
        raise InvalidBidTransitionError(f"Bid is {bid.status.value}, not PENDING")

    db.commit()
    db.refresh(bid)
    return bid


def accept_client_offer(db: Session, job: Job, provider_id: int) -> Bid:
    """A provider agreeing to the client's original `offered_amount`,
    without going through a counter-offer round trip. Modeled as creating a
    bid at that exact amount and immediately accepting it, so it reuses
    `accept_bid`'s atomicity rather than duplicating it."""
    if job.status not in (JobStatus.PUBLISHED, JobStatus.BIDS_RECEIVED):
        raise InvalidBidTransitionError(f"Cannot accept the offer while the job is {job.status.value}")

    bid = Bid(job_id=job.id, provider_id=provider_id, amount=job.offered_amount, status=BidStatus.PENDING)
    db.add(bid)
    db.flush()

    if job.status == JobStatus.PUBLISHED:
        job.status = JobStatus.BIDS_RECEIVED
        db.flush()

    return accept_bid(db, job, bid)
