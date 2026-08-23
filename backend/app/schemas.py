import decimal

from pydantic import BaseModel, ConfigDict, Field

from app.models import BidStatus, JobCategory, JobStatus, UserRole


class JobRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    description: str
    category: JobCategory
    asking_price: decimal.Decimal
    status: JobStatus
    accepted_bid_id: int | None = None


class JobCreate(BaseModel):
    title: str
    description: str
    category: JobCategory
    asking_price: decimal.Decimal = Field(gt=0)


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
