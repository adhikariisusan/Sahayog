from app.models import Job, JobStatus

# The only legal edges in the job lifecycle. Anything not listed here,
# including staying put or moving backwards, is rejected.
ALLOWED_TRANSITIONS: dict[JobStatus, frozenset[JobStatus]] = {
    JobStatus.DRAFT: frozenset({JobStatus.PUBLISHED}),
    JobStatus.PUBLISHED: frozenset({JobStatus.BIDS_RECEIVED}),
    JobStatus.BIDS_RECEIVED: frozenset({JobStatus.ACCEPTED}),
    JobStatus.ACCEPTED: frozenset({JobStatus.IN_PROGRESS}),
    JobStatus.IN_PROGRESS: frozenset({JobStatus.COMPLETED}),
    JobStatus.COMPLETED: frozenset(),
}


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
