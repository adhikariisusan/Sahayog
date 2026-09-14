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
# one side's claim doesn't match the other's — currently a dead end (see
# JobStatus.DISPUTED's docstring in models.py).
ALLOWED_TRANSITIONS: dict[JobStatus, frozenset[JobStatus]] = {
    JobStatus.DRAFT: frozenset({JobStatus.PUBLISHED}),
    JobStatus.PUBLISHED: frozenset({JobStatus.BIDS_RECEIVED}),
    JobStatus.BIDS_RECEIVED: frozenset({JobStatus.ACCEPTED}),
    JobStatus.ACCEPTED: frozenset({JobStatus.IN_PROGRESS}),
    JobStatus.IN_PROGRESS: frozenset({JobStatus.COMPLETED}),
    JobStatus.COMPLETED: frozenset({JobStatus.CLOSED, JobStatus.DISPUTED}),
    JobStatus.DISPUTED: frozenset(),
    JobStatus.CLOSED: frozenset(),
}

# A job in one of these is still taking offers. Every mutating bid path
# checks this rather than spelling the pair out again, so "is this job still
# open?" has exactly one definition.
OPEN_FOR_BIDS: frozenset[JobStatus] = frozenset({JobStatus.PUBLISHED, JobStatus.BIDS_RECEIVED})

# Nothing may act on a job in one of these — no bids, no transitions, no
# payment confirmations.
TERMINAL_STATUSES: frozenset[JobStatus] = frozenset({JobStatus.CLOSED, JobStatus.DISPUTED})


class InvalidJobTransitionError(Exception):
    def __init__(self, current_status: JobStatus, target_status: JobStatus) -> None:
        self.current_status = current_status
        self.target_status = target_status
        super().__init__(
            f"Cannot transition job from {current_status.value} to {target_status.value}"
        )


def transition_job_status(job: Job, target_status: JobStatus) -> Job:
    """Move a job to `target_status`, enforcing the job state machine.

    Raises InvalidJobTransitionError if the transition is not permitted from
    the job's current status. The job is left unmodified on failure.
    """
    allowed = ALLOWED_TRANSITIONS.get(job.status, frozenset())
    if target_status not in allowed:
        raise InvalidJobTransitionError(job.status, target_status)
    job.status = target_status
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
