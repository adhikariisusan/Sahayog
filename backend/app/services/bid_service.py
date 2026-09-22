"""Offer/counter-offer business rules.

Everything that can change who is doing a job, or for how much, lives here.
Three invariants are enforced, in this order of defence:

1. `job_service.lock_job` serializes concurrent requests on the same job.
2. Conditional UPDATEs (`WHERE status = PENDING`, `WHERE accepted_bid_id IS
   NULL`) mean a lost race affects 0 rows instead of racing past a check.
3. Partial unique indexes (see `Bid.__table_args__`) make the invariants
   true of the *data*, not merely of this module — so no future endpoint,
   script or migration can break them either.

The rule that matters most: submitting a counter-offer NEVER accepts
anything. A price becomes binding only when the other party explicitly
agrees, and the amount that becomes binding is the amount on the accepted
bid — never the job's original asking price.
"""

from __future__ import annotations

import decimal

from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models import Bid, BidStatus, Job, JobStatus, NotificationType, User
from app.services.chat_service import create_conversation_for_job, post_system_message
from app.services.job_service import is_open_for_bids, transition_job_status
from app.services.notification_service import notify


class InvalidBidTransitionError(Exception):
    """The requested change is not legal from the current state (HTTP 400)."""


class JobAlreadyDecidedError(Exception):
    """Someone else already settled this job (HTTP 409). At most one bid per
    job may ever be accepted."""


class BidConflictError(Exception):
    """A concurrent request beat this one to the same slot (HTTP 409)."""


def _money(value: decimal.Decimal) -> str:
    """Render an amount the way both notifications and chat should show it,
    so the number a user sees never depends on which surface showed it."""
    return f"Rs. {decimal.Decimal(value).quantize(decimal.Decimal('0.01')):,}"


def _normalized_note(note: str | None) -> str | None:
    if note is None:
        return None
    stripped = note.strip()
    return stripped or None


def _pending_bid_for(db: Session, job_id: int, provider_id: int) -> Bid | None:
    return db.scalar(
        select(Bid).where(
            Bid.job_id == job_id,
            Bid.provider_id == provider_id,
            Bid.status == BidStatus.PENDING,
        )
    )


def _accepted_bid_for(db: Session, job_id: int, provider_id: int) -> Bid | None:
    return db.scalar(
        select(Bid).where(
            Bid.job_id == job_id,
            Bid.provider_id == provider_id,
            Bid.status == BidStatus.ACCEPTED,
        )
    )


