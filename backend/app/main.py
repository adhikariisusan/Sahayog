from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import (
    Depends,
    FastAPI,
    File,
    HTTPException,
    Query,
    Response,
    UploadFile,
    WebSocket,
    WebSocketDisconnect,
    status,
)
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import delete, func, select
from sqlalchemy.orm import Session

from app.config import settings
from app.database import engine, get_db
from app.models import (
    Bid,
    BidStatus,
    Category,
    CoinTransaction,
    CoinWallet,
    Conversation,
    Job,
    JobAttachment,
    JobStatus,
    Message,
    Notification,
    NotificationType,
    ProviderCategory,
    Reward,
    SavedAddress,
    SecurityQuestion,
    User,
    UserRole,
)
from app.schema_check import verify_schema_is_current
from app.schemas import (
    BidCreate,
    BidRead,
    CategoryRead,
    CoinTransactionRead,
    CoinWalletRead,
    ContactRead,
    ConversationRead,
    DisputeResolveRequest,
    GeocodeSuggestion,
    GoogleCompleteRegistrationRequest,
    GoogleSignInRequest,
    GoogleSignInResponse,
    JobAttachmentRead,
    JobCancelRequest,
    JobCreate,
    JobEngagementRead,
    JobLocationRead,
    JobRead,
    JobRouteRead,
    JobTransitionRequest,
    JobUpdate,
    LoginRequest,
    MessageCreate,
    MessageRead,
    NotificationRead,
    NotificationReadRequest,
    NotificationSummaryRead,
    PasswordResetConfirmRequest,
    PasswordResetRequest,
    PaymentConfirmRequest,
    PaymentRead,
    ProviderCategoriesUpdate,
    RatingCreate,
    RatingRead,
    RegisterRequest,
    RewardRead,
    SavedAddressCreate,
    SavedAddressRead,
    SecurityQuestionRead,
    SecurityQuestionResetConfirmRequest,
    SecurityQuestionResetRequest,
    SetSecurityAnswersRequest,
    TokenResponse,
    UserLocationUpdate,
    UserProfileUpdate,
    UserRead,
)
from app.security import (
    create_access_token,
    create_google_signup_token,
    decode_access_token,
    decode_google_signup_token,
    get_current_user,
    hash_password,
    verify_password,
)
from app.serializers import bid_read, conversation_read, job_read, job_reads
from app.services import geocoding_service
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
from app.services.chat_service import (
    can_access_conversation,
    mark_conversation_read,
    post_system_message,
    unread_message_predicates,
)
from app.services.contact_service import (
    ContactNotAvailableError,
    get_client_contact_for_provider,
)
from app.services.geocoding_service import (
    GeocodingNotConfiguredError,
    GeocodingUpstreamError,
)
from app.services.google_auth_service import (
    GoogleSignInNotConfiguredError,
    InvalidGoogleTokenError,
    verify_google_id_token,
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
from app.services.notification_service import (
    mark_read,
    notify,
    unread_count,
    unread_counts_by_job,
)
from app.services.payment_service import (
    DisputeNotAllowedError,
    PaymentNotAllowedError,
    confirm_job_done,
    confirm_payment,
    get_payment,
    raise_dispute,
    resolve_dispute,
)
from app.services.email_service import EmailNotConfiguredError, EmailSendError
from app.services.password_reset_service import (
    PasswordResetNotAllowedError,
    confirm_reset,
    request_reset,
)
from app.services.rating_service import RatingNotAllowedError, rate_provider
from app.services.reward_service import (
    InsufficientCoinsError,
    RewardNotFoundError,
    award_job_completion_coins,
    get_or_create_wallet,
    redeem_reward,
)
from app.services.security_question_service import (
    SecurityQuestionsNotAllowedError,
    confirm_security_reset,
    list_active_questions,
    questions_for_reset,
    set_answers,
)
from app.services.storage_service import (
    StorageNotConfiguredError,
    StorageUploadError,
    upload_object,
)
from app.ws_manager import conversation_connections


@asynccontextmanager
async def lifespan(app: FastAPI) -> AsyncIterator[None]:
    """Check once, at startup, that the database is actually migrated.

    Without this a checkout ahead of its database answers every single
    request with a 500 and an `UndefinedColumn` in the log — nothing on the
    surface says "you forgot to run the migrations". See app/schema_check.py.
    """
    verify_schema_is_current(engine, strict=settings.environment == "production")
    yield


app = FastAPI(title="Sahayog API", lifespan=lifespan)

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


def _replace_provider_categories(db: Session, provider_id: int, category_ids: set[int]) -> None:
    """Sets a provider's services to exactly `category_ids`.

    A full replace rather than an incremental diff, so submitting the same
    selection twice (a double-tapped Save, a retry) converges on the same
    rows instead of accumulating duplicates — provider_categories already
    has a unique (provider_id, category_id) constraint backing that up.
    """
    db.query(ProviderCategory).filter(ProviderCategory.provider_id == provider_id).delete()
    for category_id in sorted(category_ids):
        db.add(ProviderCategory(provider_id=provider_id, category_id=category_id))
    db.flush()


def _validate_category_ids(db: Session, category_ids: set[int]) -> None:
    if not category_ids:
        return
    found_ids = set(
        db.scalars(select(Category.id).where(Category.id.in_(category_ids), Category.is_active))
    )
    missing = category_ids - found_ids
    if missing:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Invalid category ids: {sorted(missing)}",
        )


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
        avatar_url=payload.avatar_url,
        hashed_password=hash_password(payload.password),
    )
    db.add(user)
    db.flush()
    db.add(CoinWallet(user_id=user.id, balance=0))

    # A provider registers the services they offer as part of signing up, so
    # their very first job feed is already ranked for their trade. Silently
    # ignored for a CLIENT, who has no services.
    if payload.category_ids:
        _validate_category_ids(db, set(payload.category_ids))
        _replace_provider_categories(db, user.id, set(payload.category_ids))

    db.commit()

    return TokenResponse(access_token=create_access_token(user.email, user.role))


