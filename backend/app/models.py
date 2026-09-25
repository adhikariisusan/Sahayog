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
    # The work itself is finished, but the job is NOT over: the client and
    # provider each still have to confirm their own side of the settlement
    # (see JobPayment) before the job is truly closed. COMPLETED is
    # therefore "work done, awaiting both confirmations", never a final
    # state.
    COMPLETED = "COMPLETED"
    # One party said their side didn't happen the way the other claims.
    # Reachable only from COMPLETED. Dead end for now — nothing resolves a
    # dispute yet (no admin role/tooling exists); that is deliberately a
    # separate, later initiative. See app.services.payment_service.raise_dispute.
    DISPUTED = "DISPUTED"
    # The client backing out — reachable from every pre-COMPLETED state
    # (DRAFT through IN_PROGRESS), never after: once work is actually done,
    # backing out is a dispute's territory, not a cancel's. Free and
    # reason-less before a bid is accepted; requires a reason once a
    # provider has actually been hired (see app.services.job_service.cancel_job).
    # Terminal — see TERMINAL_STATUSES in job_service.py.
    CANCELLED = "CANCELLED"
    # Reached exclusively once BOTH sides of JobPayment are confirmed — see
    # app.services.payment_service.confirm_job_done / confirm_payment.
    # Terminal, like DISPUTED and CANCELLED — see TERMINAL_STATUSES.
    CLOSED = "CLOSED"


class UserRole(str, enum.Enum):
    CLIENT = "CLIENT"
    PROVIDER = "PROVIDER"


class BidStatus(str, enum.Enum):
    PENDING = "PENDING"
    ACCEPTED = "ACCEPTED"
    REJECTED = "REJECTED"
    WITHDRAWN = "WITHDRAWN"
    # A provider revised their own offer: the previous one is retired in the
    # same transaction that inserts the replacement, so a provider never has
    # more than one live offer on a job (enforced by
    # uq_bids_one_pending_per_provider_job below).
    SUPERSEDED = "SUPERSEDED"


class CoinTransactionType(str, enum.Enum):
    JOB_COMPLETED = "JOB_COMPLETED"
    REWARD_REDEMPTION = "REWARD_REDEMPTION"


class NotificationType(str, enum.Enum):
    OFFER_RECEIVED = "OFFER_RECEIVED"
    # A provider proposing a *different* price than the client asked for.
    # Distinct from OFFER_RECEIVED so the client's feed can say what actually
    # happened, and so the red dot can distinguish "someone wants the job at
    # my price" from "someone wants to renegotiate".
    COUNTER_OFFER_RECEIVED = "COUNTER_OFFER_RECEIVED"
    OFFER_ACCEPTED = "OFFER_ACCEPTED"
    OFFER_REJECTED = "OFFER_REJECTED"
    # Sent to the CLIENT when a provider retracts their own pending offer —
    # without this, an offer just silently disappearing from the client's
    # list would be indistinguishable from a bug.
    OFFER_WITHDRAWN = "OFFER_WITHDRAWN"
    # Sent to the CLIENT when a provider takes the job at the client's own
    # asking price. Previously nothing at all reached the client here, which
    # is why a job could appear to "just become accepted" on its own.
    JOB_ACCEPTED = "JOB_ACCEPTED"
    JOB_STARTED = "JOB_STARTED"
    JOB_COMPLETED = "JOB_COMPLETED"
    # Sent to whichever party hasn't confirmed their half of the
    # Dual-Handshake settlement yet, once the other one does — the only
    # signal that side has to act, since the job doesn't close until both
    # are in.
    AWAITING_YOUR_CONFIRMATION = "AWAITING_YOUR_CONFIRMATION"
    PAYMENT_CONFIRMED = "PAYMENT_CONFIRMED"
    # Sent to the other party when either side raises a dispute on a
    # COMPLETED job's settlement.
    DISPUTE_RAISED = "DISPUTE_RAISED"
    # Sent to BOTH client and provider when an admin resolves a DISPUTED
    # job, with the outcome and the admin's note.
    DISPUTE_RESOLVED = "DISPUTE_RESOLVED"
    # Sent to every provider whose bid was live on a job the client
    # cancelled (pre-accept), or to the accepted provider specifically,
    # with the client's reason (post-accept). One type, two contexts — see
    # app.services.job_service.cancel_job.
    JOB_CANCELLED = "JOB_CANCELLED"
    # Sent to every provider with a live bid when the client edits a job's
    # details out from under them — so they can decide whether their offer
    # still stands or ought to be withdrawn.
    JOB_EDITED = "JOB_EDITED"
    COINS_EARNED = "COINS_EARNED"
    MESSAGE_RECEIVED = "MESSAGE_RECEIVED"


