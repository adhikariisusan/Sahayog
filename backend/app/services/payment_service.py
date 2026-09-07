"""Job closure through payment confirmation.

No payment gateway is integrated. Money changes hands outside the app and
the provider — the party who knows whether they were actually paid —
confirms receipt. That confirmation, and only that confirmation, closes the
job.

The shape here is deliberately gateway-ready: `confirm_payment` writes a
JobPayment row and performs the COMPLETED -> CLOSED transition. Wiring a
real gateway later means calling this from a webhook with
`method=GATEWAY` and an `external_reference`, not redesigning the
lifecycle.
"""

from __future__ import annotations

import decimal

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models import Job, JobPayment, JobStatus, NotificationType, PaymentMethod
from app.services.chat_service import post_system_message
from app.services.job_service import transition_job_status
from app.services.notification_service import notify


class PaymentNotAllowedError(Exception):
    """Confirming payment isn't legal for this job/user right now (HTTP 400)."""


def get_payment(db: Session, job_id: int) -> JobPayment | None:
    return db.scalar(select(JobPayment).where(JobPayment.job_id == job_id))


def confirm_payment(
    db: Session,
    job: Job,
    provider_id: int,
    method: PaymentMethod = PaymentMethod.CASH_ON_COMPLETION,
    external_reference: str | None = None,
) -> tuple[JobPayment, bool]:
    """The accepted provider confirming they were paid, which closes the job.

    Returns `(payment, created)`. `created` is False when this job was
    already confirmed — a second tap, a retry after a timeout or a stale
    screen returns the original record instead of recording a second
    payment. `job_payments.job_id` is unique, so that is true even if two
    requests arrive at the same instant.
    """
    if job.accepted_bid is None or job.accepted_bid.provider_id != provider_id:
        raise PaymentNotAllowedError("Only the provider doing this job can confirm payment")

    existing = get_payment(db, job.id)
    if existing is not None:
        return existing, False

    if job.status != JobStatus.COMPLETED:
        raise PaymentNotAllowedError(
            "Mark the work complete before confirming payment"
            if job.status in (JobStatus.ACCEPTED, JobStatus.IN_PROGRESS)
            else f"Cannot confirm payment while the job is {job.status.value}"
        )

    amount: decimal.Decimal = job.accepted_bid.amount
    payment = JobPayment(
        job_id=job.id,
        amount=amount,
        method=method,
        confirmed_by_user_id=provider_id,
        external_reference=external_reference,
    )
    db.add(payment)
    try:
        db.flush()
    except IntegrityError as exc:
        # job_payments.job_id is unique — a concurrent confirmation won.
        db.rollback()
        again = get_payment(db, job.id)
        if again is not None:
            return again, False
        raise PaymentNotAllowedError("Unable to confirm payment right now") from exc

    transition_job_status(job, JobStatus.CLOSED)

    formatted = f"Rs. {amount.quantize(decimal.Decimal('0.01')):,}"
    if job.conversation is not None:
        post_system_message(
            db,
            conversation=job.conversation,
            sender_id=provider_id,
            body=f"Payment of {formatted} confirmed received. This job is now closed.",
        )
    notify(
        db,
        user_id=job.client_id,
        type=NotificationType.PAYMENT_CONFIRMED,
        title="Payment confirmed",
        body=f"The provider confirmed receiving {formatted} for \"{job.title}\". This job is now closed.",
        reference_id=job.id,
    )

    db.commit()
    db.refresh(payment)
    db.refresh(job)
    return payment, True