@app.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)) -> TokenResponse:
    user = db.scalar(select(User).where(User.email == payload.email))
    if user is None or not verify_password(payload.password, user.hashed_password):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Incorrect email or password")

    return TokenResponse(access_token=create_access_token(user.email, user.role))


@app.post("/auth/password-reset/request")
def request_password_reset(payload: PasswordResetRequest, db: Session = Depends(get_db)) -> dict[str, str]:
    """Always reports success, regardless of whether the email actually has
    an account — see password_reset_service.request_reset for why."""
    try:
        request_reset(db, payload.email)
    except EmailNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc)) from exc
    except EmailSendError as exc:
        raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc
    return {"detail": "If that email has an account, a reset code was sent."}


@app.post("/auth/password-reset/confirm", response_model=TokenResponse)
def confirm_password_reset(
    payload: PasswordResetConfirmRequest, db: Session = Depends(get_db)
) -> TokenResponse:
    """Sets the new password and logs the account in immediately — same
    shape as /login and /register, so the client doesn't need a separate
    round trip just to end up signed in after resetting."""
    try:
        user = confirm_reset(db, payload.email, payload.code, payload.new_password)
    except PasswordResetNotAllowedError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    return TokenResponse(access_token=create_access_token(user.email, user.role))


@app.get("/security-questions", response_model=list[SecurityQuestionRead])
def list_security_questions(db: Session = Depends(get_db)) -> list[SecurityQuestion]:
    """The catalog a user picks two from when setting up account recovery
    (PUT /users/me/security-questions). No auth required — this is public,
    non-identifying data (the possible questions, not anyone's answers)."""
    return list_active_questions(db)