def submit_offer(
    db: Session,
    job: Job,
    provider_id: int,
    amount: decimal.Decimal,
    note: str | None = None,
) -> tuple[Bid, bool]:
    """Submit or revise one provider's offer on a job.

    Returns `(bid, created)`. `created` is False when the request was a
    duplicate of the offer already standing — the same amount and the same
    note — in which case the existing row is returned untouched and no
    second notification is sent. That makes a double tap, a retry after a
    network timeout, and a resubmit from a stale screen all no-ops instead
    of a pile of identical offers.

    A *different* amount or note supersedes the provider's previous offer in
    the same transaction that inserts the replacement, so the provider still
    has exactly one live offer afterwards.

    This function never accepts anything and never changes the agreed price.
    It only ever leaves a PENDING bid behind.
    """
    if job.client_id == provider_id:
        raise InvalidBidTransitionError("You cannot make an offer on your own job")
    if not is_open_for_bids(job):
        raise InvalidBidTransitionError(
            f"This job is no longer open for offers (it is {job.status.value})"
        )
    if amount <= 0:
        raise InvalidBidTransitionError("Offer amount must be greater than zero")

    note = _normalized_note(note)
    existing = _pending_bid_for(db, job.id, provider_id)
    if existing is not None:
        if existing.amount == amount and existing.note == note:
            return existing, False

        superseded = db.execute(
            update(Bid)
            .where(Bid.id == existing.id, Bid.status == BidStatus.PENDING)
            .values(status=BidStatus.SUPERSEDED)
        )
        # `.rowcount` is real at runtime — `Session.execute(update(...))`
        # returns a `CursorResult` — but mypy only sees `execute()`'s
        # declared `Result[Any]` return type, which doesn't expose it.
        # Every `.rowcount` check in this file is this same false
        # positive; only commented once, here.
        if superseded.rowcount == 0:  # type: ignore[attr-defined]
            # Something else settled that bid between the read and here.
            raise BidConflictError("Your previous offer changed — reload and try again")

    bid = Bid(job_id=job.id, provider_id=provider_id, amount=amount, note=note, status=BidStatus.PENDING)
    db.add(bid)
    try:
        db.flush()
    except IntegrityError as exc:
        # uq_bids_one_pending_per_provider_job: a concurrent request for the
        # same provider+job got there first. The database, not this code, is
        # what guarantees there is only ever one.
        db.rollback()
        raise BidConflictError("You already have an offer on this job") from exc

    if job.status == JobStatus.PUBLISHED:
        transition_job_status(job, JobStatus.BIDS_RECEIVED)

    is_counter = amount != job.offered_amount
    body = (
        f"A provider offered to do \"{job.title}\" for {_money(amount)} "
        f"instead of your {_money(job.offered_amount)}."
        if is_counter
        else f"A provider offered to do \"{job.title}\" for your asking price of {_money(amount)}."
    )
    if note:
        body = f"{body} They said: “{note}”"

    notify(
        db,
        user_id=job.client_id,
        type=(
            NotificationType.COUNTER_OFFER_RECEIVED if is_counter else NotificationType.OFFER_RECEIVED
        ),
        title="New counter-offer" if is_counter else "New offer",
        # Spelled out rather than "your offer was accepted"-shaped copy: a
        # counter-offer is a *proposal*, and nothing about the job has been
        # decided by it.
        body=body,
        reference_id=job.id,
    )

    db.commit()
    db.refresh(bid)
    db.refresh(job)
    return bid, True


def accept_bid(db: Session, job: Job, bid: Bid, accepted_by_id: int) -> Bid:
    """Settle a job on `bid` — the point at which a price becomes binding.

    `accepted_by_id` is whoever performed the acceptance; it decides who
    gets told what, and it is the only thing that differs between "the
    client accepted a provider's counter-offer" and "a provider took the job
    at the client's asking price". Both end in exactly the same persisted
    state: job.accepted_bid_id set, that bid ACCEPTED, every other live
    offer on the job REJECTED, a conversation opened, and a system message
    recording the amount that was actually agreed.
    """
    if job.status != JobStatus.BIDS_RECEIVED:
        raise InvalidBidTransitionError(f"Cannot accept an offer while the job is {job.status.value}")
    if bid.status != BidStatus.PENDING:
        raise InvalidBidTransitionError(f"This offer is {bid.status.value}, not PENDING")

    job_result = db.execute(
        update(Job)
        .where(Job.id == job.id, Job.accepted_bid_id.is_(None))
        .values(accepted_bid_id=bid.id, status=JobStatus.ACCEPTED)
    )
    if job_result.rowcount == 0:  # type: ignore[attr-defined]
        raise JobAlreadyDecidedError("This job has already been taken")

    bid_result = db.execute(
        update(Bid)
        .where(Bid.id == bid.id, Bid.status == BidStatus.PENDING)
        .values(status=BidStatus.ACCEPTED)
    )
    if bid_result.rowcount == 0:  # type: ignore[attr-defined]
        raise InvalidBidTransitionError("This offer was no longer pending when it was accepted")

    # Every other live offer on this job is now dead. Leaving them PENDING
    # was what let other providers keep seeing "waiting for the client" on a
    # job that had already been given away — and what would have let a
    # second acceptance look plausible from a stale screen.
    losers = list(
        db.scalars(
            select(Bid).where(
                Bid.job_id == job.id, Bid.status == BidStatus.PENDING, Bid.id != bid.id
            )
        )
    )
    if losers:
        db.execute(
            update(Bid)
            .where(Bid.job_id == job.id, Bid.status == BidStatus.PENDING, Bid.id != bid.id)
            .values(status=BidStatus.REJECTED)
        )
        for loser in losers:
            notify(
                db,
                user_id=loser.provider_id,
                type=NotificationType.OFFER_REJECTED,
                title="Job taken by someone else",
                body=f"\"{job.title}\" was given to another provider.",
                reference_id=job.id,
            )

    # Chat only ever exists for a legitimate accepted-job relationship —
    # created here, in the same transaction as the acceptance, never via a
    # standalone "start a conversation" endpoint.
    conversation = create_conversation_for_job(db, job, bid.provider_id)
    agreed = _money(bid.amount)
    post_system_message(
        db,
        conversation=conversation,
        sender_id=accepted_by_id,
        # The single sentence both sides read first. It states the amount
        # that was actually agreed, which is the accepted bid's amount — not
        # the job's original asking price.
        body=f"Agreed price: {agreed}. You can now message each other about \"{job.title}\".",
    )
    if bid.note:
        post_system_message(
            db,
            conversation=conversation,
            sender_id=accepted_by_id,
            body=f"Provider's note on this price: “{bid.note}”",
        )

    if accepted_by_id == job.client_id:
        notify(
            db,
            user_id=bid.provider_id,
            type=NotificationType.OFFER_ACCEPTED,
            title="Your offer was accepted",
            body=f"The client accepted your offer of {agreed} for \"{job.title}\".",
            reference_id=job.id,
        )
    else:
        notify(
            db,
            user_id=job.client_id,
            type=NotificationType.JOB_ACCEPTED,
            title="A provider took your job",
            body=f"A provider accepted \"{job.title}\" at {agreed}.",
            reference_id=job.id,
        )

    db.commit()
    db.refresh(job)
    db.refresh(bid)
    return bid


