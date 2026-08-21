from __future__ import annotations

import datetime
import decimal
import enum

from sqlalchemy import ForeignKey, Numeric
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.sql import func

from app.database import Base


class JobStatus(str, enum.Enum):
    DRAFT = "DRAFT"
    PUBLISHED = "PUBLISHED"
    BIDS_RECEIVED = "BIDS_RECEIVED"
    ACCEPTED = "ACCEPTED"
    IN_PROGRESS = "IN_PROGRESS"
    COMPLETED = "COMPLETED"


class UserRole(str, enum.Enum):
    CLIENT = "CLIENT"
    PROVIDER = "PROVIDER"


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(primary_key=True)
    email: Mapped[str] = mapped_column(unique=True, index=True)
    full_name: Mapped[str]
    hashed_password: Mapped[str]
    role: Mapped[UserRole]
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())

    jobs: Mapped[list["Job"]] = relationship(
        back_populates="client", foreign_keys="Job.client_id"
    )
    bids: Mapped[list["Bid"]] = relationship(back_populates="provider")


class Job(Base):
    __tablename__ = "jobs"

    id: Mapped[int] = mapped_column(primary_key=True)
    title: Mapped[str]
    description: Mapped[str]
    status: Mapped[JobStatus] = mapped_column(default=JobStatus.DRAFT)
    client_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime.datetime] = mapped_column(
        server_default=func.now(), onupdate=func.now()
    )

    client: Mapped["User"] = relationship(back_populates="jobs", foreign_keys=[client_id])
    bids: Mapped[list["Bid"]] = relationship(back_populates="job")


class Bid(Base):
    __tablename__ = "bids"

    id: Mapped[int] = mapped_column(primary_key=True)
    job_id: Mapped[int] = mapped_column(ForeignKey("jobs.id"))
    provider_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    amount: Mapped[decimal.Decimal] = mapped_column(Numeric(10, 2))
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())

    job: Mapped["Job"] = relationship(back_populates="bids")
    provider: Mapped["User"] = relationship(back_populates="bids")