@app.put("/users/me/security-questions", status_code=status.HTTP_204_NO_CONTENT)
def set_my_security_answers(
    payload: SetSecurityAnswersRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> None:
    """Sets, or replaces, the two security-question answers this account
    recovers with — entirely optional; an account that never calls this
    simply has no self-serve recovery via /auth/password-reset/security-questions/*."""
    try:
        set_answers(db, current_user, [(a.question_id, a.answer) for a in payload.answers])
    except SecurityQuestionsNotAllowedError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc


@app.post("/auth/password-reset/security-questions/start", response_model=list[SecurityQuestionRead])
def start_security_question_reset(
    payload: SecurityQuestionResetRequest, db: Session = Depends(get_db)
) -> list[SecurityQuestion]:
    """The two questions to prompt for. Unlike POST /auth/password-reset/
    request, this can't hide whether the email has an account with
    security questions set up — see questions_for_reset's docstring."""
    questions = questions_for_reset(db, payload.email)
    if questions is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No account found, or security questions aren't set up for it.",
        )
    return questions


@app.post("/auth/password-reset/security-questions/confirm", response_model=TokenResponse)
def confirm_security_question_reset(
    payload: SecurityQuestionResetConfirmRequest, db: Session = Depends(get_db)
) -> TokenResponse:
    """Same idea as /auth/password-reset/confirm: sets the new password and
    logs the account in immediately."""
    try:
        user = confirm_security_reset(
            db,
            payload.email,
            {a.question_id: a.answer for a in payload.answers},
            payload.new_password,
        )
    except SecurityQuestionsNotAllowedError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    return TokenResponse(access_token=create_access_token(user.email, user.role))


@app.post("/auth/google", response_model=GoogleSignInResponse)
def google_sign_in(payload: GoogleSignInRequest, db: Session = Depends(get_db)) -> GoogleSignInResponse:
    """Verifies the Google ID token and either logs an existing account in
    directly, or hands back a short-lived signup_token for
    /auth/google/complete-registration — role is picked at signup and never
    editable afterward (see UserProfileUpdate), so a brand-new user still
    needs that one extra step, same as email/password registration."""
    try:
        claims = verify_google_id_token(payload.id_token)
    except GoogleSignInNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc)) from exc
    except InvalidGoogleTokenError as exc:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail=str(exc)) from exc

    user = db.scalar(select(User).where(User.email == claims["email"]))
    if user is not None:
        # Google has already verified they own this email, so an existing
        # password account with the same address is safe to log straight
        # into — no separate "link your account" step needed.
        return GoogleSignInResponse(
            needs_registration=False, access_token=create_access_token(user.email, user.role)
        )

    return GoogleSignInResponse(
        needs_registration=True,
        signup_token=create_google_signup_token(claims["email"], claims["full_name"], claims["avatar_url"]),
        full_name=claims["full_name"],
        avatar_url=claims["avatar_url"],
    )


@app.post(
    "/auth/google/complete-registration", response_model=TokenResponse, status_code=status.HTTP_201_CREATED
)
def google_complete_registration(
    payload: GoogleCompleteRegistrationRequest, db: Session = Depends(get_db)
) -> TokenResponse:
    signup_claims = decode_google_signup_token(payload.signup_token)
    if signup_claims is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Google sign-up session expired. Please try again."
        )

    email = signup_claims["email"]
    existing = db.scalar(select(User).where(User.email == email))
    if existing is not None:
        # Someone else finished registering with this email in the window
        # between /auth/google and this call — treat exactly like the
        # password-registration race in register() above.
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email already registered")

    user = User(
        email=email,
        full_name=signup_claims["full_name"],
        phone_number=payload.phone_number,
        role=payload.role,
        avatar_url=signup_claims["avatar_url"],
        hashed_password=None,
    )
    db.add(user)
    db.flush()
    db.add(CoinWallet(user_id=user.id, balance=0))

    if payload.category_ids:
        _validate_category_ids(db, set(payload.category_ids))
        _replace_provider_categories(db, user.id, set(payload.category_ids))

    db.commit()

    return TokenResponse(access_token=create_access_token(user.email, user.role))


@app.get("/users/me", response_model=UserRead)
def get_me(current_user: User = Depends(get_current_user)) -> User:
    return current_user


