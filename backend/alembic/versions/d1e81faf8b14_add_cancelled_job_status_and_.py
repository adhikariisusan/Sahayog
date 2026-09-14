"""add cancelled job status and cancellation fields

Adds JobStatus.CANCELLED (reachable from every pre-COMPLETED state — see
job_service.ALLOWED_TRANSITIONS), the two new notification types that go
with it and with job editing (JOB_CANCELLED, JOB_EDITED), and the two
columns that record a cancellation's own facts (when, and the client's
reason — required once a bid was already accepted, optional before that).

Revision ID: d1e81faf8b14
Revises: 541cd57da822
Create Date: 2026-09-14 11:18:21.546024

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'd1e81faf8b14'
down_revision: Union[str, Sequence[str], None] = '541cd57da822'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    with op.get_context().autocommit_block():
        op.execute("ALTER TYPE jobstatus ADD VALUE IF NOT EXISTS 'CANCELLED'")
        for value in ("JOB_CANCELLED", "JOB_EDITED"):
            op.execute(f"ALTER TYPE notificationtype ADD VALUE IF NOT EXISTS '{value}'")

    op.add_column("jobs", sa.Column("cancelled_at", sa.DateTime(), nullable=True))
    op.add_column("jobs", sa.Column("cancellation_reason", sa.String(), nullable=True))


def downgrade() -> None:
    op.drop_column("jobs", "cancellation_reason")
    op.drop_column("jobs", "cancelled_at")
    # Enum values are deliberately left in place: Postgres cannot remove a
    # value from an enum type, and recreating the type would require
    # rewriting every column that uses it.