def reject_bid(db: Session, job: Job, bid: Bid) -> Bid:
    """The client declining one offer. Doesn't touch the job or any other
    offer on it — the client can keep considering the rest, and the provider
    is free to send a revised offer afterwards.

    Idempotent: rejecting an already-rejected offer returns it unchanged
    rather than failing, so a double tap or a retry is harmless.
    """
    if bid.status == BidStatus.REJECTED:
        return bid
    if bid.status != BidStatus.PENDING:
        raise InvalidBidTransitionError(f"This offer is {bid.status.value}, not PENDING")

    result = db.execute(
        update(Bid)
        .where(Bid.id == bid.id, Bid.status == BidStatus.PENDING)
        .values(status=BidStatus.REJECTED)
    )
    if result.rowcount == 0:  # type: ignore[attr-defined]
        raise InvalidBidTransitionError("This offer was no longer pending")

    notify(
        db,
        user_id=bid.provider_id,
        type=NotificationType.OFFER_REJECTED,
        title="Offer declined",
        body=f"The client declined your offer of {_money(bid.amount)} for \"{job.title}\".",
        reference_id=job.id,
    )

    db.commit()
    db.refresh(bid)
    return bid


def withdraw_bid(db: Session, job: Job, bid: Bid) -> Bid:
    """The provider retracting their own offer. Doesn't touch the job or any
    other offer on it — the job stays open for other providers exactly as
    it would if this offer had never been made.

    Idempotent: withdrawing an already-withdrawn offer returns it unchanged
    rather than failing, so a double tap or a retry is harmless. Unlike a
    revised offer (see submit_offer, which SUPERSEDES the old one), a
    withdrawal leaves nothing behind — the provider is free to submit a
    fresh offer afterwards, which the partial unique index on PENDING bids
    allows since this one is no longer PENDING.
    """
    if bid.status == BidStatus.WITHDRAWN:
        return bid
    if bid.status != BidStatus.PENDING:
        raise InvalidBidTransitionError(f"This offer is {bid.status.value}, not PENDING")

    result = db.execute(
        update(Bid)
        .where(Bid.id == bid.id, Bid.status == BidStatus.PENDING)
        .values(status=BidStatus.WITHDRAWN)
    )
    if result.rowcount == 0:  # type: ignore[attr-defined]
        raise InvalidBidTransitionError("This offer was no longer pending")

    notify(
        db,
        user_id=job.client_id,
        type=NotificationType.OFFER_WITHDRAWN,
        title="An offer was withdrawn",
        body=f"A provider withdrew their offer of {_money(bid.amount)} for \"{job.title}\".",
        reference_id=job.id,
    )

    db.commit()
    db.refresh(bid)
    return bid


