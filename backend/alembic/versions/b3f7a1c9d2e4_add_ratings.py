"""add ratings

The client's one-time 1-5 star rating of the provider on a CLOSED job: a
`ratings` table (one row per job, at most) plus a cached rating_sum/
rating_count on `users` — the same running-total relationship
CoinWallet.balance has to CoinTransaction, so reading a provider's rating
never requires summing every Rating row.

Revision ID: b3f7a1c9d2e4
Revises: a1b2c3d4e5f7
Create Date: 2026-09-23 10:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'b3f7a1c9d2e4'
down_revision: Union[str, Sequence[str], None] = 'a1b2c3d4e5f7'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "users", sa.Column("rating_sum", sa.Integer(), nullable=False, server_default="0")
    )
    op.add_column(
        "users", sa.Column("rating_count", sa.Integer(), nullable=False, server_default="0")
    )

    op.create_table(
        "ratings",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("job_id", sa.Integer(), sa.ForeignKey("jobs.id"), nullable=False),
        sa.Column("client_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("provider_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("stars", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(), server_default=sa.func.now(), nullable=False),
    )
    # A single unique index, not a separate UniqueConstraint + non-unique
    # index — matches what models.py's `unique=True, index=True` actually
    # declares (see e7db12d70e26, which fixed this exact drift for
    # Conversation.job_id/JobPayment.job_id).
    op.create_index("ix_ratings_job_id", "ratings", ["job_id"], unique=True)
    op.create_index("ix_ratings_client_id", "ratings", ["client_id"])
    op.create_index("ix_ratings_provider_id", "ratings", ["provider_id"])


def downgrade() -> None:
    op.drop_index("ix_ratings_provider_id", table_name="ratings")
    op.drop_index("ix_ratings_client_id", table_name="ratings")
    op.drop_index("ix_ratings_job_id", table_name="ratings")
    op.drop_table("ratings")

    op.drop_column("users", "rating_count")
    op.drop_column("users", "rating_sum")
