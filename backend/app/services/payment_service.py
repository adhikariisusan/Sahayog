"""Job closure through the Cash/QR Dual-Handshake settlement.

No payment gateway is integrated. Money changes hands outside the app, and
each side of that exchange gets its own confirmation: the client (seeker)
taps "Job Done" — they received the work and paid for it — and the
provider taps "Payment Received" — the money actually arrived. The job
only closes once BOTH are logged; one side confirming alone leaves it
waiting on the other, not closed.

The shape here is deliberately gateway-ready: a real gateway later means
calling confirm_payment from a webhook with method=GATEWAY and an
external_reference, not redesigning the lifecycle.
"""

from __future__ import annotations

import datetime
import decimal

from sqlalchemy import func, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models import (
    Bid,
    DisputeResolution,
    Job,
    JobPayment,
    JobStatus,
    NotificationType,
    PaymentMethod,
)
from app.services.chat_service import post_system_message
from app.services.job_service import transition_job_status
from app.services.notification_service import notify


class PaymentNotAllowedError(Exception):
    """Confirming payment isn't legal for this job/user right now (HTTP 400/403)."""


class DisputeNotAllowedError(Exception):
    """Raising a dispute isn't legal for this job/user right now (HTTP 400/403)."""


def _money(amount: decimal.Decimal) -> str:
    return f"Rs. {decimal.Decimal(amount).quantize(decimal.Decimal('0.01')):,}"


def _accepted_bid(job: Job) -> Bid:
    """`Job.accepted_bid` is nullable at the schema level (a job with no
    accepted bid yet) — but every function in this file that reads it only
    runs once the job is COMPLETED or DISPUTED, and both are unreachable
    without first passing through ACCEPTED, which is exactly what sets
    this FK (see job_service.ALLOWED_TRANSITIONS). Asserts rather than
    silently handling None so a future change that ever violates this
    invariant fails loudly and specifically here, not as a bare
    AttributeError somewhere downstream — surfaced by mypy flagging
    `job.accepted_bid.x` as `Bid | None` at every call site this replaces."""
    assert job.accepted_bid is not None, (
        f"job {job.id} has no accepted_bid despite being {job.status.value} — "
        "invariant violated (COMPLETED/DISPUTED should be unreachable without one)"
    )
    return job.accepted_bid


def get_payment(db: Session, job_id: int) -> JobPayment | None:
    return db.scalar(select(JobPayment).where(JobPayment.job_id == job_id))


def _get_or_create_payment(db: Session, job: Job) -> JobPayment:
    """The settlement row for this job, creating it — with neither side
    confirmed yet — if this is the first confirmation from either party.

    Safe under concurrency without its own locking: the caller always holds
    `job_service.lock_job`'s row lock on `jobs` for the duration of the
    confirming transaction (see main.py's `_locked_job_or_404`), which
    already serializes every mutating action on this job, this row
    included. The IntegrityError handling below is a last-resort net for
    programmer error, not the primary safety mechanism.
    """
    existing = get_payment(db, job.id)
    if existing is not None:
        return existing

    payment = JobPayment(job_id=job.id, amount=_accepted_bid(job).amount)
    db.add(payment)
    try:
        db.flush()
    except IntegrityError as exc:
        db.rollback()
        again = get_payment(db, job.id)
        if again is not None:
            return again
        raise PaymentNotAllowedError("Unable to confirm right now") from exc
    return payment


def _require_completed(job: Job) -> None:
    if job.status == JobStatus.COMPLETED:
        return
    raise PaymentNotAllowedError(
        "Wait for the provider to mark the work complete before confirming"
        if job.status in (JobStatus.ACCEPTED, JobStatus.IN_PROGRESS)
        else f"Cannot confirm while the job is {job.status.value}"
    )