class PaymentMethod(str, enum.Enum):
    """How a job was paid for.

    Only CASH_ON_COMPLETION exists today — payment happens outside the app
    and the provider confirms receipt. GATEWAY is declared now so wiring a
    real payment provider later is a new value plus a new confirmation
    source, not a redesign of the job lifecycle: the state transition
    (COMPLETED -> CLOSED) and the JobPayment row stay exactly as they are.
    """

    CASH_ON_COMPLETION = "CASH_ON_COMPLETION"
    GATEWAY = "GATEWAY"


class DisputeResolution(str, enum.Enum):
    """How an admin settled a DISPUTED job — see
    app.services.payment_service.resolve_dispute."""

    # The admin sided with "this is legitimately done" — forces CLOSED
    # directly, bypassing the normal both-sides-confirm gate (that gate is
    # exactly the mechanism that broke down and led here).
    CLOSE = "CLOSE"
    # The admin sided with "this isn't resolved yet" — sends the job back
    # to IN_PROGRESS so the two parties can work it out and go through
    # settlement again from a clean slate.
    REOPEN = "REOPEN"


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(primary_key=True)
    email: Mapped[str] = mapped_column(unique=True, index=True)
    full_name: Mapped[str]
    # Private to everyone except the account's own owner (returned by
    # GET /users/me) and, once a job is COMPLETED, its accepted provider
    # (see app/services/contact_service.py). Never in ParticipantRead,
    # /jobs, or /jobs/{id}/bids.
    phone_number: Mapped[str]
    # Nullable: a Google sign-in-only account has no password at all —
    # represented honestly here rather than filling this with an unusable
    # placeholder hash. login() rejects password auth when this is None.
    hashed_password: Mapped[str | None] = mapped_column(default=None)
    role: Mapped[UserRole]
    # Public-facing profile image. Nullable, and deliberately so: the chat
    # header renders initials when it is null rather than inventing a
    # placeholder person. Unlike phone_number this IS safe to show to the
    # other party in an accepted job (see schemas.ParticipantRead).
    avatar_url: Mapped[str | None] = mapped_column(default=None)
    # A PROVIDER's current/selected location, used to compute distance to
    # jobs (see app/services/location_service.py). Nullable — set via
    # PUT /users/me/location; falls back to device GPS when available, a
    # manually chosen point otherwise (e.g. during development).
    latitude: Mapped[float | None] = mapped_column(default=None)
    longitude: Mapped[float | None] = mapped_column(default=None)
    # Orthogonal to `role` — a real person can plausibly still have their
    # own client/provider account too. No signup path sets this; it's
    # flipped directly in the database by whoever operates this deployment.
    # Deliberately a single flag, not a role or a separate admin table:
    # nothing in the system yet needs a second privilege tier.
    #
    # Unlike most other server_default columns in this file, the DB-level
    # default is kept permanently rather than dropped after backfilling —
    # for a privilege flag, any insert path (a raw script, a future
    # migration, a bug) that forgets to set this explicitly should fail
    # closed to "not admin", not fail open.
    is_admin: Mapped[bool] = mapped_column(default=False, server_default=text("false"))
    # A provider's cached rating total — the running-sum-and-count companion
    # to the Rating ledger (one row per rated job), exactly the relationship
    # CoinWallet.balance has to CoinTransaction: reading a rating doesn't
    # require summing every Rating row every time a provider is shown on a
    # bid card. Only ever written in the same transaction as the Rating row
    # that justifies the change (see app/services/rating_service.py). Always
    # 0 for a CLIENT — nothing ever rates a client today.
    rating_sum: Mapped[int] = mapped_column(default=0, server_default=text("0"))
    rating_count: Mapped[int] = mapped_column(default=0, server_default=text("0"))
    # How many jobs this user has done as the accepted PROVIDER — always 0
    # for a CLIENT. Incremented exactly once per job, in
    # job_service.transition_job_status the moment a job reaches CLOSED
    # (the one choke point every CLOSED transition passes through, whether
    # via normal dual-handshake settlement or an admin's dispute
    # resolution) — never recomputed by counting jobs, for the same
    # read-cost reason as rating_sum/rating_count above.
    jobs_completed_count: Mapped[int] = mapped_column(default=0, server_default=text("0"))
    # Failed-attempt cooldown for the security-question password-reset path
    # (see app/services/security_question_service.py). Deliberately a
    # time-windowed lockout, not a hard permanent cap like
    # PasswordResetCode's — a wrong answer here (a capitalization slip, a
    # half-remembered childhood nickname) doesn't come with a fresh code to
    # retry the way an emailed one does, so a permanent lock would brick a
    # legitimate account with no way back in.
    security_reset_failed_attempts: Mapped[int] = mapped_column(default=0, server_default=text("0"))
    security_reset_locked_until: Mapped[datetime.datetime | None] = mapped_column(default=None)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())
    # Account deletion is a soft delete, never a hard row delete — a client's
    # posted jobs and a provider's completed-work history are the OTHER
    # party's record too (payment/dispute evidence, chat history), so the
    # row has to survive. Deleting instead anonymizes it (see
    # app/services/account_deletion_service.py) and changes `email` to a
    # value nothing can log in as — decode_access_token looks users up by
    # email, so the rename alone invalidates every outstanding token for
    # this account, before this flag is ever consulted.
    is_deleted: Mapped[bool] = mapped_column(default=False, server_default=text("false"))
    deleted_at: Mapped[datetime.datetime | None] = mapped_column(default=None)

    @property
    def rating_avg(self) -> float | None:
        return round(self.rating_sum / self.rating_count, 1) if self.rating_count else None

    jobs: Mapped[list[Job]] = relationship(
        back_populates="client", foreign_keys="Job.client_id"
    )
    bids: Mapped[list[Bid]] = relationship(back_populates="provider")
    provider_categories: Mapped[list[ProviderCategory]] = relationship(back_populates="provider")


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

    parent: Mapped[Category | None] = relationship(remote_side=[id], back_populates="children")
    children: Mapped[list[Category]] = relationship(back_populates="parent")
    provider_categories: Mapped[list[ProviderCategory]] = relationship(back_populates="category")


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

    provider: Mapped[User] = relationship(back_populates="provider_categories")
    category: Mapped[Category] = relationship(back_populates="provider_categories")


