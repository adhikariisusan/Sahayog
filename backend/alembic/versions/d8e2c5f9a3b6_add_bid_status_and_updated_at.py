"""add bid status and updated_at

Revision ID: d8e2c5f9a3b6
Revises: c3f6b9a1d7e2
Create Date: 2026-08-26 09:15:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'd8e2c5f9a3b6'
down_revision: Union[str, Sequence[str], None] = 'c3f6b9a1d7e2'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

bid_status_enum = sa.Enum("PENDING", "ACCEPTED", "REJECTED", "WITHDRAWN", name="bidstatus")


def upgrade() -> None:
    bid_status_enum.create(op.get_bind(), checkfirst=True)
    # server_default here only to backfill existing rows; dropped right
    # after so future inserts rely on the model's Python-side default
    # (matching how JobStatus.DRAFT's default is handled), not a DB default.
    op.add_column(
        "bids", sa.Column("status", bid_status_enum, nullable=False, server_default="PENDING")
    )
    op.alter_column("bids", "status", server_default=None)
    op.add_column(
        "bids",
        sa.Column("updated_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
    )
    op.create_index(op.f("ix_bids_status"), "bids", ["status"])
    op.create_index(op.f("ix_bids_job_id"), "bids", ["job_id"])
    op.create_index(op.f("ix_bids_provider_id"), "bids", ["provider_id"])


def downgrade() -> None:
    op.drop_index(op.f("ix_bids_provider_id"), table_name="bids")
    op.drop_index(op.f("ix_bids_job_id"), table_name="bids")
    op.drop_index(op.f("ix_bids_status"), table_name="bids")
    op.drop_column("bids", "updated_at")
    op.drop_column("bids", "status")
    bid_status_enum.drop(op.get_bind(), checkfirst=True)