def _maybe_close(db: Session, job: Job, payment: JobPayment, *, closed_by_id: int) -> None:
    """The only place that performs COMPLETED -> CLOSED. Safe to call after
    either side's confirmation — it only acts once BOTH are actually set,
    so calling it when only one side is in is a no-op."""
    if payment.client_confirmed_at is None or payment.provider_confirmed_at is None:
        return

    transition_job_status(job, JobStatus.CLOSED)

    formatted = _money(payment.amount)
    if job.conversation is not None:
        post_system_message(
            db,
            conversation=job.conversation,
            sender_id=closed_by_id,
            body=f"Both sides confirmed the {formatted} settlement. This job is now closed.",
        )
    # Both parties contributed a confirmation, so both are told it closed —
    # unlike the old single-sided flow, this is no longer news to only one
    # of them.
    for user_id in (job.client_id, _accepted_bid(job).provider_id):
        notify(
            db,
            user_id=user_id,
            type=NotificationType.PAYMENT_CONFIRMED,
            title="Job closed",
            body=f"Both sides confirmed the {formatted} settlement for \"{job.title}\". This job is now closed.",
            reference_id=job.id,
        )


def confirm_job_done(db: Session, job: Job, client_id: int) -> tuple[JobPayment, bool]:
    """The client (seeker) confirming they received the work and paid for
    it — their half of the Dual-Handshake.

    Returns `(payment, created)`. `created` is False when this job's client
    side was already confirmed — a second tap or a retry returns the
    existing record instead of erroring, the same idempotency shape as the
    provider's side always had.
    """
    if job.client_id != client_id:
        raise PaymentNotAllowedError("Only this job's client can confirm it is done")
    _require_completed(job)

    payment = _get_or_create_payment(db, job)
    if payment.client_confirmed_at is not None:
        return payment, False

    db.execute(
        update(JobPayment).where(JobPayment.id == payment.id).values(client_confirmed_at=func.now())
    )
    db.flush()
    db.refresh(payment)

    if payment.provider_confirmed_at is None:
        notify(
            db,
            user_id=_accepted_bid(job).provider_id,
            type=NotificationType.AWAITING_YOUR_CONFIRMATION,
            title="Client confirmed the job is done",
            body=f"The client confirmed \"{job.title}\" is done. Confirm you received payment to close it.",
            reference_id=job.id,
        )
    else:
        _maybe_close(db, job, payment, closed_by_id=client_id)

    db.commit()
    db.refresh(payment)
    db.refresh(job)
    return payment, True


def confirm_payment(
    db: Session,
    job: Job,
    provider_id: int,
    method: PaymentMethod = PaymentMethod.CASH_ON_COMPLETION,
    external_reference: str | None = None,
) -> tuple[JobPayment, bool]:
    """The accepted provider confirming they were paid — their half of the
    Dual-Handshake. Idempotent the same way as `confirm_job_done`.

    The same endpoint is what a real gateway would call later, with
    `method=GATEWAY` and its transaction id — the state transition and the
    record it writes do not change.
    """
    if job.accepted_bid is None or job.accepted_bid.provider_id != provider_id:
        raise PaymentNotAllowedError("Only the provider doing this job can confirm payment")
    _require_completed(job)

    payment = _get_or_create_payment(db, job)
    if payment.provider_confirmed_at is not None:
        return payment, False

    db.execute(
        update(JobPayment)
        .where(JobPayment.id == payment.id)
        .values(provider_confirmed_at=func.now(), method=method, external_reference=external_reference)
    )
    db.flush()
    db.refresh(payment)

    if payment.client_confirmed_at is None:
        notify(
            db,
            user_id=job.client_id,
            type=NotificationType.AWAITING_YOUR_CONFIRMATION,
            title="Provider confirmed payment received",
            body=(
                f"The provider confirmed receiving {_money(payment.amount)} for \"{job.title}\". "
                "Confirm the job is done to close it."
            ),
            reference_id=job.id,
        )
    else:
        _maybe_close(db, job, payment, closed_by_id=provider_id)

    db.commit()
    db.refresh(payment)
    db.refresh(job)
    return payment, True