class SavedAddress(Base):
    """A client's own reusable address book entry — "Home", "Office" — so a
    request's location can be picked instead of re-searched every time.
    Deliberately its own table rather than fields on User: a person has any
    number of these, not one."""

    __tablename__ = "saved_addresses"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    label: Mapped[str]
    address: Mapped[str]
    latitude: Mapped[float]
    longitude: Mapped[float]
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())

    user: Mapped[User] = relationship()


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
    # Only ever set together, by job_service.cancel_job(). The reason is
    # required once a bid was already accepted (a hired provider is owed an
    # explanation) and optional before that — see cancel_job's docstring.
    cancelled_at: Mapped[datetime.datetime | None] = mapped_column(default=None)
    cancellation_reason: Mapped[str | None] = mapped_column(default=None)
    # Only ever set together, by an admin resolving a DISPUTED job — see
    # app.services.payment_service.resolve_dispute. Stays on the record
    # even after a REOPEN moves the job on to a fresh settlement, so a
    # job's full history (including a dispute that was later worked out)
    # is never lost.
    dispute_resolution: Mapped[DisputeResolution | None] = mapped_column(default=None)
    dispute_resolution_note: Mapped[str | None] = mapped_column(default=None)
    dispute_resolved_at: Mapped[datetime.datetime | None] = mapped_column(default=None)
    dispute_resolved_by_user_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id"), default=None
    )
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime.datetime] = mapped_column(
        server_default=func.now(), onupdate=func.now()
    )

    client: Mapped[User] = relationship(back_populates="jobs", foreign_keys=[client_id])
    category: Mapped[Category] = relationship()
    # Two FK paths now link Job and Bid (bids.job_id, jobs.accepted_bid_id),
    # so every relationship between them needs an explicit foreign_keys to
    # disambiguate which column it follows.
    bids: Mapped[list[Bid]] = relationship(back_populates="job", foreign_keys="Bid.job_id")
    accepted_bid: Mapped[Bid | None] = relationship(foreign_keys=[accepted_bid_id])
    attachments: Mapped[list[JobAttachment]] = relationship(
        back_populates="job", order_by="JobAttachment.sort_order"
    )
    conversation: Mapped[Conversation | None] = relationship(back_populates="job")
    payment: Mapped[JobPayment | None] = relationship(back_populates="job")
    rating: Mapped[Rating | None] = relationship(back_populates="job")


