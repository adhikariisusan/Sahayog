import datetime

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Job, JobStatus

# The only legal edges in the job lifecycle. Anything not listed here,
# including staying put or moving backwards, is rejected.
#
# Note the tail: COMPLETED is *not* terminal. "The provider finished the
# work" and "the job is over" are two different facts, and collapsing them
# meant a job closed itself before anyone had been paid. CLOSED is reached
# only once BOTH sides of the Dual-Handshake settlement (JobPayment) are
# confirmed. DISPUTED is the other possible exit from COMPLETED, for when
# one side's claim doesn't match the other's — only an admin can move a job
# on from there (see app.services.payment_service.resolve_dispute), either
# to CLOSED (siding with "this is legitimately done") or back to
# IN_PROGRESS (siding with "this isn't resolved yet"). CANCELLED is
# reachable from every pre-COMPLETED state — see JobStatus.CANCELLED's
# docstring — but never from COMPLETED onward: once the work is actually
# done, backing out is a dispute's territory, not a cancel's.
ALLOWED_TRANSITIONS: dict[JobStatus, frozenset[JobStatus]] = {
    JobStatus.DRAFT: frozenset({JobStatus.PUBLISHED, JobStatus.CANCELLED}),
    JobStatus.PUBLISHED: frozenset({JobStatus.BIDS_RECEIVED, JobStatus.CANCELLED}),
    JobStatus.BIDS_RECEIVED: frozenset({JobStatus.ACCEPTED, JobStatus.CANCELLED}),
    JobStatus.ACCEPTED: frozenset({JobStatus.IN_PROGRESS, JobStatus.CANCELLED}),
    JobStatus.IN_PROGRESS: frozenset({JobStatus.COMPLETED, JobStatus.CANCELLED}),
    JobStatus.COMPLETED: frozenset({JobStatus.CLOSED, JobStatus.DISPUTED}),
    JobStatus.DISPUTED: frozenset({JobStatus.CLOSED, JobStatus.IN_PROGRESS}),
    JobStatus.CANCELLED: frozenset(),
    JobStatus.CLOSED: frozenset(),
}

# A job in one of these is still taking offers. Every mutating bid path
# checks this rather than spelling the pair out again, so "is this job still
# open?" has exactly one definition.
OPEN_FOR_BIDS: frozenset[JobStatus] = frozenset({JobStatus.PUBLISHED, JobStatus.BIDS_RECEIVED})

# A job in one of these still has a price open to negotiation — nothing has
# been agreed yet, so editing it can't invalidate an agreement. The exact
# same set as "eligible to cancel for free"; both rules exist for the same
# reason (no one is committed yet), so they share one definition.
EDITABLE_STATUSES: frozenset[JobStatus] = frozenset(
    {JobStatus.DRAFT, JobStatus.PUBLISHED, JobStatus.BIDS_RECEIVED}
)

# Nothing may act on a job in one of these — no bids, no transitions, no
# payment confirmations.
TERMINAL_STATUSES: frozenset[JobStatus] = frozenset(
    {JobStatus.CLOSED, JobStatus.DISPUTED, JobStatus.CANCELLED}
)


class InvalidJobTransitionError(Exception):
    def __init__(self, current_status: JobStatus, target_status: JobStatus) -> None:
        self.current_status = current_status
        self.target_status = target_status
        super().__init__(
            f"Cannot transition job from {current_status.value} to {target_status.value}"
        )


class CancelNotAllowedError(Exception):
    """Cancelling isn't legal for this job/request right now (HTTP 400)."""


class EditNotAllowedError(Exception):
    """Editing isn't legal for this job right now (HTTP 400)."""


def transition_job_status(job: Job, target_status: JobStatus) -> Job:
    """Move a job to `target_status`, enforcing the job state machine.

    Raises InvalidJobTransitionError if the transition is not permitted from
    the job's current status. The job is left unmodified on failure.

    The single choke point every CLOSED transition passes through — normal
    dual-handshake settlement (payment_service._maybe_close) and an admin's
    CLOSE dispute resolution both call this, and CLOSED has no outgoing
    edges (see ALLOWED_TRANSITIONS), so this fires exactly once per job's
    lifetime. That makes it the right place to credit the provider's
    User.jobs_completed_count, rather than duplicating the increment at
    every caller.
    """
    allowed = ALLOWED_TRANSITIONS.get(job.status, frozenset())
    if target_status not in allowed:
        raise InvalidJobTransitionError(job.status, target_status)
    job.status = target_status
    if target_status == JobStatus.CLOSED and job.accepted_bid is not None:
        job.accepted_bid.provider.jobs_completed_count += 1
    return job


def lock_job(db: Session, job_id: int) -> Job | None:
    """Re-read a job under `SELECT ... FOR UPDATE`.

    Every operation that changes a job or its bids takes this lock first, so
    concurrent requests against the same job are serialized by the database
    instead of interleaving between a Python-level `if` and the UPDATE that
    depends on it. This is what makes "two providers accept at the same
    instant", "double-tapped Accept" and "timeout then retry" resolve to one
    winner and one clean 409 rather than to a torn state.

    Returns None if the job does not exist.
    """
    return db.scalar(select(Job).where(Job.id == job_id).with_for_update())


def is_open_for_bids(job: Job) -> bool:
    return job.status in OPEN_FOR_BIDS and job.accepted_bid_id is None


def is_editable(job: Job) -> bool:
    """No price has been agreed yet, so nothing is invalidated by a change.
    The exact same condition as "free to cancel" — see EDITABLE_STATUSES."""
    return job.status in EDITABLE_STATUSES and job.accepted_bid_id is None


def assert_editable(job: Job) -> None:
    if not is_editable(job):
        raise EditNotAllowedError(
            f"Cannot edit a job once a provider has been hired (it is {job.status.value})"
        )


def cancel_job(job: Job, reason: str | None = None) -> Job:
    """The client cancelling their own job — see JobStatus.CANCELLED's
    docstring for which states this is legal from.

    A reason is required once a bid has been accepted (a hired provider is
    owed an explanation for time already committed); optional before that.
    Ownership is the caller's responsibility to check, matching every other
    action here.

    Cascading effects — rejecting other live bids, notifying whoever is
    affected — are deliberately NOT this function's job. See main.py's
    cancel route, which orchestrates this alongside bid_service and
    notification_service the same way POST /jobs/{id}/complete already
    orchestrates job_service and reward_service together.
    """
    reason = (reason or "").strip() or None
    if job.accepted_bid_id is not None and reason is None:
        raise CancelNotAllowedError("A reason is required to cancel a job after hiring a provider")

    transition_job_status(job, JobStatus.CANCELLED)
    job.cancelled_at = datetime.datetime.now(datetime.timezone.utc)
    job.cancellation_reason = reason
    return job
