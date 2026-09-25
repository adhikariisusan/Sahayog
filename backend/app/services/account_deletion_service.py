"""Delete Account: a soft delete that leaves the other party's record
intact — see User.is_deleted's docstring for why a hard delete is wrong
here. Before anonymizing, this winds down anything the account still has
open, exactly the way the account owner would have had to do by hand
(cancel their own live jobs, withdraw their own live offers), so no one is
left waiting on a party that no longer exists.
"""

import datetime

from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app.models import (
    Bid,
    BidStatus,
    DeviceToken,
    Job,
    JobStatus,
    NotificationType,
    User,
    UserRole,
)
from app.services.bid_service import (
    reject_all_pending_bids_for_cancelled_job,
    withdraw_bid,
)
from app.services.chat_service import post_system_message
from app.services.job_service import cancel_job, lock_job
from app.services.notification_service import notify

# Every job status cancel_job() accepts (see its own docstring) — the same
# set the client's own POST /jobs/{id}/cancel route already operates on.
_CANCELLABLE_JOB_STATUSES = frozenset(
    {JobStatus.DRAFT, JobStatus.PUBLISHED, JobStatus.BIDS_RECEIVED, JobStatus.ACCEPTED, JobStatus.IN_PROGRESS}
)


def _wind_down_client_jobs(db: Session, user: User) -> None:
    open_job_ids = db.scalars(
        select(Job.id).where(Job.client_id == user.id, Job.status.in_(_CANCELLABLE_JOB_STATUSES))
    ).all()
    for job_id in open_job_ids:
        job = lock_job(db, job_id)
        if job is None:
            continue
        had_accepted_bid = job.accepted_bid_id is not None
        cancel_job(job, reason="The client deleted their Sahayog account.")

        if had_accepted_bid:
            assert job.accepted_bid is not None
            provider_id = job.accepted_bid.provider_id
            if job.conversation is not None:
                post_system_message(
                    db,
                    conversation=job.conversation,
                    sender_id=user.id,
                    body="The client deleted their account. This job has been cancelled.",
                )
            notify(
                db,
                user_id=provider_id,
                type=NotificationType.JOB_CANCELLED,
                title="A job you were hired for was cancelled",
                body=f"The client's account was deleted. \"{job.title}\" has been cancelled.",
                reference_id=job.id,
            )
        else:
            reject_all_pending_bids_for_cancelled_job(db, job)


def _withdraw_provider_bids(db: Session, user: User) -> None:
    pending_bids = list(
        db.scalars(select(Bid).where(Bid.provider_id == user.id, Bid.status == BidStatus.PENDING))
    )
    for bid in pending_bids:
        job = lock_job(db, bid.job_id)
        if job is None:
            continue
        withdraw_bid(db, job, bid)


def delete_account(db: Session, user: User) -> None:
    """Winds down open engagements, then anonymizes the row in place. The
    caller commits — this only stages changes, same convention as every
    other service function in this codebase."""
    if user.role == UserRole.CLIENT:
        _wind_down_client_jobs(db, user)
    else:
        _withdraw_provider_bids(db, user)

    user.full_name = "Deleted User"
    # Keeps the unique index happy while guaranteeing nothing can ever log
    # in as this address again — decode_access_token looks users up by
    # email, so this rename alone invalidates every outstanding token.
    user.email = f"deleted-{user.id}@deleted.sahayog"
    user.phone_number = ""
    user.avatar_url = None
    user.hashed_password = None
    user.latitude = None
    user.longitude = None
    user.is_deleted = True
    user.deleted_at = datetime.datetime.now(datetime.UTC)
    # No longer anyone to push to.
    db.execute(delete(DeviceToken).where(DeviceToken.user_id == user.id))
