"""add jobs_completed_count

A cached count of how many jobs a user has done as the accepted provider —
same running-total relationship rating_sum/rating_count already have to the
Rating ledger. Incremented in job_service.transition_job_status the moment
a job reaches CLOSED.

Revision ID: c4a2e8f1b6d3
Revises: b3f7a1c9d2e4
Create Date: 2026-09-23 12:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'c4a2e8f1b6d3'
down_revision: Union[str, Sequence[str], None] = 'b3f7a1c9d2e4'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "users",
        sa.Column("jobs_completed_count", sa.Integer(), nullable=False, server_default="0"),
    )


def downgrade() -> None:
    op.drop_column("users", "jobs_completed_count")
