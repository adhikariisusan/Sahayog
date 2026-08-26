from fastapi import Depends, FastAPI, HTTPException, Query, status
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.config import settings
from app.database import get_db
from app.models import Bid, Category, Job, JobAttachment, JobStatus, ProviderCategory, User, UserRole
from app.schemas import (
    BidCreate,
    BidRead,
    CategoryRead,
    JobAttachmentCreate,
    JobAttachmentRead,
    JobCreate,
    JobRead,
    JobTransitionRequest,
    LoginRequest,
    ProviderCategoriesUpdate,
    RegisterRequest,
    TokenResponse,
    UserRead,
)
from app.security import create_access_token, get_current_user, hash_password, verify_password
from app.services.bid_service import InvalidBidTransitionError, JobAlreadyDecidedError, accept_bid, accept_client_offer, reject_bid
from app.services.job_attachment_service import InvalidAttachmentError, validate_attachment
from app.services.job_service import InvalidJobTransitionError, transition_job_status

app = FastAPI(title="Sahayog API")

# Flutter web (flutter run -d chrome) calls this API from a browser origin, which is
# subject to CORS unlike native/mobile clients. flutter run picks a random localhost
# port each time, so dev origins are matched by regex; production origins must be set
# explicitly via CORS_ALLOWED_ORIGINS.
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_allowed_origins_list,
    allow_origin_regex=r"http://(localhost|127\.0\.0\.1)(:\d+)?" if settings.environment == "development" else None,
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


def _get_job_or_404(db: Session, job_id: int) -> Job:
    job = db.get(Job, job_id)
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


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/register", response_model=TokenResponse, status_code=status.HTTP_201_CREATED)
def register(payload: RegisterRequest, db: Session = Depends(get_db)) -> TokenResponse:
    existing = db.scalar(select(User).where(User.email == payload.email))
    if existing is not None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email already registered")

    user = User(
        email=payload.email,
        full_name=payload.full_name,
        role=payload.role,
        hashed_password=hash_password(payload.password),
    )
    db.add(user)
    db.commit()

    return TokenResponse(access_token=create_access_token(user.email, user.role))


@app.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)) -> TokenResponse:
    user = db.scalar(select(User).where(User.email == payload.email))
    if user is None or not verify_password(payload.password, user.hashed_password):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Incorrect email or password")

    return TokenResponse(access_token=create_access_token(user.email, user.role))


@app.get("/users/me", response_model=UserRead)
def get_me(current_user: User = Depends(get_current_user)) -> User:
    return current_user


@app.get("/categories", response_model=list[CategoryRead])
def list_categories(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Category]:
    return list(db.scalars(select(Category).where(Category.is_active).order_by(Category.sort_order)))


@app.get("/categories/{category_id}", response_model=CategoryRead)
def get_category(
    category_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Category:
    category = db.get(Category, category_id)
    if category is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Category not found")
    return category


@app.get("/users/me/categories", response_model=list[CategoryRead])
def get_my_categories(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Category]:
    return list(
        db.scalars(
            select(Category)
            .join(ProviderCategory, ProviderCategory.category_id == Category.id)
            .where(ProviderCategory.provider_id == current_user.id)
        )
    )


@app.put("/users/me/categories", response_model=list[CategoryRead])
def update_my_categories(
    payload: ProviderCategoriesUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Category]:
    if current_user.role != UserRole.PROVIDER:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only providers can set provider categories",
        )

    category_ids = set(payload.category_ids)
    if category_ids:
        found_ids = set(
            db.scalars(select(Category.id).where(Category.id.in_(category_ids), Category.is_active))
        )
        missing = category_ids - found_ids
        if missing:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Invalid category ids: {sorted(missing)}",
            )

    db.query(ProviderCategory).filter(ProviderCategory.provider_id == current_user.id).delete()
    for category_id in category_ids:
        db.add(ProviderCategory(provider_id=current_user.id, category_id=category_id))
    db.commit()

    return list(
        db.scalars(
            select(Category)
            .join(ProviderCategory, ProviderCategory.category_id == Category.id)
            .where(ProviderCategory.provider_id == current_user.id)
        )
    )


