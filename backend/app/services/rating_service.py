from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Job, JobStatus, Rating


class RatingNotAllowedError(Exception):
    """Rating isn't legal for this job/user right now (HTTP 400/403)."""


def get_rating(db: Session, job_id: int) -> Rating | None:
    return db.scalar(select(Rating).where(Rating.job_id == job_id))


def rate_provider(db: Session, job: Job, client_id: int, stars: int) -> Rating:
    """The client's one-time star rating of the provider on `job`.

    Legal only once, only by this job's own client, and only once the job
    is CLOSED — a job that might still fall into DISPUTED hasn't actually
    settled yet. Updates the provider's cached User.rating_sum/rating_count
    in the same transaction as the Rating row, the same relationship
    CoinTransaction has to CoinWallet.balance.
    """
    if job.client_id != client_id:
        raise RatingNotAllowedError("Only this job's client can rate the provider")
    if job.status != JobStatus.CLOSED:
        raise RatingNotAllowedError(f"Cannot rate while the job is {job.status.value}")
    if get_rating(db, job.id) is not None:
        raise RatingNotAllowedError("This job has already been rated")

    # CLOSED is unreachable without an accepted bid (see
    # payment_service._accepted_bid's identical invariant) — asserts rather
    # than silently handling None so a future violation fails loudly here.
    assert job.accepted_bid is not None, f"job {job.id} is CLOSED with no accepted_bid"
    provider = job.accepted_bid.provider

    rating = Rating(job_id=job.id, client_id=client_id, provider_id=provider.id, stars=stars)
    db.add(rating)
    provider.rating_sum += stars
    provider.rating_count += 1
    db.commit()
    db.refresh(rating)
    return rating