class Bid(Base):
    """One provider's offer on a job.

    The negotiation history is every Bid row for a job, but at most ONE of
    them per provider may be live at a time, and at most one across the
    whole job may be ACCEPTED. Both are enforced by partial unique indexes
    below rather than by application-level checks, so a double-tapped
    button, a retried request or two concurrent workers cannot open a
    second live offer or hand the same job to two providers. Superseding a
    previous offer happens in the same transaction as inserting its
    replacement (see app/services/bid_service.submit_offer).
    """

    __tablename__ = "bids"
    __table_args__ = (
        # One live offer per provider per job. Declared here (not only in
        # the migration) so `create_all` — what the test suite uses to build
        # its schema — creates it too.
        Index(
            "uq_bids_one_pending_per_provider_job",
            "job_id",
            "provider_id",
            unique=True,
            postgresql_where=text("status = 'PENDING'"),
        ),
        # One accepted offer per job, full stop. jobs.accepted_bid_id is the
        # pointer; this is the guarantee.
        Index(
            "uq_bids_one_accepted_per_job",
            "job_id",
            unique=True,
            postgresql_where=text("status = 'ACCEPTED'"),
        ),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    job_id: Mapped[int] = mapped_column(ForeignKey("jobs.id"), index=True)
    provider_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    amount: Mapped[decimal.Decimal] = mapped_column(Numeric(10, 2))
    # Why the provider is proposing this price ("Extra plumbing work is
    # required based on the description."). Persisted with the offer it
    # belongs to, so it survives refresh, re-login, and later review of the
    # negotiation — it is part of the offer, not UI state.
    note: Mapped[str | None] = mapped_column(default=None)
    status: Mapped[BidStatus] = mapped_column(default=BidStatus.PENDING, index=True)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime.datetime] = mapped_column(
        server_default=func.now(), onupdate=func.now()
    )

    job: Mapped[Job] = relationship(back_populates="bids", foreign_keys=[job_id])
    provider: Mapped[User] = relationship(back_populates="bids")


