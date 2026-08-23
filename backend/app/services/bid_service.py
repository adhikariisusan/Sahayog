from app.models import Bid, BidStatus, Job, JobStatus
from app.services.job_service import transition_job_status


class BidNotFoundError(Exception):
    def __init__(self, bid_id: int) -> None:
        self.bid_id = bid_id
        super().__init__(f"Bid {bid_id} not found on this job")


class BidAlreadyDecidedError(Exception):
    def __init__(self, bid_id: int, current_status: BidStatus) -> None:
        self.bid_id = bid_id
        self.current_status = current_status
        super().__init__(f"Bid {bid_id} has already been decided ({current_status.value})")


def accept_bid(db_bids: list[Bid], job: Job, bid_id: int) -> Bid:
    """Accept one bid on `job`, rejecting every other still-pending bid.

    `db_bids` must be all Bid rows for `job` (caller loads them). Raises
    BidNotFoundError if bid_id isn't among them, BidAlreadyDecidedError if
    the target bid isn't PENDING. Moves the job BIDS_RECEIVED -> ACCEPTED
    via the existing state machine (job.status is guaranteed BIDS_RECEIVED
    by the time any bid exists — create_bid transitions PUBLISHED ->
    BIDS_RECEIVED the moment the first bid is created).
    """
    target = next((b for b in db_bids if b.id == bid_id), None)
    if target is None:
        raise BidNotFoundError(bid_id)
    if target.status != BidStatus.PENDING:
        raise BidAlreadyDecidedError(bid_id, target.status)

    target.status = BidStatus.ACCEPTED
    for other in db_bids:
        if other.id != target.id and other.status == BidStatus.PENDING:
            other.status = BidStatus.REJECTED

    job.accepted_bid_id = target.id
    transition_job_status(job, JobStatus.ACCEPTED)
    return target