def accept_client_offer(db: Session, job: Job, provider_id: int) -> tuple[Bid, bool]:
    """A provider taking the job at the client's own asking price.

    Returns `(bid, created)`; `created` is False when this provider had
    already been accepted on this job, which makes a repeated tap return the
    existing acceptance instead of erroring or double-booking.

    If the provider has a live counter-offer, taking the asking price
    retires that counter-offer in the same transaction — otherwise the
    provider would be simultaneously asking for two different prices, and
    the client's screen would show a pending negotiation on a job that was
    already settled.
    """
    if job.client_id == provider_id:
        raise InvalidBidTransitionError("You cannot accept your own job")

    already = _accepted_bid_for(db, job.id, provider_id)
    if already is not None and job.accepted_bid_id == already.id:
        return already, False

    if job.accepted_bid_id is not None:
        # Someone else got there first — a genuine conflict, not a mistake by
        # this caller.
        raise JobAlreadyDecidedError("This job has already been taken")
    if not is_open_for_bids(job):
        # The job was never open to begin with (still a draft) or has moved
        # past bidding — the request itself is invalid, not in conflict.
        raise InvalidBidTransitionError(
            f"This job is not open for offers (it is {job.status.value})"
        )

    existing = _pending_bid_for(db, job.id, provider_id)
    if existing is not None:
        if existing.amount == job.offered_amount:
            # Their live offer already *is* the asking price — accept that
            # exact row rather than inserting a duplicate of it.
            if job.status == JobStatus.PUBLISHED:
                transition_job_status(job, JobStatus.BIDS_RECEIVED)
                db.flush()
            return accept_bid(db, job, existing, provider_id), True

        superseded = db.execute(
            update(Bid)
            .where(Bid.id == existing.id, Bid.status == BidStatus.PENDING)
            .values(status=BidStatus.SUPERSEDED)
        )
        if superseded.rowcount == 0:  # type: ignore[attr-defined]
            raise BidConflictError("Your offer changed — reload and try again")
        db.flush()

    bid = Bid(
        job_id=job.id,
        provider_id=provider_id,
        amount=job.offered_amount,
        status=BidStatus.PENDING,
    )
    db.add(bid)
    try:
        db.flush()
    except IntegrityError as exc:
        db.rollback()
        raise BidConflictError("You already have an offer on this job") from exc

    if job.status == JobStatus.PUBLISHED:
        transition_job_status(job, JobStatus.BIDS_RECEIVED)
        db.flush()

    return accept_bid(db, job, bid, provider_id), True


def visible_bids_for(db: Session, job: Job, viewer: User) -> list[Bid]:
    """Which offers on a job a given user is allowed to see.

    The client sees every offer — they are choosing between them. A provider
    sees only their own: a competitor's price is not theirs to read, and the
    endpoint previously returned the whole list to any authenticated user.
    """
    query = select(Bid).where(Bid.job_id == job.id).order_by(Bid.created_at)
    if viewer.id != job.client_id:
        query = query.where(Bid.provider_id == viewer.id)
    return list(db.scalars(query))


def reject_all_pending_bids_for_cancelled_job(db: Session, job: Job) -> None:
    """The other half of cancelling a job: every live offer on it is now
    moot. Mirrors accept_bid's cascade to the losing bids — same shape,
    different cause, so a different notification (a cancelled job is not
    "someone else was chosen").

    Only ever called from job.py's cancel route, after the job itself has
    already moved to CANCELLED — a job with an accepted bid has none left
    PENDING to cascade (see accept_bid), so this is only meaningful for a
    pre-accept cancellation.
    """
    pending = list(db.scalars(select(Bid).where(Bid.job_id == job.id, Bid.status == BidStatus.PENDING)))
    if not pending:
        return

    db.execute(
        update(Bid).where(Bid.job_id == job.id, Bid.status == BidStatus.PENDING).values(
            status=BidStatus.REJECTED
        )
    )
    for bid in pending:
        notify(
            db,
            user_id=bid.provider_id,
            type=NotificationType.JOB_CANCELLED,
            title="Job cancelled",
            body=f"The client cancelled \"{job.title}\". Your offer no longer applies.",
            reference_id=job.id,
        )