@app.patch("/users/me", response_model=UserRead)
def update_me(
    payload: UserProfileUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> User:
    """Edit the parts of a profile the owner controls. `avatar_url` is what
    the other party sees in a chat header; `full_name` is what they are
    called there."""
    fields = payload.model_dump(exclude_unset=True)
    if fields.get("full_name"):
        current_user.full_name = fields["full_name"].strip()
    if "avatar_url" in fields:
        avatar = fields["avatar_url"]
        current_user.avatar_url = avatar.strip() if isinstance(avatar, str) and avatar.strip() else None
    db.commit()
    db.refresh(current_user)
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


@app.get("/geocode/autocomplete", response_model=list[GeocodeSuggestion])
async def geocode_autocomplete(
    query: str = Query(min_length=1, max_length=200),
    near_lat: float | None = Query(default=None),
    near_lon: float | None = Query(default=None),
    current_user: User = Depends(get_current_user),
) -> list[GeocodeSuggestion]:
    """Address suggestions as the client types — proxied through Geoapify
    server-side so the mobile app never holds a key that can search (see
    app/services/geocoding_service.py). Auth-required like every other
    route, purely so an anonymous caller can't spend the project's quota.
    """
    try:
        results = await geocoding_service.autocomplete(query, near_lat=near_lat, near_lon=near_lon)
    except GeocodingNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc)) from exc
    except GeocodingUpstreamError as exc:
        raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc
    return [GeocodeSuggestion(**r) for r in results]


@app.get("/geocode/reverse", response_model=GeocodeSuggestion)
async def geocode_reverse(
    lat: float,
    lon: float,
    current_user: User = Depends(get_current_user),
) -> GeocodeSuggestion:
    """The best address for a coordinate — what the map picker resolves to
    as it's panned or as "use my current location" is used."""
    try:
        result = await geocoding_service.reverse(lat, lon)
    except GeocodingNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc)) from exc
    except GeocodingUpstreamError as exc:
        raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc
    return GeocodeSuggestion(**result)


_MAX_SAVED_ADDRESSES = 15


