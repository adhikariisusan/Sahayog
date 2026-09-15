"""Reading jobs: the discovery feed, and a provider's own work list.

These are two genuinely different questions and are answered by two
different queries — "which jobs could I take?" and "which jobs am I already
involved in?". Collapsing them into one `GET /jobs` that returned every job
in the database is what forced the app to filter by status and category on
the client, and a client-side filter over a list the server shouldn't have
sent is how an empty feed ends up looking like "there is no work".
"""

from __future__ import annotations

import enum

from sqlalchemy import Select, func, select
from sqlalchemy.orm import Session, selectinload

from app.models import Bid, BidStatus, Job, JobStatus, ProviderCategory, User
from app.services.job_service import OPEN_FOR_BIDS


class EngagementStage(str, enum.Enum):
    """What a provider's involvement with one job amounts to, in words a
    provider would use. Derived on the server from the real bid/job state so
    both sides always agree on what stage something is at, and so the app
    never has to re-derive a stage from a pair of raw status strings.
    """

    OFFER_SENT = "OFFER_SENT"
    NOT_SELECTED = "NOT_SELECTED"
    HIRED = "HIRED"
    WORKING = "WORKING"
    AWAITING_PAYMENT = "AWAITING_PAYMENT"
    DISPUTED = "DISPUTED"
    CLOSED = "CLOSED"


def provider_category_ids(db: Session, provider_id: int) -> set[int]:
    return set(
        db.scalars(select(ProviderCategory.category_id).where(ProviderCategory.provider_id == provider_id))
    )


def open_jobs_for(
    db: Session,
    viewer: User,
    category_ids: list[int] | None = None,
    limit: int | None = None,
    offset: int = 0,
) -> list[tuple[Job, bool]]:
    """The discovery feed: jobs a viewer could actually take, newest first,
    with the ones matching their registered services floated to the top.

    Returns `(job, matches_my_services)` pairs.

    Two rules matter here and both used to be missing:

    * Only jobs that are genuinely open (PUBLISHED / BIDS_RECEIVED, nothing
      accepted yet) and that aren't the viewer's own are ever returned. The
      endpoint previously returned every job in every state to everybody.

    * A provider's registered categories *rank* the feed, they do not gate
      it. A provider with no categories selected sees every open job rather
      than an empty screen, and a provider who has selected categories sees
      their matching jobs first without having to pick a category again on
      the browse screen. `category_ids` is an explicit, user-chosen filter
      and is the only thing that ever removes jobs from the feed.

    `limit`/`offset` page the *already-ranked* result rather than the raw
    SQL query — the matches-first ranking below only makes sense computed
    over the whole open set first, so a page is a slice taken after
    ranking, not a `LIMIT`/`OFFSET` on the query itself (which would
    silently scramble that ranking across page boundaries: a matching job
    that happens to sort past the SQL cutoff would drop out of the "matches
    first" group entirely instead of moving to the next page in order).
    """
    query: Select = (
        select(Job)
        .where(Job.status.in_(OPEN_FOR_BIDS), Job.accepted_bid_id.is_(None))
        .options(selectinload(Job.attachments))
    )
    if viewer.id is not None:
        query = query.where(Job.client_id != viewer.id)
    if category_ids:
        query = query.where(Job.category_id.in_(category_ids))

    jobs = list(db.scalars(query.order_by(Job.created_at.desc(), Job.id.desc())))
    mine = provider_category_ids(db, viewer.id)
    paired = [(job, job.category_id in mine) for job in jobs]
    # Stable sort: matching jobs first, each group still newest-first.
    paired.sort(key=lambda pair: not pair[1])
    if limit is None:
        return paired[offset:]
    return paired[offset : offset + limit]


def _stage_for(job: Job, bid: Bid) -> EngagementStage:
    if bid.status != BidStatus.ACCEPTED:
        return (
            EngagementStage.OFFER_SENT
            if bid.status == BidStatus.PENDING
            else EngagementStage.NOT_SELECTED
        )
    match job.status:
        case JobStatus.IN_PROGRESS:
            return EngagementStage.WORKING
        case JobStatus.COMPLETED:
            return EngagementStage.AWAITING_PAYMENT
        case JobStatus.DISPUTED:
            return EngagementStage.DISPUTED
        case JobStatus.CLOSED:
            return EngagementStage.CLOSED
        case _:
            return EngagementStage.HIRED


def provider_engagements(db: Session, provider_id: int) -> list[tuple[Job, Bid, EngagementStage]]:
    """Every job this provider has acted on, with the one offer of theirs
    that currently represents them on it.

    "The one that represents them" is their accepted offer if they have one,
    otherwise their live offer, otherwise their most recent. A provider who
    revised their price three times appears once, at their current price —
    not three times.
    """
    bids = list(
        db.scalars(
            select(Bid)
            .where(Bid.provider_id == provider_id)
            .options(selectinload(Bid.job).selectinload(Job.accepted_bid))
            .order_by(Bid.created_at.desc(), Bid.id.desc())
        )
    )

    rank = {
        BidStatus.ACCEPTED: 0,
        BidStatus.PENDING: 1,
        BidStatus.REJECTED: 2,
        BidStatus.SUPERSEDED: 3,
        BidStatus.WITHDRAWN: 4,
    }
    best: dict[int, Bid] = {}
    for bid in bids:
        current = best.get(bid.job_id)
        if current is None or rank[bid.status] < rank[current.status]:
            best[bid.job_id] = bid

    result: list[tuple[Job, Bid, EngagementStage]] = []
    for bid in best.values():
        job = bid.job
        if job is None:
            continue
        result.append((job, bid, _stage_for(job, bid)))

    # Newest activity first, so the thing a provider just did is at the top.
    result.sort(key=lambda row: (row[1].updated_at or row[1].created_at), reverse=True)
    return result


def pending_offer_counts(db: Session, job_ids: list[int]) -> dict[int, int]:
    """How many live offers each of these jobs has — one query, not one per
    job, so a client's request list doesn't fan out into N+1 queries."""
    if not job_ids:
        return {}
    rows = db.execute(
        select(Bid.job_id, func.count())
        .where(Bid.job_id.in_(job_ids), Bid.status == BidStatus.PENDING)
        .group_by(Bid.job_id)
    ).all()
    return {int(job_id): int(count) for job_id, count in rows}