class JobAttachment(Base):
    """Metadata for one client-uploaded image on a job. Stores only a
    reference (`storage_key`) rather than binary bytes — the bytes live in
    object storage (Cloudflare R2 by default, any S3-compatible bucket
    otherwise; see app/services/storage_service.py), so swapping providers
    never requires a schema change."""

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

    job: Mapped[Job] = relationship(back_populates="attachments")
    uploaded_by: Mapped[User] = relationship()


class JobPayment(Base):
    """The Cash/QR Dual-Handshake settlement record — one row per job, at
    most, holding BOTH sides of the confirmation independently:

    * `client_confirmed_at` — the seeker tapping "Job Done": they received
      the work and paid for it.
    * `provider_confirmed_at` — the provider tapping "Payment Received":
      the money actually arrived.

    The row is created the moment EITHER side confirms first (whichever
    happens first leaves the other column null); the job only moves
    COMPLETED -> CLOSED once both are set — see
    app.services.payment_service. Each column is independently idempotent
    the same way the old single-sided confirm was: a double tap or a retry
    is a no-op, not a second confirmation.

    Deliberately its own table rather than flags on Job: a real payment
    gateway later needs an amount, a method and an external reference, and
    this already has all three, so integrating one means writing this row
    from a webhook instead of from a provider tap — the job lifecycle
    itself does not change.
    """

    __tablename__ = "job_payments"

    id: Mapped[int] = mapped_column(primary_key=True)
    job_id: Mapped[int] = mapped_column(ForeignKey("jobs.id"), unique=True, index=True)
    # What was actually agreed (the accepted bid's amount), captured at
    # first-confirmation time so the record stands on its own.
    amount: Mapped[decimal.Decimal] = mapped_column(Numeric(10, 2))
    # Only ever set by the provider's confirmation — the client doesn't
    # report a payment method, only that they paid.
    method: Mapped[PaymentMethod | None] = mapped_column(default=None)
    client_confirmed_at: Mapped[datetime.datetime | None] = mapped_column(default=None)
    provider_confirmed_at: Mapped[datetime.datetime | None] = mapped_column(default=None)
    # A gateway transaction id once there is a gateway. Always None today.
    external_reference: Mapped[str | None] = mapped_column(default=None)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())

    job: Mapped[Job] = relationship(back_populates="payment")


class Rating(Base):
    """The client's one-time 1-5 star rating of the provider on a job they
    settled — one row per job, at most (job_id is unique). The read path
    everywhere a provider's rating is shown is User.rating_avg/rating_count
    (see User's docstring); this table is the ledger those are derived
    from, same relationship CoinTransaction has to CoinWallet.balance.

    `provider_id` is denormalized from job.accepted_bid.provider_id at
    creation time so this row stands on its own rather than needing a join
    through Bid to know who was rated.
    """

    __tablename__ = "ratings"

    id: Mapped[int] = mapped_column(primary_key=True)
    job_id: Mapped[int] = mapped_column(ForeignKey("jobs.id"), unique=True, index=True)
    client_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    provider_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    stars: Mapped[int]
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())

    job: Mapped[Job] = relationship(back_populates="rating")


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

    job: Mapped[Job] = relationship(back_populates="conversation")
    messages: Mapped[list[Message]] = relationship(
        back_populates="conversation", order_by="Message.created_at"
    )


class Message(Base):
    __tablename__ = "messages"

    id: Mapped[int] = mapped_column(primary_key=True)
    conversation_id: Mapped[int] = mapped_column(ForeignKey("conversations.id"), index=True)
    sender_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    body: Mapped[str]
    # Written by the system, not typed by `sender`, e.g. the opening line
    # recording the agreed price. Rendered as a centred notice rather than a
    # chat bubble, and never attributed to a person in the UI.
    is_system: Mapped[bool] = mapped_column(default=False)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now(), index=True)
    read_at: Mapped[datetime.datetime | None] = mapped_column(default=None)

    conversation: Mapped[Conversation] = relationship(back_populates="messages")
    sender: Mapped[User] = relationship()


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

    user: Mapped[User] = relationship()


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

    user: Mapped[User] = relationship()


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

    user: Mapped[User] = relationship()