def raise_dispute(db: Session, job: Job, user_id: int) -> Job:
    """Either party flagging that the other side's claim doesn't match
    reality. Only legal once the job is COMPLETED — before that there is
    nothing settled yet to dispute, and CLOSED/DISPUTED are already past
    the point of raising one.

    Resolved by an admin — see resolve_dispute() below — not automatically.
    This function only records who raised it and tells the other party.
    """
    is_client = job.client_id == user_id
    is_provider = job.accepted_bid is not None and job.accepted_bid.provider_id == user_id
    if not (is_client or is_provider):
        raise DisputeNotAllowedError("Only this job's client or provider can raise a dispute")
    if job.status != JobStatus.COMPLETED:
        raise DisputeNotAllowedError(f"Cannot raise a dispute while the job is {job.status.value}")

    transition_job_status(job, JobStatus.DISPUTED)

    other_user_id = _accepted_bid(job).provider_id if is_client else job.client_id
    if job.conversation is not None:
        post_system_message(
            db,
            conversation=job.conversation,
            sender_id=user_id,
            body="A dispute was raised on this job's settlement.",
        )
    notify(
        db,
        user_id=other_user_id,
        type=NotificationType.DISPUTE_RAISED,
        title="A dispute was raised",
        body=f"A dispute was raised regarding \"{job.title}\".",
        reference_id=job.id,
    )

    db.commit()
    db.refresh(job)
    return job


def resolve_dispute(
    db: Session, job: Job, admin_id: int, outcome: DisputeResolution, note: str
) -> Job:
    """An admin settling a DISPUTED job — the only way one ever moves on
    from there. Only legal while the job is actually DISPUTED.

    CLOSE sides with "this is legitimately done": forces CLOSED directly,
    bypassing the normal both-sides-confirm gate in _maybe_close — that
    gate is exactly the mechanism a dispute means broke down.

    REOPEN sides with "this isn't resolved yet": sends the job back to
    IN_PROGRESS so the two parties can work it out and go through
    settlement again. Any JobPayment confirmations already recorded before
    the dispute are cleared — otherwise a provider who had already
    confirmed payment before things went sideways would find the job
    silently pre-confirmed on their behalf the second time around, without
    ever tapping anything themselves.

    `note` is required either way: an admin overriding two people's account
    of what happened is owed a real explanation, on the record, same as a
    client cancelling a job after hiring someone.
    """
    note = (note or "").strip()
    if not note:
        raise DisputeNotAllowedError("A note is required to resolve a dispute")
    if job.status != JobStatus.DISPUTED:
        raise DisputeNotAllowedError(f"Cannot resolve a dispute while the job is {job.status.value}")

    if outcome == DisputeResolution.REOPEN:
        existing = get_payment(db, job.id)
        if existing is not None:
            db.delete(existing)
            db.flush()

    target_status = JobStatus.CLOSED if outcome == DisputeResolution.CLOSE else JobStatus.IN_PROGRESS
    transition_job_status(job, target_status)
    job.dispute_resolution = outcome
    job.dispute_resolution_note = note
    job.dispute_resolved_at = datetime.datetime.now(datetime.timezone.utc)
    job.dispute_resolved_by_user_id = admin_id

    outcome_line = (
        "Resolved: this job is now closed."
        if outcome == DisputeResolution.CLOSE
        else "Resolved: this job is back in progress — settlement will need to go through again."
    )
    if job.conversation is not None:
        post_system_message(
            db,
            conversation=job.conversation,
            sender_id=admin_id,
            body=f"{outcome_line} Note from the reviewer: “{note}”",
        )
    for user_id in (job.client_id, _accepted_bid(job).provider_id):
        notify(
            db,
            user_id=user_id,
            type=NotificationType.DISPUTE_RESOLVED,
            title="Your dispute was resolved",
            body=f"{outcome_line} \"{job.title}\": {note}",
            reference_id=job.id,
        )

    db.commit()
    db.refresh(job)
    return job
