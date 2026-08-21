import pytest

from app.models import Job, JobStatus
from app.services.job_service import InvalidJobTransitionError, transition_job_status

# Independently-specified expected graph (not imported from the service),
# so these tests verify the implementation against the business rule rather
# than against itself.
VALID_TRANSITIONS = {
    (JobStatus.DRAFT, JobStatus.PUBLISHED),
    (JobStatus.PUBLISHED, JobStatus.BIDS_RECEIVED),
    (JobStatus.BIDS_RECEIVED, JobStatus.ACCEPTED),
    (JobStatus.ACCEPTED, JobStatus.IN_PROGRESS),
    (JobStatus.IN_PROGRESS, JobStatus.COMPLETED),
}

ALL_PAIRS = [(a, b) for a in JobStatus for b in JobStatus]
INVALID_PAIRS = [pair for pair in ALL_PAIRS if pair not in VALID_TRANSITIONS]

LIFECYCLE_ORDER = [
    JobStatus.DRAFT,
    JobStatus.PUBLISHED,
    JobStatus.BIDS_RECEIVED,
    JobStatus.ACCEPTED,
    JobStatus.IN_PROGRESS,
    JobStatus.COMPLETED,
]


def make_job(status: JobStatus) -> Job:
    return Job(title="Fix leaking pipe", description="Kitchen sink", status=status)


@pytest.mark.parametrize(
    "from_status,to_status",
    sorted(VALID_TRANSITIONS, key=lambda pair: pair[0].value),
    ids=[f"{a.value}->{b.value}" for a, b in sorted(VALID_TRANSITIONS, key=lambda pair: pair[0].value)],
)
def test_valid_transition_succeeds(from_status: JobStatus, to_status: JobStatus) -> None:
    job = make_job(from_status)
    result = transition_job_status(job, to_status)
    assert job.status == to_status
    assert result is job


@pytest.mark.parametrize(
    "from_status,to_status",
    INVALID_PAIRS,
    ids=[f"{a.value}->{b.value}" for a, b in INVALID_PAIRS],
)
def test_invalid_transition_raises_and_state_unchanged(
    from_status: JobStatus, to_status: JobStatus
) -> None:
    job = make_job(from_status)
    with pytest.raises(InvalidJobTransitionError) as exc_info:
        transition_job_status(job, to_status)

    assert job.status == from_status
    assert exc_info.value.current_status == from_status
    assert exc_info.value.target_status == to_status


def test_draft_cannot_jump_directly_to_completed() -> None:
    job = make_job(JobStatus.DRAFT)
    with pytest.raises(InvalidJobTransitionError):
        transition_job_status(job, JobStatus.COMPLETED)
    assert job.status == JobStatus.DRAFT


def test_full_lifecycle_sequence_succeeds_in_order() -> None:
    job = make_job(JobStatus.DRAFT)
    for target in LIFECYCLE_ORDER[1:]:
        transition_job_status(job, target)
        assert job.status == target


def test_completed_is_a_terminal_state() -> None:
    job = make_job(JobStatus.COMPLETED)
    for target in JobStatus:
        with pytest.raises(InvalidJobTransitionError):
            transition_job_status(job, target)


def test_no_transition_skips_a_step() -> None:
    for i, from_status in enumerate(LIFECYCLE_ORDER):
        for skip_ahead in LIFECYCLE_ORDER[i + 2 :]:
            job = make_job(from_status)
            with pytest.raises(InvalidJobTransitionError):
                transition_job_status(job, skip_ahead)


def test_no_backwards_transition() -> None:
    for i, from_status in enumerate(LIFECYCLE_ORDER):
        for backwards in LIFECYCLE_ORDER[:i]:
            job = make_job(from_status)
            with pytest.raises(InvalidJobTransitionError):
                transition_job_status(job, backwards)
