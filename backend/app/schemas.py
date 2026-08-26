import decimal

from pydantic import BaseModel, ConfigDict, Field

from app.models import BidStatus, CoinTransactionType, JobStatus, NotificationType, UserRole


class UserRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    email: str
    full_name: str
    role: UserRole
    # Deliberately no phone_number here — see app/services/contact_service.py
    # for the only path that ever returns it.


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


class JobAttachmentCreate(BaseModel):
    storage_key: str
    original_file_name: str
    mime_type: str
    file_size_bytes: int = Field(gt=0)


class JobAttachmentRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    job_id: int
    storage_key: str
    original_file_name: str
    mime_type: str
    file_size_bytes: int
    sort_order: int


class JobRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    description: str
    category_id: int
    offered_amount: decimal.Decimal
    latitude: float | None = None
    longitude: float | None = None
    address: str | None = None
    status: JobStatus
    accepted_bid_id: int | None = None


class JobCreate(BaseModel):
    title: str
    description: str
    category_id: int
    offered_amount: decimal.Decimal = Field(gt=0)
    latitude: float | None = None
    longitude: float | None = None
    address: str | None = None


class JobTransitionRequest(BaseModel):
    target_status: JobStatus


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


class BidRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    job_id: int
    provider_id: int
    amount: decimal.Decimal
    status: BidStatus


class RegisterRequest(BaseModel):
    email: str
    full_name: str
    phone_number: str
    password: str
    role: UserRole = UserRole.CLIENT


class LoginRequest(BaseModel):
    email: str
    password: str


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"


class ContactRead(BaseModel):
    phone_number: str


class ConversationRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    job_id: int
    client_id: int
    provider_id: int


class MessageCreate(BaseModel):
    body: str = Field(min_length=1)


class MessageRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    conversation_id: int
    sender_id: int
    body: str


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
