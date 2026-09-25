import datetime
import decimal

from pydantic import BaseModel, ConfigDict, Field, computed_field

from app.models import (
    BidStatus,
    CoinTransactionType,
    DevicePlatform,
    DisputeResolution,
    JobStatus,
    NotificationType,
    PaymentMethod,
    UserRole,
)
from app.services.job_query_service import EngagementStage
from app.services.storage_service import public_url as storage_public_url


class UserRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    email: str
    full_name: str
    # Safe here specifically because this is the account's own owner
    # reading their own field back — contact_service's gating is about
    # exposing it to someone ELSE (a hired provider, only once a job is
    # done). It is still never included in ParticipantRead, /jobs, or
    # /jobs/{id}/bids.
    phone_number: str
    role: UserRole
    avatar_url: str | None = None
    # So the client can decide whether to show admin-only screens/entry
    # points. Every admin route still checks this server-side too — this
    # is a UI hint, never itself a grant of access.
    is_admin: bool = False
    # Only ever non-null/non-zero for a PROVIDER — see User.rating_avg.
    rating_avg: float | None = None
    rating_count: int = 0
    # Only ever non-zero for a PROVIDER — see User.jobs_completed_count.
    jobs_completed_count: int = 0
    created_at: datetime.datetime


class ParticipantRead(BaseModel):
    """The public face of a user, as shown to the other party in an accepted
    job: who they are and what they look like, and nothing else.

    Notably no email and no phone number — a chat header needs a name and a
    picture, not contact details, and contact details stay behind
    contact_service's rules.
    """

    model_config = ConfigDict(from_attributes=True)

    id: int
    full_name: str
    avatar_url: str | None = None
    role: UserRole
    # Only ever non-null/non-zero for a PROVIDER — see User.rating_avg.
    rating_avg: float | None = None
    rating_count: int = 0
    # Only ever non-zero for a PROVIDER — see User.jobs_completed_count.
    jobs_completed_count: int = 0
    # When this account was created — lets the UI show "on Sahayog since
    # ...". Harmless to expose to the other party (unlike phone_number or
    # email), same reasoning as avatar_url already being here.
    created_at: datetime.datetime


class UserProfileUpdate(BaseModel):
    full_name: str | None = Field(default=None, min_length=1, max_length=120)
    # Null clears the picture; omitting the field leaves it alone.
    avatar_url: str | None = None


class ChangePasswordRequest(BaseModel):
    current_password: str
    # No min_length here — RegisterRequest.password has none either; the
    # mobile form is where password strength is actually enforced today.
    new_password: str


class DeviceTokenRegister(BaseModel):
    token: str
    platform: DevicePlatform


class DeviceTokenUnregister(BaseModel):
    token: str


class DeleteAccountRequest(BaseModel):
    # Optional: a Google-only account (no hashed_password at all) has
    # nothing to confirm with — the route treats that case as already
    # confirmed by the session token itself, same reasoning login() already
    # applies to a None hash.
    password: str | None = None


class UserStatsRead(BaseModel):
    """A role-shaped activity summary for the caller's own profile — never
    fields that don't apply to their role (kept at their zero/null default
    instead), same convention ParticipantRead already uses for
    provider-only fields."""

    role: UserRole
    # Provider-only.
    jobs_bid_count: int = 0
    jobs_accepted_count: int = 0
    jobs_completed_count: int = 0
    rating_avg: float | None = None
    rating_count: int = 0
    # Client-only.
    jobs_posted_count: int = 0
    jobs_closed_count: int = 0
    active_requests_count: int = 0


class UserLocationUpdate(BaseModel):
    latitude: float
    longitude: float


class CategoryRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    slug: str
    description: str | None = None
    parent_category_id: int | None = None
    is_active: bool
    sort_order: int


class ProviderCategoriesUpdate(BaseModel):
    category_ids: list[int]


class JobAttachmentRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    job_id: int
    storage_key: str
    original_file_name: str
    mime_type: str
    file_size_bytes: int
    sort_order: int

    @computed_field  # type: ignore[prop-decorator]
    @property
    def url(self) -> str:
        return storage_public_url(self.storage_key)


class JobRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    description: str
    category_id: int
    # What the client asked to pay when they posted the job. NOT what the
    # job costs once an offer has been accepted — see `agreed_amount`.
    offered_amount: decimal.Decimal
    # The price both sides are actually bound to: the accepted offer's
    # amount, or null while nothing has been accepted. Every screen that
    # shows "the price" of an accepted job must show this, which is the
    # whole reason it exists — reading `offered_amount` there is what made
    # an accepted counter-offer display as the original asking price.
    agreed_amount: decimal.Decimal | None = None
    latitude: float | None = None
    longitude: float | None = None
    address: str | None = None
    status: JobStatus
    accepted_bid_id: int | None = None
    accepted_provider: ParticipantRead | None = None
    client: ParticipantRead | None = None
    # True when this job's category is one the calling provider registered.
    # A ranking/labelling hint for the feed — never a reason to hide a job.
    matches_my_services: bool = False
    # Live offers awaiting the client's decision. Only meaningful to the
    # job's own client, who is the only one allowed to see all the offers.
    open_offer_count: int = 0
    # The two independent halves of the Dual-Handshake settlement — see
    # app/services/payment_service.py. The job only reaches CLOSED once
    # both are true; either alone means it is COMPLETED and waiting on the
    # other party.
    job_done_confirmed: bool = False
    payment_received_confirmed: bool = False
    cancelled_at: datetime.datetime | None = None
    cancellation_reason: str | None = None
    # Set only once an admin has resolved a DISPUTED job — see
    # app/services/payment_service.py:resolve_dispute. Stays on the record
    # even after a REOPEN moves the job on, so a job's history isn't lost.
    dispute_resolution: DisputeResolution | None = None
    dispute_resolution_note: str | None = None
    dispute_resolved_at: datetime.datetime | None = None
    # Set once the client has rated the provider (see
    # app/services/rating_service.py) — null before that, including for
    # every non-CLOSED job. Lets the client's UI show a submitted rating
    # instead of asking again.
    rating_stars: int | None = None
    created_at: datetime.datetime | None = None


class JobCreate(BaseModel):
    title: str
    description: str
    category_id: int
    offered_amount: decimal.Decimal = Field(gt=0)
    latitude: float | None = None
    longitude: float | None = None
    address: str | None = None
    # Post it live in the same transaction that creates it. Creating a job
    # and publishing it used to be two separate requests, so a failure
    # between them left a request the client believed they had posted
    # sitting invisible as a DRAFT.
    publish: bool = True


class JobTransitionRequest(BaseModel):
    target_status: JobStatus


class JobUpdate(BaseModel):
    """A partial edit — every field optional, so the client only sends what
    actually changed. Legal only while the job is still open for
    negotiation (see job_service.is_editable); once a bid is accepted,
    nothing here is reachable."""

    title: str | None = None
    description: str | None = None
    category_id: int | None = None
    offered_amount: decimal.Decimal | None = Field(default=None, gt=0)
    latitude: float | None = None
    longitude: float | None = None
    address: str | None = None


class JobCancelRequest(BaseModel):
    # Optional before a bid is accepted, required after — enforced in
    # job_service.cancel_job, not here, since the rule depends on the
    # job's own state, not just the request shape.
    reason: str | None = Field(default=None, max_length=500)


class DisputeResolveRequest(BaseModel):
    outcome: DisputeResolution
    # Always required — an admin overriding two people's account of what
    # happened is owed a real explanation, on the record.
    note: str = Field(min_length=1, max_length=1000)


class JobLocationRead(BaseModel):
    latitude: float | None
    longitude: float | None
    address: str | None


class JobRouteRead(BaseModel):
    distance_km: float
    # A straight-line-distance-based estimate, not a routed travel time —
    # no routing service (OSRM/OpenRouteService/Google) is configured. See
    # app/services/location_service.py.
    estimated_travel_time_minutes: int


class BidCreate(BaseModel):
    amount: decimal.Decimal = Field(gt=0)
    # Why this price. Optional, but the app asks for it on every
    # counter-offer — a different number with no explanation is the thing
    # clients cannot act on.
    note: str | None = Field(default=None, max_length=500)


class BidRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    job_id: int
    provider_id: int
    amount: decimal.Decimal
    note: str | None = None
    status: BidStatus
    provider: ParticipantRead | None = None
    created_at: datetime.datetime | None = None
    updated_at: datetime.datetime | None = None


class JobEngagementRead(BaseModel):
    """One row of a provider's own work list: the job, their offer on it,
    and what stage that adds up to. The stage is computed on the server so
    the app never has to infer "am I hired?" from two status strings."""

    job: JobRead
    my_offer: BidRead
    stage: EngagementStage


class PaymentRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    job_id: int
    amount: decimal.Decimal
    # Only set once the provider has confirmed — null until then, since the
    # client's confirmation doesn't carry a method.
    method: PaymentMethod | None = None
    client_confirmed_at: datetime.datetime | None = None
    provider_confirmed_at: datetime.datetime | None = None
    external_reference: str | None = None


class RatingCreate(BaseModel):
    stars: int = Field(ge=1, le=5)


class RatingRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    job_id: int
    stars: int
    created_at: datetime.datetime


