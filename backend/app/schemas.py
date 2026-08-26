import decimal

from pydantic import BaseModel, ConfigDict, Field

from app.models import BidStatus, JobStatus, UserRole


class UserRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    email: str
    full_name: str
    role: UserRole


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
    status: JobStatus
    accepted_bid_id: int | None = None


class JobCreate(BaseModel):
    title: str
    description: str
    category_id: int
    offered_amount: decimal.Decimal = Field(gt=0)


class JobTransitionRequest(BaseModel):
    target_status: JobStatus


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
    password: str
    # Vestigial: no longer used for authorization (see main.py) — kept so the
    # `role` column/JWT claim don't need a migration. New callers can omit it.
    role: UserRole = UserRole.CLIENT


class LoginRequest(BaseModel):
    email: str
    password: str


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
