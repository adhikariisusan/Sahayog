import decimal

import pytest

from app.models import Bid, BidStatus, Job, JobCategory, JobStatus
from app.services.bid_service import BidAlreadyDecidedError, BidNotFoundError, accept_bid


def make_job(status: JobStatus = JobStatus.BIDS_RECEIVED) -> Job:
    return Job(
        title="Fix leaking pipe",
        description="Kitchen sink",
        category=JobCategory.PLUMBING,
        asking_price=decimal.Decimal("100.00"),
        status=status,
    )


def make_bid(bid_id: int, amount: str, status: BidStatus = BidStatus.PENDING) -> Bid:
    bid = Bid(job_id=1, provider_id=1, amount=decimal.Decimal(amount), status=status)
    bid.id = bid_id
    return bid


def test_accept_bid_marks_target_accepted_and_job_accepted() -> None:
    job = make_job()
    target = make_bid(1, "90.00")

    result = accept_bid([target], job, 1)

    assert result is target
    assert target.status == BidStatus.ACCEPTED
    assert job.accepted_bid_id == 1
    assert job.status == JobStatus.ACCEPTED


def test_accept_bid_rejects_other_pending_bids_on_the_job() -> None:
    job = make_job()
    target = make_bid(1, "90.00")
    other_pending = make_bid(2, "95.00")
    already_rejected = make_bid(3, "80.00", status=BidStatus.REJECTED)

    accept_bid([target, other_pending, already_rejected], job, 1)

    assert other_pending.status == BidStatus.REJECTED
    assert already_rejected.status == BidStatus.REJECTED


def test_accept_bid_raises_bid_not_found_for_unknown_id() -> None:
    job = make_job()
    bid = make_bid(1, "90.00")

    with pytest.raises(BidNotFoundError):
        accept_bid([bid], job, 999)

    assert bid.status == BidStatus.PENDING
    assert job.accepted_bid_id is None
    assert job.status == JobStatus.BIDS_RECEIVED


def test_accept_bid_raises_already_decided_for_non_pending_bid() -> None:
    job = make_job()
    bid = make_bid(1, "90.00", status=BidStatus.ACCEPTED)

    with pytest.raises(BidAlreadyDecidedError):
        accept_bid([bid], job, 1)

    assert job.accepted_bid_id is None
    assert job.status == JobStatus.BIDS_RECEIVED
