"""dual handshake settlement: disputed status, split payment confirmation

job_payments previously recorded one confirmation (the provider's) at the
moment the row was created, which was also the moment the job closed. The
Cash/QR Dual-Handshake needs two independent, order-independent
confirmations — the client's "Job Done" and the provider's "Payment
Received" — so the single confirmed_at/confirmed_by_user_id pair becomes
two nullable confirmation timestamps, and the row can now exist with only
one side set while the job waits in COMPLETED.

confirmed_by_user_id is dropped rather than kept: the confirmer's identity
is now always derivable (client_confirmed_at means job.client_id,
provider_confirmed_at means job.accepted_bid.provider_id), so an explicit
column would just be a second, driftable source of the same fact.

Revision ID: 541cd57da822
Revises: e7db12d70e26
Create Date: 2026-09-14 08:56:39.451447

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = '541cd57da822'
down_revision: Union[str, Sequence[str], None] = 'e7db12d70e26'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # --- new enum values ---------------------------------------------------
    with op.get_context().autocommit_block():
        op.execute("ALTER TYPE jobstatus ADD VALUE IF NOT EXISTS 'DISPUTED'")
        for value in ("AWAITING_YOUR_CONFIRMATION", "DISPUTE_RAISED"):
            op.execute(f"ALTER TYPE notificationtype ADD VALUE IF NOT EXISTS '{value}'")

    # --- job_payments: split one confirmation into two ----------------------
    op.add_column("job_payments", sa.Column("client_confirmed_at", sa.DateTime(), nullable=True))
    op.add_column(
        "job_payments",
        sa.Column("created_at", sa.DateTime(), server_default=sa.func.now(), nullable=False),
    )

    op.drop_constraint(
        "job_payments_confirmed_by_user_id_fkey", "job_payments", type_="foreignkey"
    )
    op.drop_column("job_payments", "confirmed_by_user_id")

    op.alter_column("job_payments", "confirmed_at", new_column_name="provider_confirmed_at")
    op.alter_column("job_payments", "provider_confirmed_at", nullable=True, server_default=None)
    op.alter_column("job_payments", "method", nullable=True, server_default=None)

    # Every row that already exists was created under the old single-sided
    # model, where a row existing at all meant the job was already fully
    # closed. Backfill client_confirmed_at to match, so job_done_confirmed
    # stays true for every already-CLOSED job rather than silently
    # regressing to "waiting on the client" for jobs that were, in fact,
    # already settled.
    op.execute("UPDATE job_payments SET client_confirmed_at = provider_confirmed_at")


def downgrade() -> None:
    # method never had a database-level default — only a Python-side ORM
    # default (PaymentMethod.CASH_ON_COMPLETION) applied at insert time —
    # so restoring NOT NULL alone matches the original column exactly.
    op.alter_column("job_payments", "method", nullable=False)
    op.alter_column(
        "job_payments", "provider_confirmed_at", nullable=False, server_default=sa.func.now()
    )
    op.alter_column("job_payments", "provider_confirmed_at", new_column_name="confirmed_at")

    # Best-effort: the confirmer's user id is always the accepted provider
    # on this job, re-derived via job_payments -> jobs -> bids rather than
    # remembered, since the explicit column is gone.
    op.add_column("job_payments", sa.Column("confirmed_by_user_id", sa.Integer(), nullable=True))
    op.execute(
        """
        UPDATE job_payments jp
        SET confirmed_by_user_id = b.provider_id
        FROM jobs j, bids b
        WHERE jp.job_id = j.id AND j.accepted_bid_id = b.id
        """
    )
    op.alter_column("job_payments", "confirmed_by_user_id", nullable=False)
    op.create_foreign_key(
        "job_payments_confirmed_by_user_id_fkey", "job_payments", "users", ["confirmed_by_user_id"], ["id"]
    )

    op.drop_column("job_payments", "created_at")
    op.drop_column("job_payments", "client_confirmed_at")

    # Enum values are deliberately left in place: Postgres cannot remove a
    # value from an enum type, and recreating the type would require
    # rewriting every column that uses it.
