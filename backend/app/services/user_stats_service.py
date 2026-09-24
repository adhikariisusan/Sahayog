"""What a user's own profile shows about their activity — a provider's work
funnel, or a client's request history. Read-only aggregates over Bid/Job;
nothing here is cached or stored, unlike User.jobs_completed_count/
rating_sum (see models.py), which are running totals maintained elsewhere
because they're read far more often than this stats screen is.
"""

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models import Bid, BidStatus, Job, JobStatus, User, UserRole


def provider_stats(db: Session, provider: User) -> dict:
    jobs_bid_count = db.scalar(
        select(func.count(func.distinct(Bid.job_id))).where(Bid.provider_id == provider.id)
    ) or 0
    jobs_accepted_count = db.scalar(
        select(func.count())
        .select_from(Bid)
        .where(Bid.provider_id == provider.id, Bid.status == BidStatus.ACCEPTED)
    ) or 0
    return {
        "role": provider.role,
        "jobs_bid_count": jobs_bid_count,
        "jobs_accepted_count": jobs_accepted_count,
        "jobs_completed_count": provider.jobs_completed_count,
        "rating_avg": provider.rating_avg,
        "rating_count": provider.rating_count,
    }


def client_stats(db: Session, client: User) -> dict:
    jobs_posted_count = db.scalar(
        select(func.count()).select_from(Job).where(Job.client_id == client.id)
    ) or 0
    jobs_closed_count = db.scalar(
        select(func.count())
        .select_from(Job)
        .where(Job.client_id == client.id, Job.status == JobStatus.CLOSED)
    ) or 0
    active_requests_count = db.scalar(
        select(func.count())
        .select_from(Job)
        .where(
            Job.client_id == client.id,
            Job.status.notin_([JobStatus.CLOSED, JobStatus.CANCELLED]),
        )
    ) or 0
    return {
        "role": client.role,
        "jobs_posted_count": jobs_posted_count,
        "jobs_closed_count": jobs_closed_count,
        "active_requests_count": active_requests_count,
    }


def compute_stats(db: Session, user: User) -> dict:
    return provider_stats(db, user) if user.role == UserRole.PROVIDER else client_stats(db, user)