@app.get("/users/me/addresses", response_model=list[SavedAddressRead])
def list_my_addresses(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[SavedAddress]:
    return list(
        db.scalars(
            select(SavedAddress)
            .where(SavedAddress.user_id == current_user.id)
            .order_by(SavedAddress.created_at.desc())
        )
    )


@app.post("/users/me/addresses", response_model=SavedAddressRead, status_code=status.HTTP_201_CREATED)
def create_my_address(
    payload: SavedAddressCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> SavedAddress:
    existing_count = db.scalar(
        select(func.count()).select_from(SavedAddress).where(SavedAddress.user_id == current_user.id)
    )
    if existing_count and existing_count >= _MAX_SAVED_ADDRESSES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"You can save up to {_MAX_SAVED_ADDRESSES} addresses. Delete one to add another.",
        )

    address = SavedAddress(
        user_id=current_user.id,
        label=payload.label.strip(),
        address=payload.address.strip(),
        latitude=payload.latitude,
        longitude=payload.longitude,
    )
    db.add(address)
    db.commit()
    db.refresh(address)
    return address


@app.delete("/users/me/addresses/{address_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_my_address(
    address_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> None:
    address = db.get(SavedAddress, address_id)
    if address is None or address.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Saved address not found")
    db.delete(address)
    db.commit()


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
    _validate_category_ids(db, category_ids)

    _replace_provider_categories(db, current_user.id, category_ids)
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


@app.get("/jobs/{job_id}", response_model=JobRead)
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
    job = _get_job_or_404(db, job_id)
    _assert_can_view_job(db, job, current_user)
    return job_reads(db, [job], current_user, with_offer_counts=job.client_id == current_user.id)[0]


@app.get("/jobs/{job_id}/bids", response_model=list[BidRead])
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
    job = _get_job_or_404(db, job_id)
    _assert_can_view_job(db, job, current_user)
    return [
        bid_read(bid, include_provider=job.client_id == current_user.id)
        for bid in visible_bids_for(db, job, current_user)
    ]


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
async def create_job_attachment(
    job_id: int,
    file: UploadFile = File(...),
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


@app.get("/users/me/jobs", response_model=list[JobRead])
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


@app.get("/users/me/bids", response_model=list[BidRead])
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


@app.get("/users/me/engagements", response_model=list[JobEngagementRead])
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


@app.post("/jobs", response_model=JobRead, status_code=status.HTTP_201_CREATED)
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


@app.patch("/jobs/{job_id}", response_model=JobRead)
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


@app.post("/jobs/{job_id}/cancel", response_model=JobRead)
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


@app.delete("/jobs/{job_id}", status_code=status.HTTP_204_NO_CONTENT)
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


def _locked_job_or_404(db: Session, job_id: int) -> Job:
    """Load a job for a mutating operation, holding a row lock until this
    request commits or rolls back. Every write path below starts here, so
    two requests touching the same job are serialized by Postgres rather
    than interleaving between a check and the write that depends on it."""
    job = lock_job(db, job_id)
    if job is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Job not found")
    return job


@app.post("/jobs/{job_id}/bids", response_model=BidRead)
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


@app.post("/jobs/{job_id}/bids/accept-offer", response_model=BidRead)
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


@app.post("/jobs/{job_id}/bids/{bid_id}/accept", response_model=BidRead)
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


@app.post("/jobs/{job_id}/bids/{bid_id}/reject", response_model=BidRead)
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


@app.post("/jobs/{job_id}/bids/{bid_id}/withdraw", response_model=BidRead)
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


@app.post("/jobs/{job_id}/transitions", response_model=JobRead)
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


def _get_accepted_provider_job_or_403(db: Session, job_id: int, provider_id: int) -> Job:
    job = _locked_job_or_404(db, job_id)
    if job.accepted_bid is None or job.accepted_bid.provider_id != provider_id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the provider doing this job can update it",
        )
    return job


@app.post("/jobs/{job_id}/start", response_model=JobRead)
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


@app.post("/jobs/{job_id}/complete", response_model=JobRead)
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


@app.post("/jobs/{job_id}/payments/confirm", response_model=PaymentRead)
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


@app.post("/jobs/{job_id}/payments/confirm-job-done", response_model=PaymentRead)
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


@app.post("/jobs/{job_id}/ratings", response_model=RatingRead, status_code=status.HTTP_201_CREATED)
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


@app.post("/jobs/{job_id}/disputes", response_model=JobRead)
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


@app.get("/admin/disputed-jobs", response_model=list[JobRead])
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


@app.post("/jobs/{job_id}/disputes/resolve", response_model=JobRead)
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


@app.get("/jobs/{job_id}/payment", response_model=PaymentRead)
def get_job_payment(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> PaymentRead:
    """The payment record for a job, visible to both parties — so a client
    never has to take the app's word for it that a job is closed."""
    job = _get_job_or_404(db, job_id)
    _assert_can_view_job(db, job, current_user)
    payment = get_payment(db, job_id)
    if payment is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Payment has not been confirmed yet"
        )
    return PaymentRead.model_validate(payment)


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
) -> list[ConversationRead]:
    """Backs the Messages tab — every conversation the current user is a
    legitimate participant in, each already carrying who the other person
    is, what the job is, the agreed price and the unread count.

    All of that is resolved server-side from the accepted bid, so an inbox
    row and a chat header can name a real person instead of a job id.
    """
    conversations = list(
        db.scalars(
            select(Conversation).where(
                (Conversation.client_id == current_user.id)
                | (Conversation.provider_id == current_user.id)
            )
        )
    )
    reads = [conversation_read(db, c, current_user) for c in conversations]
    reads.sort(key=lambda c: (c.last_message_at is not None, c.last_message_at), reverse=True)
    return reads


@app.get("/conversations/{conversation_id}", response_model=ConversationRead)
def get_conversation(
    conversation_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> ConversationRead:
    """One thread, with its participants resolved. What the chat header
    reads on open and on refresh, so the name and picture at the top always
    come from the server's view of who is actually on this job."""
    conversation = _get_conversation_or_404(db, conversation_id)
    _authorize_conversation(conversation, current_user.id)
    return conversation_read(db, conversation, current_user)


@app.get("/jobs/{job_id}/conversation", response_model=ConversationRead)
def get_job_conversation(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> ConversationRead:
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
    return conversation_read(db, conversation, current_user)


@app.get("/conversations/{conversation_id}/messages", response_model=list[MessageRead])
def list_conversation_messages(
    conversation_id: int,
    mark_read_on_open: bool = Query(default=True),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Message]:
    """The thread's history. Reading it marks the other party's messages as
    read by default — the unread dot has to clear because the user actually
    looked, and "opened the thread and fetched its messages" is what looking
    means."""
    conversation = _get_conversation_or_404(db, conversation_id)
    _authorize_conversation(conversation, current_user.id)
    messages = list(
        db.scalars(
            select(Message).where(Message.conversation_id == conversation_id).order_by(Message.created_at)
        )
    )
    if mark_read_on_open:
        if mark_conversation_read(db, conversation_id, current_user.id):
            db.commit()
        # Also clear the message notifications for this job, so opening the
        # thread doesn't leave a stale dot on the bell.
        if mark_read(
            db,
            user_id=current_user.id,
            job_id=conversation.job_id,
            types=frozenset({NotificationType.MESSAGE_RECEIVED}),
        ):
            db.commit()
    return messages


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
        {
            "id": message.id,
            "conversation_id": conversation_id,
            "sender_id": current_user.id,
            "body": message.body,
            "created_at": message.created_at.isoformat(),
        },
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
                {
                    "id": message.id,
                    "conversation_id": conversation_id,
                    "sender_id": user.id,
                    "body": body,
                    "created_at": message.created_at.isoformat(),
                },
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
    unread_only: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Notification]:
    query = select(Notification).where(Notification.user_id == current_user.id)
    if unread_only:
        query = query.where(Notification.is_read.is_(False))
    return list(db.scalars(query.order_by(Notification.created_at.desc(), Notification.id.desc())))


@app.get("/notifications/summary", response_model=NotificationSummaryRead)
def get_notification_summary(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> NotificationSummaryRead:
    """Everything the app's unread indicators are drawn from, in one call.

    Server-side and scoped to `current_user`, which is what makes a red dot
    survive a restart, disappear only when something was genuinely read, and
    never carry over from the account that was signed in before.
    """
    unread_messages = (
        db.scalar(
            select(func.count())
            .select_from(Message)
            .join(Conversation, Conversation.id == Message.conversation_id)
            .where(
                (Conversation.client_id == current_user.id)
                | (Conversation.provider_id == current_user.id),
                *unread_message_predicates(current_user.id),
            )
        )
        or 0
    )
    return NotificationSummaryRead(
        unread_total=unread_count(db, current_user.id),
        unread_messages=int(unread_messages),
        unread_by_job={str(k): v for k, v in unread_counts_by_job(db, current_user.id).items()},
    )


@app.post("/notifications/read", response_model=NotificationSummaryRead)
def mark_notifications_read(
    payload: NotificationReadRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> NotificationSummaryRead:
    """Mark notifications read — by id, by the job they refer to, or all of
    them — and return the refreshed summary so the caller's indicators come
    straight from the server rather than from a local guess about what it
    just changed.

    Always scoped to the caller, so no request can clear another account's
    state. Idempotent: marking read twice changes nothing the second time.
    """
    if mark_read(
        db,
        user_id=current_user.id,
        notification_ids=payload.notification_ids or None,
        job_id=payload.job_id,
        all_for_user=payload.all,
    ):
        db.commit()
    return get_notification_summary(db=db, current_user=current_user)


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
