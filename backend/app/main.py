from fastapi import Depends, FastAPI, HTTPException, Query, WebSocket, WebSocketDisconnect, status
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.config import settings
from app.database import get_db
from app.models import (
    Bid,
    Category,
    Conversation,
    CoinTransaction,
    CoinWallet,
    Job,
    JobAttachment,
    JobStatus,
    Message,
    Notification,
    NotificationType,
    ProviderCategory,
    Reward,
    User,
    UserRole,
)
from app.schemas import (
    BidCreate,
    BidRead,
    CategoryRead,
    CoinTransactionRead,
    CoinWalletRead,
    ContactRead,
    ConversationRead,
    JobAttachmentCreate,
    JobAttachmentRead,
    JobCreate,
    JobLocationRead,
    JobRead,
    JobRouteRead,
    JobTransitionRequest,
    LoginRequest,
    MessageCreate,
    MessageRead,
    NotificationRead,
    ProviderCategoriesUpdate,
    RegisterRequest,
    RewardRead,
    TokenResponse,
    UserLocationUpdate,
    UserRead,
)
from app.security import create_access_token, decode_access_token, get_current_user, hash_password, verify_password
from app.services.bid_service import InvalidBidTransitionError, JobAlreadyDecidedError, accept_bid, accept_client_offer, reject_bid
from app.services.chat_service import can_access_conversation
from app.services.contact_service import ContactNotAvailableError, get_client_contact_for_provider
from app.services.job_attachment_service import InvalidAttachmentError, validate_attachment
from app.services.job_service import InvalidJobTransitionError, transition_job_status
from app.services.location_service import estimate_travel_time_minutes, haversine_distance_km
from app.services.notification_service import notify
from app.services.reward_service import (
    InsufficientCoinsError,
    RewardNotFoundError,
    award_job_completion_coins,
    get_or_create_wallet,
    redeem_reward,
)
from app.ws_manager import conversation_connections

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
        phone_number=payload.phone_number,
        role=payload.role,
        hashed_password=hash_password(payload.password),
    )
    db.add(user)
    db.flush()
    db.add(CoinWallet(user_id=user.id, balance=0))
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


@app.put("/users/me/location", response_model=UserRead)
def update_my_location(
    payload: UserLocationUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> User:
    """Sets the current user's location — used as the origin for distance/
    ETA to a job (see GET /jobs/{id}/route). Real device GPS should call
    this when available; without it (e.g. simulators, desktop dev), the
    caller can set any coordinate manually."""
    current_user.latitude = payload.latitude
    current_user.longitude = payload.longitude
    db.commit()
    db.refresh(current_user)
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
        latitude=payload.latitude,
        longitude=payload.longitude,
        address=payload.address,
        client_id=current_user.id,
    )
    db.add(job)
    db.commit()
    db.refresh(job)
    return job


@app.get("/jobs/{job_id}/location", response_model=JobLocationRead)
def get_job_location(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Job:
    return _get_job_or_404(db, job_id)


@app.get("/jobs/{job_id}/route", response_model=JobRouteRead)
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
    job = _get_job_or_404(db, job_id)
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


@app.get("/jobs/{job_id}/contact", response_model=ContactRead)
def get_job_contact(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> ContactRead:
    """The client's phone number for this job — returned ONLY to the
    accepted provider, and ONLY once the job is COMPLETED. Never exposed
    via /users/me, /jobs, or /jobs/{id}/bids (see UserRead's docstring and
    app/services/contact_service.py)."""
    job = _get_job_or_404(db, job_id)
    try:
        phone_number = get_client_contact_for_provider(job, current_user.id)
    except ContactNotAvailableError as exc:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=str(exc)) from exc
    return ContactRead(phone_number=phone_number)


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
    db.flush()

    if job.status == JobStatus.PUBLISHED:
        transition_job_status(job, JobStatus.BIDS_RECEIVED)

    notify(
        db,
        user_id=job.client_id,
        type=NotificationType.OFFER_RECEIVED,
        title="New offer received",
        body=f"You received an offer of {bid.amount} on \"{job.title}\".",
        reference_id=job.id,
    )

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


def _get_accepted_provider_job_or_403(db: Session, job_id: int, provider_id: int) -> Job:
    job = _get_job_or_404(db, job_id)
    if job.accepted_bid is None or job.accepted_bid.provider_id != provider_id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the accepted provider can update this job",
        )
    return job


