from fastapi import (
    APIRouter,
    Depends,
    File,
    HTTPException,
    Query,
    Response,
    UploadFile,
    status,
)
from sqlalchemy import delete, func, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import (
    Bid,
    BidStatus,
    Category,
    Job,
    JobAttachment,
    JobStatus,
    NotificationType,
    User,
)
from app.routers.deps import get_job_or_404
from app.schemas import (
    BidCreate,
    BidRead,
    ContactRead,
    DisputeResolveRequest,
    JobAttachmentRead,
    JobCancelRequest,
    JobCreate,
    JobEngagementRead,
    JobLocationRead,
    JobRead,
    JobRouteRead,
    JobTransitionRequest,
    JobUpdate,
    PaymentConfirmRequest,
    PaymentRead,
    RatingCreate,
    RatingRead,
)
from app.security import get_current_user
from app.serializers import bid_read, job_read, job_reads
from app.services.bid_service import (
    BidConflictError,
    InvalidBidTransitionError,
    JobAlreadyDecidedError,
    accept_bid,
    accept_client_offer,
    reject_all_pending_bids_for_cancelled_job,
    reject_bid,
    submit_offer,
    visible_bids_for,
    withdraw_bid,
)
from app.services.chat_service import post_system_message
from app.services.contact_service import (
    ContactNotAvailableError,
    get_client_contact_for_provider,
)
from app.services.job_attachment_service import (
    InvalidAttachmentError,
    build_storage_key,
    validate_attachment,
)
from app.services.job_query_service import open_jobs_for, provider_engagements
from app.services.job_service import (
    CancelNotAllowedError,
    EditNotAllowedError,
    InvalidJobTransitionError,
    assert_editable,
    cancel_job,
    lock_job,
    transition_job_status,
)
from app.services.location_service import (
    estimate_travel_time_minutes,
    haversine_distance_km,
)
from app.services.notification_service import notify
from app.services.payment_service import (
    DisputeNotAllowedError,
    PaymentNotAllowedError,
    confirm_job_done,
    confirm_payment,
    get_payment,
    raise_dispute,
    resolve_dispute,
)
from app.services.rating_service import RatingNotAllowedError, rate_provider
from app.services.reward_service import award_job_completion_coins
from app.services.storage_service import (
    StorageNotConfiguredError,
    StorageUploadError,
    upload_object,
)

router = APIRouter(tags=["jobs"])


def _assert_can_view_job(db: Session, job: Job, viewer: User) -> None:
    """Anyone may look at a job that is open for offers — that is the point
    of a marketplace. Once a job is settled it is private to the people
    involved in it.

    "Involved" includes a provider who made an offer and lost: what became
    of a job they bid on is their own history, and locking them out of it
    left their own work list unable to explain why a job disappeared. They
    still only ever see their own offers on it (see `visible_bids_for`).
    """
    if job.client_id == viewer.id:
        return
    if job.status in (JobStatus.PUBLISHED, JobStatus.BIDS_RECEIVED):
        return
    if job.accepted_bid is not None and job.accepted_bid.provider_id == viewer.id:
        return
    has_offered = db.scalar(
        select(Bid.id).where(Bid.job_id == job.id, Bid.provider_id == viewer.id).limit(1)
    )
    if has_offered is not None:
        return
    raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized for this job")


def _locked_job_or_404(db: Session, job_id: int) -> Job:
    """Load a job for a mutating operation, holding a row lock until this
    request commits or rolls back. Every write path below starts here, so
    two requests touching the same job are serialized by Postgres rather
    than interleaving between a check and the write that depends on it."""
    job = lock_job(db, job_id)
    if job is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Job not found")
    return job


def _get_bid_or_404(db: Session, job_id: int, bid_id: int) -> Bid:
    bid = db.get(Bid, bid_id)
    if bid is None or bid.job_id != job_id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Bid not found")
    return bid