class PaymentConfirmRequest(BaseModel):
    """Deliberately carries the method rather than assuming cash, so a
    gateway-confirmed payment later uses the same endpoint and the same
    state transition."""

    method: PaymentMethod = PaymentMethod.CASH_ON_COMPLETION
    external_reference: str | None = None


class RegisterRequest(BaseModel):
    email: str
    full_name: str
    phone_number: str
    password: str
    role: UserRole = UserRole.CLIENT
    # A provider's services, chosen during sign-up. Registering them here
    # means a new provider's feed is already ranked for their trade on
    # first launch instead of demanding they go and pick a category before
    # anything shows up.
    category_ids: list[int] = Field(default_factory=list)
    avatar_url: str | None = None


class LoginRequest(BaseModel):
    email: str
    password: str


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"


class PasswordResetRequest(BaseModel):
    email: str


class PasswordResetConfirmRequest(BaseModel):
    email: str
    code: str
    new_password: str = Field(min_length=8)


class SecurityQuestionRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    text: str


class SecurityAnswerInput(BaseModel):
    question_id: int
    answer: str = Field(min_length=1)


class SetSecurityAnswersRequest(BaseModel):
    answers: list[SecurityAnswerInput]


class SecurityQuestionResetRequest(BaseModel):
    email: str


class SecurityQuestionResetConfirmRequest(BaseModel):
    email: str
    answers: list[SecurityAnswerInput]
    new_password: str = Field(min_length=8)


class GoogleSignInRequest(BaseModel):
    id_token: str


class GoogleSignInResponse(BaseModel):
    """Either a normal login (an account with this email already exists) or
    a "finish signing up" prompt (it doesn't) — never both. `access_token`
    is set for the former, `signup_token` for the latter."""

    needs_registration: bool
    access_token: str | None = None
    token_type: str = "bearer"
    signup_token: str | None = None
    full_name: str | None = None
    avatar_url: str | None = None


class GoogleCompleteRegistrationRequest(BaseModel):
    signup_token: str
    phone_number: str
    role: UserRole = UserRole.CLIENT
    category_ids: list[int] = Field(default_factory=list)


class ContactRead(BaseModel):
    phone_number: str


class ConversationRead(BaseModel):
    """A thread, with enough about the other person and the job to render a
    chat header and an inbox row without a second round trip.

    `other_participant` is resolved server-side from the conversation's real
    participants — which exist only because a bid was accepted — so it is
    correct in both directions and can never be the wrong person.
    """

    model_config = ConfigDict(from_attributes=True)

    id: int
    job_id: int
    client_id: int
    provider_id: int
    other_participant: ParticipantRead | None = None
    job_title: str | None = None
    job_status: JobStatus | None = None
    agreed_amount: decimal.Decimal | None = None
    unread_count: int = 0
    last_message_at: datetime.datetime | None = None


class MessageCreate(BaseModel):
    body: str = Field(min_length=1)


class MessageRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    conversation_id: int
    sender_id: int
    body: str
    is_system: bool = False
    created_at: datetime.datetime | None = None
    read_at: datetime.datetime | None = None


class CoinWalletRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    balance: int


class CoinTransactionRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    amount: int
    type: CoinTransactionType
    reference_type: str | None = None
    reference_id: int | None = None
    description: str


class RewardRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    description: str | None = None
    cost: int
    is_active: bool


class NotificationRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    type: NotificationType
    title: str
    body: str
    reference_id: int | None = None
    is_read: bool
    created_at: datetime.datetime | None = None


class NotificationSummaryRead(BaseModel):
    """Everything the app's red dots are drawn from, in one request.

    Server-side and per-account by construction: it cannot show another
    account's state, it survives a restart, and it only changes when
    something is genuinely read.
    """

    unread_total: int
    unread_messages: int
    # job id (as a string, since JSON object keys are strings) -> unread
    # job-progress notifications for that job.
    unread_by_job: dict[str, int]


class NotificationReadRequest(BaseModel):
    notification_ids: list[int] = Field(default_factory=list)
    # Marks everything referring to one job as read — what "the user opened
    # this job and saw what changed" actually means.
    job_id: int | None = None
    all: bool = False


class GeocodeSuggestion(BaseModel):
    """One address result — an autocomplete candidate, or the single best
    match for a reverse-geocoded coordinate. Same shape either way, since
    both are "here is a place with this label and this coordinate"."""

    formatted: str
    latitude: float
    longitude: float


class SavedAddressCreate(BaseModel):
    # What the person calls it ("Home", "Mum's place") — shown instead of
    # the raw address in the picker, the way a contacts app shows a name
    # instead of a phone number.
    label: str = Field(min_length=1, max_length=60)
    address: str = Field(min_length=1, max_length=500)
    latitude: float
    longitude: float


class SavedAddressRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    label: str
    address: str
    latitude: float
    longitude: float
