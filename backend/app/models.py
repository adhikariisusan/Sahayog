from __future__ import annotations

import datetime
import decimal
import enum

from sqlalchemy import ForeignKey, Index, Numeric, UniqueConstraint, text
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


class BidStatus(str, enum.Enum):
    PENDING = "PENDING"
    ACCEPTED = "ACCEPTED"
    REJECTED = "REJECTED"
    WITHDRAWN = "WITHDRAWN"


class CoinTransactionType(str, enum.Enum):
    JOB_COMPLETED = "JOB_COMPLETED"
    REWARD_REDEMPTION = "REWARD_REDEMPTION"


class NotificationType(str, enum.Enum):
    OFFER_RECEIVED = "OFFER_RECEIVED"
    OFFER_ACCEPTED = "OFFER_ACCEPTED"
    JOB_STARTED = "JOB_STARTED"
    JOB_COMPLETED = "JOB_COMPLETED"
    COINS_EARNED = "COINS_EARNED"
    MESSAGE_RECEIVED = "MESSAGE_RECEIVED"


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(primary_key=True)
    email: Mapped[str] = mapped_column(unique=True, index=True)
    full_name: Mapped[str]
    # Private by default — never returned by /users/me or any job/bid
    # payload. Only GET /jobs/{id}/contact exposes it, and only once that
    # job is COMPLETED (see app/services/contact_service.py).
    phone_number: Mapped[str]
    hashed_password: Mapped[str]
    role: Mapped[UserRole]
    # A PROVIDER's current/selected location, used to compute distance to
    # jobs (see app/services/location_service.py). Nullable — set via
    # PUT /users/me/location; falls back to device GPS when available, a
    # manually chosen point otherwise (e.g. during development).
    latitude: Mapped[float | None] = mapped_column(default=None)
    longitude: Mapped[float | None] = mapped_column(default=None)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())

    jobs: Mapped[list["Job"]] = relationship(
        back_populates="client", foreign_keys="Job.client_id"
    )
    bids: Mapped[list["Bid"]] = relationship(back_populates="provider")
    provider_categories: Mapped[list["ProviderCategory"]] = relationship(back_populates="provider")


class Category(Base):
    """A node in the category tree (e.g. House Help -> Cooking). One generic
    table with a self-referencing `parent_category_id` rather than a
    dedicated table per category, so new categories/subcategories are pure
    data — no schema change or backend deploy needed to add one."""

    __tablename__ = "categories"

    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str]
    # Stable, machine-readable identifier — what code and API clients should
    # match on, never `name` (which is just display text and can be reworded
    # freely without breaking anything referencing the category).
    slug: Mapped[str] = mapped_column(unique=True, index=True)
    description: Mapped[str | None] = mapped_column(default=None)
    parent_category_id: Mapped[int | None] = mapped_column(ForeignKey("categories.id"), default=None)
    is_active: Mapped[bool] = mapped_column(default=True)
    sort_order: Mapped[int] = mapped_column(default=0)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime.datetime] = mapped_column(
        server_default=func.now(), onupdate=func.now()
    )

    parent: Mapped["Category | None"] = relationship(remote_side=[id], back_populates="children")
    children: Mapped[list["Category"]] = relationship(back_populates="parent")
    provider_categories: Mapped[list["ProviderCategory"]] = relationship(back_populates="category")