@app.post("/jobs/{job_id}/start", response_model=JobRead)
def start_job(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Job:
    """The accepted PROVIDER marking work as started. Deliberately a
    separate endpoint from the generic /transitions, which is client-only
    (see test_non_owning_bidder_cannot_transition_a_job_even_the_accepted_
    to_in_progress_edge) — this is the provider's equivalent action, not a
    relaxation of that rule."""
    job = _get_accepted_provider_job_or_403(db, job_id, current_user.id)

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

    db.commit()
    db.refresh(job)
    return job


@app.post("/jobs/{job_id}/complete", response_model=JobRead)
def complete_job(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Job:
    """The accepted PROVIDER marking work as complete. Atomically: moves
    the job to COMPLETED, awards coins (idempotent — see
    reward_service.award_job_completion_coins), and notifies both parties.
    All in one transaction, committed together (see class docstrings on
    CoinTransaction/CoinWallet for the idempotency guarantee)."""
    job = _get_accepted_provider_job_or_403(db, job_id, current_user.id)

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
        title="Job completed",
        body=f"\"{job.title}\" has been marked complete.",
        reference_id=job.id,
    )

    db.commit()
    db.refresh(job)
    return job


def _get_conversation_or_404(db: Session, conversation_id: int) -> Conversation:
    conversation = db.get(Conversation, conversation_id)
    if conversation is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Conversation not found")
    return conversation


def _authorize_conversation(conversation: Conversation, user_id: int) -> None:
    if not can_access_conversation(conversation, user_id):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized for this conversation"
        )


@app.get("/users/me/conversations", response_model=list[ConversationRead])
def list_my_conversations(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Conversation]:
    """Backs the Messages tab's conversation list — every conversation the
    current user is a legitimate participant in, as either client or
    provider."""
    return list(
        db.scalars(
            select(Conversation).where(
                (Conversation.client_id == current_user.id)
                | (Conversation.provider_id == current_user.id)
            )
        )
    )


@app.get("/jobs/{job_id}/conversation", response_model=ConversationRead)
def get_job_conversation(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Conversation:
    """Only exists once a bid has been accepted (see
    bid_service.accept_bid) — a job with no accepted bid has no
    conversation at all, not an empty one."""
    _get_job_or_404(db, job_id)
    conversation = db.scalar(select(Conversation).where(Conversation.job_id == job_id))
    if conversation is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="No conversation for this job yet"
        )
    _authorize_conversation(conversation, current_user.id)
    return conversation


@app.get("/conversations/{conversation_id}/messages", response_model=list[MessageRead])
def list_conversation_messages(
    conversation_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Message]:
    conversation = _get_conversation_or_404(db, conversation_id)
    _authorize_conversation(conversation, current_user.id)
    return list(
        db.scalars(
            select(Message).where(Message.conversation_id == conversation_id).order_by(Message.created_at)
        )
    )