@app.get("/jobs", response_model=list[JobRead])
def list_jobs(
    category_id: list[int] | None = Query(default=None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Job]:
    query = select(Job)
    if category_id:
        query = query.where(Job.category_id.in_(category_id))
    return list(db.scalars(query))


@app.get("/jobs/{job_id}/bids", response_model=list[BidRead])
def list_job_bids(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Bid]:
    _get_job_or_404(db, job_id)
    return list(db.scalars(select(Bid).where(Bid.job_id == job_id)))


@app.get("/jobs/{job_id}/attachments", response_model=list[JobAttachmentRead])
def list_job_attachments(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[JobAttachment]:
    _get_job_or_404(db, job_id)
    return list(
        db.scalars(
            select(JobAttachment).where(JobAttachment.job_id == job_id).order_by(JobAttachment.sort_order)
        )
    )


@app.post(
    "/jobs/{job_id}/attachments", response_model=JobAttachmentRead, status_code=status.HTTP_201_CREATED
)
def create_job_attachment(
    job_id: int,
    payload: JobAttachmentCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> JobAttachment:
    job = _get_job_or_404(db, job_id)
    if job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the job's client can attach images to it",
        )

    existing_count = db.scalar(
        select(func.count()).select_from(JobAttachment).where(JobAttachment.job_id == job_id)
    )
    try:
        validate_attachment(
            mime_type=payload.mime_type,
            file_size_bytes=payload.file_size_bytes,
            existing_attachment_count=existing_count or 0,
        )
    except InvalidAttachmentError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    # `storage_key` is caller-supplied here only because no real upload
    # pipeline exists yet (see job_attachment_service docstring) — a real
    # implementation would generate it server-side via build_storage_key()
    # after receiving the actual file, never trust a client-provided path.
    attachment = JobAttachment(
        job_id=job.id,
        uploaded_by_user_id=current_user.id,
        storage_key=payload.storage_key,
        original_file_name=payload.original_file_name,
        mime_type=payload.mime_type,
        file_size_bytes=payload.file_size_bytes,
        sort_order=existing_count or 0,
    )
    db.add(attachment)
    db.commit()
    db.refresh(attachment)
    return attachment


@app.get("/users/me/jobs", response_model=list[JobRead])
def list_my_jobs(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Job]:
    return list(db.scalars(select(Job).where(Job.client_id == current_user.id)))


@app.get("/users/me/bids", response_model=list[BidRead])
def list_my_bids(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Bid]:
    """Every bid the current user has submitted as a provider — the basis
    for the Pending/Accepted/Completed provider tabs, which group by this
    bid's status/job status rather than a dedicated backend concept."""
    return list(db.scalars(select(Bid).where(Bid.provider_id == current_user.id)))


@app.post("/jobs", response_model=JobRead, status_code=status.HTTP_201_CREATED)
def create_job(
    payload: JobCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Job:
    _get_active_category_or_400(db, payload.category_id)

    job = Job(
        title=payload.title,
        description=payload.description,
        category_id=payload.category_id,
        offered_amount=payload.offered_amount,
        client_id=current_user.id,
    )
    db.add(job)
    db.commit()
    db.refresh(job)
    return job


@app.post("/jobs/{job_id}/bids", response_model=BidRead, status_code=status.HTTP_201_CREATED)
def create_bid(
    job_id: int,
    payload: BidCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Bid:
    job = _get_job_or_404(db, job_id)

    if job.client_id == current_user.id:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="You cannot bid on your own job")

    if job.status not in (JobStatus.PUBLISHED, JobStatus.BIDS_RECEIVED):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Job is not open for bids")

    bid = Bid(job_id=job.id, provider_id=current_user.id, amount=payload.amount)
    db.add(bid)

    if job.status == JobStatus.PUBLISHED:
        transition_job_status(job, JobStatus.BIDS_RECEIVED)

    db.commit()
    db.refresh(bid)
    return bid


@app.post("/jobs/{job_id}/bids/accept-offer", response_model=BidRead, status_code=status.HTTP_201_CREATED)
def accept_job_offer(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Bid:
    """A provider agreeing to the client's original `offered_amount`
    directly, without submitting a counter-offer first."""
    job = _get_job_or_404(db, job_id)

    if job.client_id == current_user.id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="You cannot accept your own offer"
        )

    try:
        return accept_client_offer(db, job, current_user.id)
    except InvalidBidTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except JobAlreadyDecidedError as exc:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail=str(exc)) from exc


@app.post("/jobs/{job_id}/bids/{bid_id}/accept", response_model=BidRead)
def accept_job_bid(
    job_id: int,
    bid_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Bid:
    job = _get_job_or_404(db, job_id)
    bid = _get_bid_or_404(db, job_id, bid_id)

    if job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the job's client can accept a bid",
        )

    try:
        return accept_bid(db, job, bid)
    except InvalidBidTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except JobAlreadyDecidedError as exc:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail=str(exc)) from exc


@app.post("/jobs/{job_id}/bids/{bid_id}/reject", response_model=BidRead)
def reject_job_bid(
    job_id: int,
    bid_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Bid:
    job = _get_job_or_404(db, job_id)
    bid = _get_bid_or_404(db, job_id, bid_id)

    if job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the job's client can reject a bid",
        )

    try:
        return reject_bid(db, bid)
    except InvalidBidTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc


@app.post("/jobs/{job_id}/transitions", response_model=JobRead)
def transition_job(
    job_id: int,
    payload: JobTransitionRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Job:
    job = _get_job_or_404(db, job_id)

    if job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the job's client can change its status",
        )

    try:
        transition_job_status(job, payload.target_status)
    except InvalidJobTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    db.commit()
    db.refresh(job)
    return job