class ProviderCategory(Base):
    """Which categories a PROVIDER offers work in — a many-to-many join
    table (provider <-> category), not a delimited string column, so a
    provider can be matched against jobs with an ordinary indexed query."""

    __tablename__ = "provider_categories"
    __table_args__ = (
        UniqueConstraint("provider_id", "category_id", name="uq_provider_categories_provider_id_category_id"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    provider_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    category_id: Mapped[int] = mapped_column(ForeignKey("categories.id"), index=True)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())

    provider: Mapped["User"] = relationship(back_populates="provider_categories")
    category: Mapped["Category"] = relationship(back_populates="provider_categories")


class Job(Base):
    __tablename__ = "jobs"

    id: Mapped[int] = mapped_column(primary_key=True)
    title: Mapped[str]
    description: Mapped[str]
    category_id: Mapped[int] = mapped_column(ForeignKey("categories.id"), index=True)
    # What the client is offering to pay, set at creation. Distinct from
    # Bid.amount, which is what a provider is willing to accept — the two
    # only converge once a bid is accepted (see accepted_bid_id below).
    offered_amount: Mapped[decimal.Decimal] = mapped_column(Numeric(10, 2))
    # Plain lat/lng rather than a PostGIS geography column: this dev
    # machine's Postgres doesn't have the PostGIS extension installed (only
    # the unused Docker image does), so distance uses the Haversine formula
    # in app/services/location_service.py — a real calculation from real
    # coordinates, not a fake value, just not spatially indexed. Swapping to
    # a geography column + GiST index later is additive, not a rewrite.
    latitude: Mapped[float | None] = mapped_column(default=None)
    longitude: Mapped[float | None] = mapped_column(default=None)
    address: Mapped[str | None] = mapped_column(default=None)
    status: Mapped[JobStatus] = mapped_column(default=JobStatus.DRAFT, index=True)
    client_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    # Which bid was accepted, if any — the single source of truth for both
    # "who is doing this job" (accepted_bid.provider) and "at what price"
    # (accepted_bid.amount). Set atomically by app.services.bid_service so
    # at most one bid per job is ever accepted.
    accepted_bid_id: Mapped[int | None] = mapped_column(ForeignKey("bids.id"), default=None)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime.datetime] = mapped_column(
        server_default=func.now(), onupdate=func.now()
    )

    client: Mapped["User"] = relationship(back_populates="jobs", foreign_keys=[client_id])
    category: Mapped["Category"] = relationship()
    # Two FK paths now link Job and Bid (bids.job_id, jobs.accepted_bid_id),
    # so every relationship between them needs an explicit foreign_keys to
    # disambiguate which column it follows.
    bids: Mapped[list["Bid"]] = relationship(back_populates="job", foreign_keys="Bid.job_id")
    accepted_bid: Mapped["Bid | None"] = relationship(foreign_keys=[accepted_bid_id])
    attachments: Mapped[list["JobAttachment"]] = relationship(
        back_populates="job", order_by="JobAttachment.sort_order"
    )
    conversation: Mapped["Conversation | None"] = relationship(back_populates="job")


class Bid(Base):
    """One provider's offer on a job. A counter-offer is simply another Bid
    row from the same provider on the same job — the existing create-bid
    endpoint already allows multiple bids per provider per job, so no
    separate "counter" concept or amount-history field is needed; the full
    negotiation history is just every Bid row for that job."""

    __tablename__ = "bids"

    id: Mapped[int] = mapped_column(primary_key=True)
    job_id: Mapped[int] = mapped_column(ForeignKey("jobs.id"), index=True)
    provider_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    amount: Mapped[decimal.Decimal] = mapped_column(Numeric(10, 2))
    status: Mapped[BidStatus] = mapped_column(default=BidStatus.PENDING, index=True)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime.datetime] = mapped_column(
        server_default=func.now(), onupdate=func.now()
    )

    job: Mapped["Job"] = relationship(back_populates="bids", foreign_keys=[job_id])
    provider: Mapped["User"] = relationship(back_populates="bids")


class JobAttachment(Base):
    """Metadata for one client-uploaded image on a job. Deliberately stores
    only a reference (`storage_key`) rather than binary bytes, so the actual
    object store (S3, R2, Azure Blob, ...) can be swapped in later without a
    schema change — no such store is wired up yet, see app/services/
    job_attachment_service.py for what's stubbed vs. real."""

    __tablename__ = "job_attachments"

    id: Mapped[int] = mapped_column(primary_key=True)
    job_id: Mapped[int] = mapped_column(ForeignKey("jobs.id"), index=True)
    uploaded_by_user_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    # Opaque, server-generated path (e.g. "job_attachments/<uuid>/<uuid>.webp")
    # — never derived from the client-supplied file name, which is untrusted.
    storage_key: Mapped[str] = mapped_column(unique=True)
    original_file_name: Mapped[str]
    mime_type: Mapped[str]
    file_size_bytes: Mapped[int]
    sort_order: Mapped[int] = mapped_column(default=0)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())

    job: Mapped["Job"] = relationship(back_populates="attachments")
    uploaded_by: Mapped["User"] = relationship()