@app.post(
    "/conversations/{conversation_id}/messages", response_model=MessageRead, status_code=status.HTTP_201_CREATED
)
async def create_conversation_message(
    conversation_id: int,
    payload: MessageCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Message:
    conversation = _get_conversation_or_404(db, conversation_id)
    _authorize_conversation(conversation, current_user.id)

    message = Message(conversation_id=conversation_id, sender_id=current_user.id, body=payload.body)
    db.add(message)
    other_id = (
        conversation.provider_id if current_user.id == conversation.client_id else conversation.client_id
    )
    notify(
        db,
        user_id=other_id,
        type=NotificationType.MESSAGE_RECEIVED,
        title="New message",
        body=payload.body[:120],
        reference_id=conversation.job_id,
    )
    db.commit()
    db.refresh(message)

    # Also pushed over the REST response — this just fans it out to anyone
    # already connected via the WebSocket for the same conversation.
    await conversation_connections.broadcast(
        conversation_id,
        {"id": message.id, "conversation_id": conversation_id, "sender_id": current_user.id, "body": message.body},
    )
    return message


@app.websocket("/ws/conversations/{conversation_id}")
async def websocket_conversation(
    websocket: WebSocket,
    conversation_id: int,
    token: str | None = Query(default=None),
    db: Session = Depends(get_db),
) -> None:
    """Real-time chat companion to the REST endpoints above — same
    authorization rule (client or provider on the conversation's job
    only). Auth is a `?token=` query param rather than a header, since
    browsers/Flutter's web_socket_channel can't attach custom headers to
    the WebSocket handshake. In-memory fan-out only (see app/ws_manager.py
    docstring) — fine for one dev/test process, not for multiple
    instances. Uses `Depends(get_db)` rather than constructing a session
    directly, so it honors the same test-database override HTTP routes
    get — a hand-rolled `SessionLocal()` here would silently talk to the
    real dev database even during tests."""
    if token is None:
        await websocket.close(code=4401)
        return
    user = decode_access_token(token, db)
    if user is None:
        await websocket.close(code=4401)
        return

    conversation = db.get(Conversation, conversation_id)
    if conversation is None or not can_access_conversation(conversation, user.id):
        await websocket.close(code=4403)
        return

    await conversation_connections.connect(conversation_id, websocket)
    try:
        while True:
            data = await websocket.receive_json()
            body = str(data.get("body") or "").strip()
            if not body:
                continue

            message = Message(conversation_id=conversation_id, sender_id=user.id, body=body)
            db.add(message)
            other_id = conversation.provider_id if user.id == conversation.client_id else conversation.client_id
            notify(
                db,
                user_id=other_id,
                type=NotificationType.MESSAGE_RECEIVED,
                title="New message",
                body=body[:120],
                reference_id=conversation.job_id,
            )
            db.commit()
            db.refresh(message)

            await conversation_connections.broadcast(
                conversation_id,
                {"id": message.id, "conversation_id": conversation_id, "sender_id": user.id, "body": body},
            )
    except WebSocketDisconnect:
        pass
    finally:
        conversation_connections.disconnect(conversation_id, websocket)


@app.get("/wallet", response_model=CoinWalletRead)
def get_wallet(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> CoinWallet:
    return get_or_create_wallet(db, current_user.id)


@app.get("/wallet/transactions", response_model=list[CoinTransactionRead])
def list_wallet_transactions(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[CoinTransaction]:
    return list(
        db.scalars(
            select(CoinTransaction)
            .where(CoinTransaction.user_id == current_user.id)
            .order_by(CoinTransaction.created_at.desc())
        )
    )


@app.get("/rewards", response_model=list[RewardRead])
def list_rewards(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Reward]:
    return list(db.scalars(select(Reward).where(Reward.is_active)))


@app.post("/rewards/{reward_id}/redeem", response_model=CoinTransactionRead)
def redeem_reward_endpoint(
    reward_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> CoinTransaction:
    try:
        return redeem_reward(db, user_id=current_user.id, reward_id=reward_id)
    except RewardNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc
    except InsufficientCoinsError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc


@app.get("/notifications", response_model=list[NotificationRead])
def list_notifications(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Notification]:
    return list(
        db.scalars(
            select(Notification)
            .where(Notification.user_id == current_user.id)
            .order_by(Notification.created_at.desc())
        )
    )


@app.post("/notifications/{notification_id}/read", response_model=NotificationRead)
def mark_notification_read(
    notification_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Notification:
    notification = db.get(Notification, notification_id)
    if notification is None or notification.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Notification not found")
    notification.is_read = True
    db.commit()
    db.refresh(notification)
    return notification