class DevicePlatform(str, enum.Enum):
    ANDROID = "ANDROID"
    IOS = "IOS"


class DeviceToken(Base):
    """A Firebase Cloud Messaging registration token for one installed app
    — what app/services/push_service.py sends real OS pushes to for
    notify()'s events. A user can have several (multiple devices); the
    same physical install can belong to different users over its lifetime
    (logout, a different account logs in), which is exactly why `token`
    itself is the unique key, not (user_id, token) — registering a token
    already assigned to somebody else reassigns it rather than duplicating
    it, so a shared/handed-down phone only ever pushes to whoever is
    currently signed in on it.
    """

    __tablename__ = "device_tokens"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    token: Mapped[str] = mapped_column(unique=True, index=True)
    platform: Mapped[DevicePlatform]
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())

    user: Mapped[User] = relationship()


class PasswordResetCode(Base):
    """A short-lived, single-use code emailed to reset a password —
    deliberately its own small table rather than a JWT (contrast
    security.create_google_signup_token, which IS a JWT): confirming a
    reset means the server has to look up "is this code, typed back by a
    person, still valid," with no token for the client to present — a
    stateless JWT can't answer that on its own.

    Requesting a new code invalidates every prior unconsumed one for that
    account (see app/services/password_reset_service.py) — at most one
    code is ever live per account, so there's no ambiguity about which one
    is current.
    """

    __tablename__ = "password_reset_codes"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    code_hash: Mapped[str]
    expires_at: Mapped[datetime.datetime]
    consumed_at: Mapped[datetime.datetime | None] = mapped_column(default=None)
    # Failed confirm attempts against this code — capped in
    # password_reset_service so a leaked or guessed-at code can't be
    # brute forced (six digits is only 1,000,000 possibilities).
    attempts: Mapped[int] = mapped_column(default=0)
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now(), index=True)

    user: Mapped[User] = relationship()


class SecurityQuestion(Base):
    """A catalog entry a user can choose to answer for account recovery —
    see UserSecurityAnswer. Flat and seeded once (mirrors Category), not
    user-authored: a fixed, vetted list avoids someone inventing an easily
    guessable question of their own."""

    __tablename__ = "security_questions"

    id: Mapped[int] = mapped_column(primary_key=True)
    text: Mapped[str]
    is_active: Mapped[bool] = mapped_column(default=True)
    sort_order: Mapped[int] = mapped_column(default=0)


class UserSecurityAnswer(Base):
    """One of a user's two chosen security-question answers, for
    password reset without email (see
    app/services/security_question_service.py). Entirely optional — a
    user who never sets these up simply has no self-serve recovery path
    via this route; the emailed-code path (PasswordResetCode) is the
    alternative once SMTP is configured.

    `answer_hash` reuses security.hash_password/verify_password — the
    same PBKDF2 utility real passwords use — never stored in plain text.
    The answer is lowercased and trimmed before hashing (see
    security_question_service.normalize_answer) so "Kathmandu" and
    "kathmandu " both match: capitalization/whitespace drift is the most
    common real-world failure of security-question systems, not a
    meaningful security signal worth being strict about.
    """

    __tablename__ = "user_security_answers"
    __table_args__ = (
        # A user answers a given question once — setting up new answers
        # replaces the whole pair (see set_answers) rather than
        # accumulating rows.
        UniqueConstraint("user_id", "question_id"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    question_id: Mapped[int] = mapped_column(ForeignKey("security_questions.id"))
    answer_hash: Mapped[str]
    created_at: Mapped[datetime.datetime] = mapped_column(server_default=func.now())

    user: Mapped[User] = relationship()
    question: Mapped[SecurityQuestion] = relationship()
