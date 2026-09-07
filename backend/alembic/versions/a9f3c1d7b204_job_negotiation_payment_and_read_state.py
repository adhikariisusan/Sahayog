"""counter-offer notes, one-live-offer constraints, payment closure, read state

Everything in one revision because the pieces are one change: an offer now
carries a note, only one of a provider's offers can be live at a time, only
one offer per job can be accepted, a job is not over until payment is
confirmed, and unread state lives in the database instead of in the app.

Revision ID: a9f3c1d7b204
Revises: f7a8b9c0d1e2
Create Date: 2026-09-07 00:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "a9f3c1d7b204"
down_revision: Union[str, Sequence[str], None] = "f7a8b9c0d1e2"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


payment_method_enum = sa.Enum("CASH_ON_COMPLETION", "GATEWAY", name="paymentmethod")


def upgrade() -> None:
    # --- new enum values -------------------------------------------------
    # ALTER TYPE ... ADD VALUE cannot run inside a transaction block on older
    # Postgres, and alembic wraps migrations in one — IF NOT EXISTS plus
    # COMMIT-free autocommit isolation is the portable way round it.
    with op.get_context().autocommit_block():
        op.execute("ALTER TYPE jobstatus ADD VALUE IF NOT EXISTS 'CLOSED'")
        op.execute("ALTER TYPE bidstatus ADD VALUE IF NOT EXISTS 'SUPERSEDED'")
        for value in (
            "COUNTER_OFFER_RECEIVED",
            "OFFER_REJECTED",
            "JOB_ACCEPTED",
            "PAYMENT_CONFIRMED",
        ):
            op.execute(f"ALTER TYPE notificationtype ADD VALUE IF NOT EXISTS '{value}'")

    # --- profile picture -------------------------------------------------
    op.add_column("users", sa.Column("avatar_url", sa.String(), nullable=True))

    # --- counter-offer note ----------------------------------------------
    op.add_column("bids", sa.Column("note", sa.String(), nullable=True))

    # --- system chat messages --------------------------------------------
    op.add_column(
        "messages",
        sa.Column("is_system", sa.Boolean(), nullable=False, server_default=sa.false()),
    )
    op.alter_column("messages", "is_system", server_default=None)

    # --- one live offer per provider per job, one acceptance per job ------
    # Existing data may already violate these (the old code allowed unlimited
    # duplicate pending bids), so retire the extras first, keeping the most
    # recent of each provider's pending offers.
    op.execute(
        """
        UPDATE bids SET status = 'SUPERSEDED'
        WHERE status = 'PENDING'
          AND id NOT IN (
            SELECT DISTINCT ON (job_id, provider_id) id
            FROM bids WHERE status = 'PENDING'
            ORDER BY job_id, provider_id, created_at DESC, id DESC
          )
        """
    )
    op.create_index(
        "uq_bids_one_pending_per_provider_job",
        "bids",
        ["job_id", "provider_id"],
        unique=True,
        postgresql_where=sa.text("status = 'PENDING'"),
    )
    op.create_index(
        "uq_bids_one_accepted_per_job",
        "bids",
        ["job_id"],
        unique=True,
        postgresql_where=sa.text("status = 'ACCEPTED'"),
    )

    # --- payment confirmation --------------------------------------------
    # The enum type is created by create_table below (it owns the column), so
    # creating it here as well would fail with "type already exists".
    op.create_table(
        "job_payments",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("job_id", sa.Integer(), nullable=False),
        sa.Column("amount", sa.Numeric(10, 2), nullable=False),
        sa.Column("method", payment_method_enum, nullable=False),
        sa.Column("confirmed_by_user_id", sa.Integer(), nullable=False),
        sa.Column(
            "confirmed_at", sa.DateTime(), server_default=sa.func.now(), nullable=False
        ),
        sa.Column("external_reference", sa.String(), nullable=True),
        sa.ForeignKeyConstraint(["job_id"], ["jobs.id"]),
        sa.ForeignKeyConstraint(["confirmed_by_user_id"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
        # The reason this is a table and not a boolean: one row per job means
        # a repeated confirmation is a no-op at the database level, not a
        # second payment that the UI happens to hide.
        sa.UniqueConstraint("job_id", name="uq_job_payments_job_id"),
    )
    op.create_index("ix_job_payments_job_id", "job_payments", ["job_id"])


def downgrade() -> None:
    op.drop_index("ix_job_payments_job_id", table_name="job_payments")
    op.drop_table("job_payments")
    payment_method_enum.drop(op.get_bind(), checkfirst=True)

    op.drop_index("uq_bids_one_accepted_per_job", table_name="bids")
    op.drop_index("uq_bids_one_pending_per_provider_job", table_name="bids")

    op.drop_column("messages", "is_system")
    op.drop_column("bids", "note")
    op.drop_column("users", "avatar_url")
    # Enum values are deliberately left in place: Postgres cannot remove a
    # value from an enum type, and recreating the type would require
    # rewriting every column that uses it.