class Conversation(Base):
    """A chat thread tied to exactly one job. Created automatically the
    moment a bid is accepted (see app/services/bid_service.accept_bid) —
    there is no way to open a conversation without a legitimate accepted
    job relationship between the two participants."""

    __tablename__ = "conversations"

    id: Mapped[int] = mapped_column(primary_key=True)
    job_id: Mapped[int] = mapped_column(ForeignKey("jobs.id"), unique=True, index=True)
    client_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    provider_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())

    job: Mapped["Job"] = relationship(back_populates="conversation")
    messages: Mapped[list["Message"]] = relationship(
        back_populates="conversation", order_by="Message.created_at"
    )


class Message(Base):
    __tablename__ = "messages"

    id: Mapped[int] = mapped_column(primary_key=True)
    conversation_id: Mapped[int] = mapped_column(ForeignKey("conversations.id"), index=True)
    sender_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    body: Mapped[str]
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now(), index=True)
    read_at: Mapped[datetime.datetime | None] = mapped_column(default=None)

    conversation: Mapped["Conversation"] = relationship(back_populates="messages")
    sender: Mapped["User"] = relationship()


class CoinWallet(Base):
    """One row per user. `balance` is a cached, denormalized total — the
    real ledger is CoinTransaction; this column exists purely so reading a
    balance doesn't require summing the whole transaction history every
    time, and is only ever updated in the same transaction as the
    CoinTransaction row that justifies the change (see reward_service.py)."""

    __tablename__ = "coin_wallets"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), unique=True)
    balance: Mapped[int] = mapped_column(default=0)
    updated_at: Mapped[datetime.datetime] = mapped_column(
        server_default=func.now(), onupdate=func.now()
    )

    user: Mapped["User"] = relationship()


class CoinTransaction(Base):
    """The auditable coin ledger. `amount` is signed (+10 credit, -50
    debit). A partial unique index (see migration) on
    (reference_type='job', reference_id, type='JOB_COMPLETED') guarantees a
    given job can only ever award coins once, even if the completion
    endpoint is called twice concurrently."""

    __tablename__ = "coin_transactions"
    __table_args__ = (
        # Guarantees a given job can only ever produce one JOB_COMPLETED
        # transaction, even under concurrent completion requests. Declared
        # here (not just in the migration's raw SQL) so `create_all` — what
        # the test suite uses to build its schema — creates it too.
        Index(
            "uq_coin_transactions_job_completed",
            "reference_id",
            unique=True,
            postgresql_where=text("type = 'JOB_COMPLETED' AND reference_type = 'job'"),
        ),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    amount: Mapped[int]
    type: Mapped[CoinTransactionType]
    reference_type: Mapped[str | None] = mapped_column(default=None)
    reference_id: Mapped[int | None] = mapped_column(default=None)
    description: Mapped[str]
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now(), index=True)

    user: Mapped["User"] = relationship()


class Reward(Base):
    """The redeemable reward catalog — configurable data, not hardcoded
    economics. Seeded via migration, editable without a deploy."""

    __tablename__ = "rewards"

    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str]
    description: Mapped[str | None] = mapped_column(default=None)
    cost: Mapped[int]
    is_active: Mapped[bool] = mapped_column(default=True)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())


class Notification(Base):
    __tablename__ = "notifications"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    type: Mapped[NotificationType]
    title: Mapped[str]
    body: Mapped[str]
    reference_id: Mapped[int | None] = mapped_column(default=None)
    is_read: Mapped[bool] = mapped_column(default=False)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now(), index=True)

    user: Mapped["User"] = relationship()