def _get_active_category_or_400(db: Session, category_id: int) -> Category:
    category = db.get(Category, category_id)
    if category is None or not category.is_active:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid category")
    return category


def _get_accepted_provider_job_or_403(db: Session, job_id: int, provider_id: int) -> Job:
    job = _locked_job_or_404(db, job_id)
    if job.accepted_bid is None or job.accepted_bid.provider_id != provider_id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the provider doing this job can update it",
        )
    return job


@router.get("/jobs", response_model=list[JobRead])
def list_jobs(
    category_id: list[int] | None = Query(default=None),
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[JobRead]:
    """The job discovery feed: work the caller could actually take.

    Only genuinely open jobs, never the caller's own, newest first, with
    jobs matching the caller's registered services floated to the top and
    flagged `matches_my_services`.

    A provider's services RANK this list, they never filter it — a provider
    who hasn't chosen any services still sees every open job. `category_id`
    is an explicit user-chosen filter and is the only thing that removes
    jobs from the feed. This endpoint previously returned every job in the
    database in every status to everybody, which is why the app had to
    filter it on the client and why an unset category produced an empty
    screen.

    `limit`/`offset` page the ranked feed (see `open_jobs_for`). No total
    count is returned — the client's own signal for "there might be more"
    is simply getting back exactly `limit` results; fewer than that means
    this was the last page.
    """
    paired = open_jobs_for(db, current_user, category_ids=category_id, limit=limit, offset=offset)
    matches = {job.id: matched for job, matched in paired}
    return job_reads(db, [job for job, _ in paired], current_user, matches=matches)


@router.get("/jobs/{job_id}", response_model=JobRead)
def get_job(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobRead:
    """One job's current server-side truth.

    Exists so a screen holding a job it was handed several navigations ago
    can re-read it before acting, instead of deciding what buttons to show
    from a snapshot that may be minutes stale.
    """
    job = get_job_or_404(db, job_id)
    _assert_can_view_job(db, job, current_user)
    return job_reads(db, [job], current_user, with_offer_counts=job.client_id == current_user.id)[0]


@router.get("/jobs/{job_id}/bids", response_model=list[BidRead])
def list_job_bids(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[BidRead]:
    """Offers on a job.

    The client sees all of them — they are choosing between them. A provider
    sees only their own: what a competitor is charging is not theirs to
    read, and this endpoint used to hand the whole list to any authenticated
    caller.
    """
    job = get_job_or_404(db, job_id)
    _assert_can_view_job(db, job, current_user)
    return [
        bid_read(bid, include_provider=job.client_id == current_user.id)
        for bid in visible_bids_for(db, job, current_user)
    ]


@router.get("/jobs/{job_id}/attachments", response_model=list[JobAttachmentRead])
def list_job_attachments(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[JobAttachment]:
    get_job_or_404(db, job_id)
    return list(
        db.scalars(
            select(JobAttachment).where(JobAttachment.job_id == job_id).order_by(JobAttachment.sort_order)
        )
    )


@router.post(
    "/jobs/{job_id}/attachments", response_model=JobAttachmentRead, status_code=status.HTTP_201_CREATED
)
async def create_job_attachment(
    job_id: int,
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobAttachment:
    job = get_job_or_404(db, job_id)
    if job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the job's client can attach images to it",
        )

    existing_count = db.scalar(
        select(func.count()).select_from(JobAttachment).where(JobAttachment.job_id == job_id)
    )
    content = await file.read()
    mime_type = file.content_type or "application/octet-stream"
    try:
        validate_attachment(
            mime_type=mime_type,
            file_size_bytes=len(content),
            existing_attachment_count=existing_count or 0,
        )
    except InvalidAttachmentError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    # storage_key is always generated server-side, never derived from the
    # client-supplied file name — see build_storage_key()'s docstring.
    storage_key = build_storage_key(job_id=job.id, mime_type=mime_type)
    try:
        upload_object(storage_key=storage_key, content=content, content_type=mime_type)
    except StorageNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc)) from exc
    except StorageUploadError as exc:
        raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc

    attachment = JobAttachment(
        job_id=job.id,
        uploaded_by_user_id=current_user.id,
        storage_key=storage_key,
        original_file_name=file.filename or "upload",
        mime_type=mime_type,
        file_size_bytes=len(content),
        sort_order=existing_count or 0,
    )
    db.add(attachment)
    db.commit()
    db.refresh(attachment)
    return attachment


@router.get("/users/me/jobs", response_model=list[JobRead])
def list_my_jobs(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[JobRead]:
    """The client's own requests, in every state, newest first — including
    the agreed price and who is doing each one."""
    jobs = list(
        db.scalars(
            select(Job)
            .where(Job.client_id == current_user.id)
            .order_by(Job.created_at.desc(), Job.id.desc())
        )
    )
    return job_reads(db, jobs, current_user, with_offer_counts=True)


@router.get("/users/me/bids", response_model=list[BidRead])
def list_my_bids(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[BidRead]:
    """Every offer the current user has submitted as a provider, including
    superseded ones — the raw negotiation history. For the provider's actual
    work list, use /users/me/engagements, which collapses this to one row
    per job and says what stage each is at."""
    bids = list(
        db.scalars(
            select(Bid)
            .where(Bid.provider_id == current_user.id)
            .order_by(Bid.created_at.desc(), Bid.id.desc())
        )
    )
    return [bid_read(bid, include_provider=False) for bid in bids]


@router.get("/users/me/engagements", response_model=list[JobEngagementRead])
def list_my_engagements(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[JobEngagementRead]:
    """Every job this provider has acted on, one row each, with the stage
    that job is at for them.

    This is the backend counterpart of the provider's "My Jobs" section:
    the stage (offer sent / hired / working / awaiting payment / closed) is
    decided here from the real bid and job state, so the app renders a
    server-owned answer instead of re-deriving one from two status strings.
    """
    rows = provider_engagements(db, current_user.id)
    jobs = [job for job, _, _ in rows]
    serialized = {job.id: read for job, read in zip(jobs, job_reads(db, jobs, current_user))}
    return [
        JobEngagementRead(
            job=serialized[job.id],
            my_offer=bid_read(bid, include_provider=False),
            stage=stage,
        )
        for job, bid, stage in rows
    ]


@router.post("/jobs", response_model=JobRead, status_code=status.HTTP_201_CREATED)
def create_job(
    payload: JobCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobRead:
    """Post a request. Publishes it in the same transaction by default.

    Creating and publishing used to be two separate requests, so a failure
    between them left a request the client had confirmed sitting invisible
    as a DRAFT with no way back to it.
    """
    _get_active_category_or_400(db, payload.category_id)

    job = Job(
        title=payload.title,
        description=payload.description,
        category_id=payload.category_id,
        offered_amount=payload.offered_amount,
        latitude=payload.latitude,
        longitude=payload.longitude,
        address=payload.address,
        client_id=current_user.id,
        status=JobStatus.PUBLISHED if payload.publish else JobStatus.DRAFT,
    )
    db.add(job)
    db.commit()
    db.refresh(job)
    return job_read(job)


@router.patch("/jobs/{job_id}", response_model=JobRead)
def update_job(
    job_id: int,
    payload: JobUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobRead:
    """The client editing their own job — only while it's still open for
    negotiation (see job_service.is_editable). Once a bid is accepted,
    nothing here is reachable: the price and scope a provider committed to
    can no longer move out from under them.

    A partial update — only the fields actually sent are changed. If any
    provider has a live (PENDING) offer on this job, they're each told the
    details changed, so they can decide whether their offer still stands.
    """
    job = _locked_job_or_404(db, job_id)

    if job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail="Only the job's client can edit it"
        )
    try:
        assert_editable(job)
    except EditNotAllowedError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    changes = payload.model_dump(exclude_unset=True)
    if "category_id" in changes:
        _get_active_category_or_400(db, changes["category_id"])
    for field, value in changes.items():
        setattr(job, field, value)

    if changes:
        pending_providers = {
            bid.provider_id
            for bid in db.scalars(
                select(Bid).where(Bid.job_id == job.id, Bid.status == BidStatus.PENDING)
            )
        }
        for provider_id in pending_providers:
            notify(
                db,
                user_id=provider_id,
                type=NotificationType.JOB_EDITED,
                title="A job you bid on changed",
                body=f"The client updated the details of \"{job.title}\". Take a look before it's decided.",
                reference_id=job.id,
            )

    db.commit()
    db.refresh(job)
    return job_read(job)


@router.post("/jobs/{job_id}/cancel", response_model=JobRead)
def cancel_job_route(
    job_id: int,
    payload: JobCancelRequest | None = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobRead:
    """The client cancelling their own job. Free before a bid is accepted;
    requires `reason` once a provider has actually been hired — see
    job_service.cancel_job.

    Pre-accept, every live offer on the job is rejected and each bidder is
    told the job was cancelled. Post-accept, the accepted provider
    specifically is told, with the reason.
    """
    job = _locked_job_or_404(db, job_id)
    payload = payload or JobCancelRequest()

    if job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail="Only the job's client can cancel it"
        )

    had_accepted_bid = job.accepted_bid_id is not None
    try:
        cancel_job(job, reason=payload.reason)
    except CancelNotAllowedError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except InvalidJobTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    if had_accepted_bid:
        # cancel_job() only changes job.status/cancellation fields, never
        # accepted_bid_id, so accepted_bid is still set here — asserted
        # rather than left as a bare access so mypy's `Bid | None` flag on
        # `job.accepted_bid` (it can't trace the invariant through the
        # `had_accepted_bid` snapshot taken above `cancel_job()`) is a
        # documented, checked fact instead of a silenced warning.
        assert job.accepted_bid is not None, f"job {job.id}: had_accepted_bid was True but accepted_bid is now None"
        provider_id = job.accepted_bid.provider_id
        if job.conversation is not None:
            post_system_message(
                db,
                conversation=job.conversation,
                sender_id=current_user.id,
                body=f"The client cancelled this job. Reason: “{job.cancellation_reason}”",
            )
        notify(
            db,
            user_id=provider_id,
            type=NotificationType.JOB_CANCELLED,
            title="A job you were hired for was cancelled",
            body=f"The client cancelled \"{job.title}\". Reason: {job.cancellation_reason}",
            reference_id=job.id,
        )
    else:
        reject_all_pending_bids_for_cancelled_job(db, job)

    db.commit()
    db.refresh(job)
    return job_read(job)


@router.delete("/jobs/{job_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_job(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> None:
    """The client deleting a job that was never actually posted. DRAFT
    only, and only while it has zero bids — which, since a DRAFT was never
    published, is always true (nobody could have seen it to bid on it).

    A real hard delete, unlike every other exit from a job's lifecycle
    (cancel, dispute) — legitimate because nothing and no one else has any
    stake in a job that was never live. Once PUBLISHED, use cancel instead:
    a provider may already be considering it.
    """
    job = _locked_job_or_404(db, job_id)

    if job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail="Only the job's client can delete it"
        )
    if job.status != JobStatus.DRAFT:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Only a draft can be deleted (this job is {job.status.value}) — cancel it instead",
        )

    # A draft can already carry attachments (uploading one doesn't require
    # the job to be published) — clean those rows up first so the FK from
    # job_attachments doesn't turn this into an IntegrityError. The actual
    # object-storage bytes are left to the same lifecycle-expiry policy
    # that already governs every other orphaned attachment.
    db.execute(delete(JobAttachment).where(JobAttachment.job_id == job.id))
    db.delete(job)
    db.commit()


@router.get("/jobs/{job_id}/location", response_model=JobLocationRead)
def get_job_location(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Job:
    return get_job_or_404(db, job_id)


@router.get("/jobs/{job_id}/route", response_model=JobRouteRead)
def get_job_route(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobRouteRead:
    """Distance/ETA from the CALLING user's own location (set via
    PUT /users/me/location) to the job. Computed with the Haversine
    formula on real coordinates — no routing service is configured, so
    this is a straight-line estimate, not a routed travel time (see
    app/services/location_service.py)."""
    job = get_job_or_404(db, job_id)
    if job.latitude is None or job.longitude is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Job has no location set")
    if current_user.latitude is None or current_user.longitude is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Set your location first (PUT /users/me/location)",
        )

    distance_km = haversine_distance_km(
        current_user.latitude, current_user.longitude, job.latitude, job.longitude
    )
    return JobRouteRead(
        distance_km=round(distance_km, 1),
        estimated_travel_time_minutes=estimate_travel_time_minutes(distance_km),
    )


@router.get("/jobs/{job_id}/contact", response_model=ContactRead)
def get_job_contact(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> ContactRead:
    """The client's phone number for this job — returned ONLY to the
    accepted provider, and ONLY once the job is COMPLETED. Never exposed
    via /users/me, /jobs, or /jobs/{id}/bids (see UserRead's docstring and
    app/services/contact_service.py)."""
    job = get_job_or_404(db, job_id)
    try:
        phone_number = get_client_contact_for_provider(job, current_user.id)
    except ContactNotAvailableError as exc:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=str(exc)) from exc
    return ContactRead(phone_number=phone_number)


@router.post("/jobs/{job_id}/bids", response_model=BidRead)
def create_bid(
    job_id: int,
    payload: BidCreate,
    response: Response,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> BidRead:
    """Submit or revise an offer on a job. NEVER accepts anything.

    Returns 201 when a new offer was recorded and 200 when the request
    duplicated the offer already standing (same amount, same note), which
    makes a double tap or a post-timeout retry a no-op instead of a second
    offer and a second notification. A different amount or note replaces the
    provider's previous offer rather than adding to it, so one provider
    always has exactly one live offer on a job — guaranteed by a partial
    unique index, not by this endpoint.
    """
    job = _locked_job_or_404(db, job_id)

    try:
        bid, created = submit_offer(
            db, job, current_user.id, amount=payload.amount, note=payload.note
        )
    except InvalidBidTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except BidConflictError as exc:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail=str(exc)) from exc

    response.status_code = status.HTTP_201_CREATED if created else status.HTTP_200_OK
    return bid_read(bid, include_provider=False)


@router.post("/jobs/{job_id}/bids/accept-offer", response_model=BidRead)
def accept_job_offer(
    job_id: int,
    response: Response,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> BidRead:
    """A provider taking the job at the client's own asking price.

    Returns 201 the first time and 200 if this provider had already been
    accepted on this job, so repeated taps settle on the same acceptance
    instead of erroring. If the job has since been taken by someone else,
    409 — the client is told the job is gone, not shown a second acceptance.
    """
    job = _locked_job_or_404(db, job_id)

    try:
        bid, created = accept_client_offer(db, job, current_user.id)
    except InvalidBidTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except (JobAlreadyDecidedError, BidConflictError) as exc:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail=str(exc)) from exc

    response.status_code = status.HTTP_201_CREATED if created else status.HTTP_200_OK
    return bid_read(bid, include_provider=False)


@router.post("/jobs/{job_id}/bids/{bid_id}/accept", response_model=BidRead)
def accept_job_bid(
    job_id: int,
    bid_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> BidRead:
    """The client accepting one provider's offer. This — and only this — is
    what makes that offer's amount the agreed price."""
    job = _locked_job_or_404(db, job_id)
    bid = _get_bid_or_404(db, job_id, bid_id)

    if job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the job's client can accept an offer",
        )

    # Repeating the accept that already succeeded returns the same result
    # rather than a confusing error, but only for the bid that actually won.
    if bid.status == BidStatus.ACCEPTED and job.accepted_bid_id == bid.id:
        return bid_read(bid)

    try:
        accepted = accept_bid(db, job, bid, accepted_by_id=current_user.id)
    except InvalidBidTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except JobAlreadyDecidedError as exc:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail=str(exc)) from exc
    return bid_read(accepted)


@router.post("/jobs/{job_id}/bids/{bid_id}/reject", response_model=BidRead)
def reject_job_bid(
    job_id: int,
    bid_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> BidRead:
    job = _locked_job_or_404(db, job_id)
    bid = _get_bid_or_404(db, job_id, bid_id)

    if job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the job's client can decline an offer",
        )

    try:
        rejected = reject_bid(db, job, bid)
    except InvalidBidTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    return bid_read(rejected)


@router.post("/jobs/{job_id}/bids/{bid_id}/withdraw", response_model=BidRead)
def withdraw_job_bid(
    job_id: int,
    bid_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> BidRead:
    """The provider retracting their own pending offer."""
    job = _locked_job_or_404(db, job_id)
    bid = _get_bid_or_404(db, job_id, bid_id)

    if bid.provider_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the provider who made this offer can withdraw it",
        )

    try:
        withdrawn = withdraw_bid(db, job, bid)
    except InvalidBidTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    return bid_read(withdrawn)


@router.post("/jobs/{job_id}/transitions", response_model=JobRead)
def transition_job(
    job_id: int,
    payload: JobTransitionRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobRead:
    """Publish a draft request. That is the ONLY transition a client may
    drive directly.

    This used to accept any edge the state machine allowed, which meant a
    client could POST `ACCEPTED` and mark their own job as taken with no
    accepted offer, no provider and no conversation behind it. Every other
    transition now belongs to the action that legitimately causes it —
    accepting an offer, starting work, completing work, confirming payment.

    Idempotent: publishing an already-published job returns it unchanged.
    """
    job = _locked_job_or_404(db, job_id)

    if job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the job's client can change its status",
        )
    if payload.target_status != JobStatus.PUBLISHED:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"{payload.target_status.value} is not a status you can set directly. "
                "It happens as a result of accepting an offer, starting or completing "
                "work, or confirming payment."
            ),
        )
    if job.status in (JobStatus.PUBLISHED, JobStatus.BIDS_RECEIVED):
        return job_read(job)

    try:
        transition_job_status(job, JobStatus.PUBLISHED)
    except InvalidJobTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    db.commit()
    db.refresh(job)
    return job_read(job)


@router.post("/jobs/{job_id}/start", response_model=JobRead)
def start_job(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobRead:
    """The accepted PROVIDER marking work as started.

    Deliberately a separate endpoint from /transitions, which is the
    client's publish action only. Idempotent: if the job is already in
    progress (a double tap, a retry after a timeout) it returns the job
    rather than failing, and no second notification is sent.
    """
    job = _get_accepted_provider_job_or_403(db, job_id, current_user.id)
    if job.status == JobStatus.IN_PROGRESS:
        return job_read(job)

    try:
        transition_job_status(job, JobStatus.IN_PROGRESS)
    except InvalidJobTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    notify(
        db,
        user_id=job.client_id,
        type=NotificationType.JOB_STARTED,
        title="Work has started",
        body=f"The provider has started work on \"{job.title}\".",
        reference_id=job.id,
    )
    if job.conversation is not None:
        post_system_message(
            db,
            conversation=job.conversation,
            sender_id=current_user.id,
            body="Work has started on this job.",
        )

    db.commit()
    db.refresh(job)
    return job_read(job)


@router.post("/jobs/{job_id}/complete", response_model=JobRead)
def complete_job(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobRead:
    """The accepted PROVIDER marking the WORK as finished.

    This does not close the job. Settlement hasn't happened in the app yet
    — the job stays open until BOTH the client's "Job Done" confirmation
    (POST /jobs/{id}/payments/confirm-job-done) and the provider's "Payment
    Received" confirmation (POST /jobs/{id}/payments/confirm) are in.
    Marking work complete used to be the end of the lifecycle, which meant
    a job closed itself while the provider was still owed.

    Atomically: moves the job to COMPLETED, awards coins (idempotent — see
    reward_service.award_job_completion_coins) and notifies both parties.
    Idempotent as a whole: repeating it returns the job and awards nothing
    twice.
    """
    job = _get_accepted_provider_job_or_403(db, job_id, current_user.id)
    # Idempotent only against the state this action produces. A CLOSED job is
    # past it and finished — treating "the job is over" as "already done"
    # would let a stale screen keep acting on a job nobody can change.
    if job.status == JobStatus.COMPLETED:
        return job_read(job)

    try:
        transition_job_status(job, JobStatus.COMPLETED)
    except InvalidJobTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    awarded = award_job_completion_coins(db, provider_id=current_user.id, job_id=job.id)
    if awarded is not None:
        notify(
            db,
            user_id=current_user.id,
            type=NotificationType.COINS_EARNED,
            title="You earned Sahayog Coins",
            body=f"You earned {awarded.amount} coins for completing \"{job.title}\".",
            reference_id=job.id,
        )
    notify(
        db,
        user_id=job.client_id,
        type=NotificationType.JOB_COMPLETED,
        title="Work finished",
        body=(
            f"The provider marked the work on \"{job.title}\" as finished. "
            "Pay them directly — they will confirm once they have received it."
        ),
        reference_id=job.id,
    )
    if job.conversation is not None:
        post_system_message(
            db,
            conversation=job.conversation,
            sender_id=current_user.id,
            body="The work is marked finished. This job closes once payment is confirmed.",
        )

    db.commit()
    db.refresh(job)
    return job_read(job)


@router.post("/jobs/{job_id}/payments/confirm", response_model=PaymentRead)
def confirm_job_payment(
    job_id: int,
    payload: PaymentConfirmRequest | None = None,
    response: Response = None,  # type: ignore[assignment]
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> PaymentRead:
    """The accepted PROVIDER confirming they were paid — their half of the
    Cash/QR Dual-Handshake settlement.

    Payment happens outside the app (no gateway is integrated), so the
    person who knows whether money arrived is the provider. This alone does
    NOT close the job — see POST /jobs/{id}/payments/confirm-job-done for
    the client's half; the job closes once both are in. Returns 201 on the
    first confirmation and 200 on any repeat, because `job_payments` has
    one row per job at the database level: a double tap or a retry can
    never record a second confirmation.

    The same endpoint is what a real gateway would call later, with
    `method=GATEWAY` and its transaction id — the state transition and the
    record it writes do not change.
    """
    job = _locked_job_or_404(db, job_id)
    payload = payload or PaymentConfirmRequest()

    try:
        payment, created = confirm_payment(
            db,
            job,
            current_user.id,
            method=payload.method,
            external_reference=payload.external_reference,
        )
    except PaymentNotAllowedError as exc:
        # Not the accepted provider is a permission problem; anything else is
        # a "not yet / no longer valid" problem.
        code = (
            status.HTTP_403_FORBIDDEN
            if "Only the provider" in str(exc)
            else status.HTTP_400_BAD_REQUEST
        )
        raise HTTPException(status_code=code, detail=str(exc)) from exc

    if response is not None:
        response.status_code = status.HTTP_201_CREATED if created else status.HTTP_200_OK
    return PaymentRead.model_validate(payment)


@router.post("/jobs/{job_id}/payments/confirm-job-done", response_model=PaymentRead)
def confirm_job_done_route(
    job_id: int,
    response: Response = None,  # type: ignore[assignment]
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> PaymentRead:
    """The CLIENT confirming they received the work and paid for it —
    their half of the Cash/QR Dual-Handshake settlement.

    This alone does NOT close the job — see POST /jobs/{id}/payments/confirm
    for the provider's half; the job closes once both are in. Returns 201
    on the first confirmation and 200 on any repeat, the same idempotency
    shape as the provider's endpoint.
    """
    job = _locked_job_or_404(db, job_id)

    try:
        payment, created = confirm_job_done(db, job, current_user.id)
    except PaymentNotAllowedError as exc:
        code = (
            status.HTTP_403_FORBIDDEN
            if "Only this job's client" in str(exc)
            else status.HTTP_400_BAD_REQUEST
        )
        raise HTTPException(status_code=code, detail=str(exc)) from exc

    if response is not None:
        response.status_code = status.HTTP_201_CREATED if created else status.HTTP_200_OK
    return PaymentRead.model_validate(payment)


@router.post("/jobs/{job_id}/ratings", response_model=RatingRead, status_code=status.HTTP_201_CREATED)
def rate_provider_route(
    job_id: int,
    body: RatingCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> RatingRead:
    """The client's one-time 1-5 star rating of the provider, once this job
    is CLOSED. See app/services/rating_service.py."""
    job = _locked_job_or_404(db, job_id)
    try:
        rating = rate_provider(db, job, current_user.id, body.stars)
    except RatingNotAllowedError as exc:
        code = (
            status.HTTP_403_FORBIDDEN
            if "Only this job's client" in str(exc)
            else status.HTTP_400_BAD_REQUEST
        )
        raise HTTPException(status_code=code, detail=str(exc)) from exc
    return RatingRead.model_validate(rating)


@router.post("/jobs/{job_id}/disputes", response_model=JobRead)
def raise_job_dispute(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobRead:
    """Either party flagging that the other side's confirmation doesn't
    match what actually happened. Only legal once the job is COMPLETED.

    Moves the job to DISPUTED — only an admin can move it on from there,
    see POST /jobs/{id}/disputes/resolve. This just records who raised it
    and notifies the other party.
    """
    job = _locked_job_or_404(db, job_id)

    try:
        disputed = raise_dispute(db, job, current_user.id)
    except DisputeNotAllowedError as exc:
        code = (
            status.HTTP_403_FORBIDDEN
            if "Only this job's client or provider" in str(exc)
            else status.HTTP_400_BAD_REQUEST
        )
        raise HTTPException(status_code=code, detail=str(exc)) from exc

    return job_read(disputed)


@router.get("/admin/disputed-jobs", response_model=list[JobRead])
def list_disputed_jobs(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[JobRead]:
    """Every job currently DISPUTED, for an admin to find work to do.
    Admin-only — see User.is_admin."""
    if not current_user.is_admin:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Admin access required")

    jobs = list(db.scalars(select(Job).where(Job.status == JobStatus.DISPUTED)))
    return job_reads(db, jobs, current_user)


@router.post("/jobs/{job_id}/disputes/resolve", response_model=JobRead)
def resolve_job_dispute(
    job_id: int,
    payload: DisputeResolveRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobRead:
    """An admin settling a DISPUTED job — the only way one ever moves on.
    Admin-only — see User.is_admin.

    CLOSE sides with "this is legitimately done" and forces the job
    CLOSED. REOPEN sides with "this isn't resolved yet" and sends it back
    to IN_PROGRESS — any payment confirmations already recorded before the
    dispute are cleared, so settlement starts fresh.
    """
    if not current_user.is_admin:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Admin access required")

    job = _locked_job_or_404(db, job_id)

    try:
        resolved = resolve_dispute(db, job, current_user.id, payload.outcome, payload.note)
    except DisputeNotAllowedError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    return job_read(resolved)


@router.get("/jobs/{job_id}/payment", response_model=PaymentRead)
def get_job_payment(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> PaymentRead:
    """The payment record for a job, visible to both parties — so a client
    never has to take the app's word for it that a job is closed."""
    job = get_job_or_404(db, job_id)
    _assert_can_view_job(db, job, current_user)
    payment = get_payment(db, job_id)
    if payment is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Payment has not been confirmed yet"
        )
    return PaymentRead.model_validate(payment)
