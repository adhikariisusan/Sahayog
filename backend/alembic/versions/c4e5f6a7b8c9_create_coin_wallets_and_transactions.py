"""create coin_wallets and coin_transactions

Revision ID: c4e5f6a7b8c9
Revises: b3d4e5f6a7b8
Create Date: 2026-08-26 10:15:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'c4e5f6a7b8c9'
down_revision: Union[str, Sequence[str], None] = 'b3d4e5f6a7b8'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

coin_transaction_type_enum = sa.Enum("JOB_COMPLETED", "REWARD_REDEMPTION", name="cointransactiontype")


def upgrade() -> None:
    op.create_table(
        "coin_wallets",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("balance", sa.Integer(), nullable=False),
        sa.Column("updated_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("user_id"),
    )

    # Unlike add_column (used for bids.status), create_table creates any
    # enum types its columns need on its own — no explicit .create() call.
    op.create_table(
        "coin_transactions",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("amount", sa.Integer(), nullable=False),
        sa.Column("type", coin_transaction_type_enum, nullable=False),
        sa.Column("reference_type", sa.String(), nullable=True),
        sa.Column("reference_id", sa.Integer(), nullable=True),
        sa.Column("description", sa.String(), nullable=False),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(op.f("ix_coin_transactions_user_id"), "coin_transactions", ["user_id"])
    op.create_index(op.f("ix_coin_transactions_created_at"), "coin_transactions", ["created_at"])
    # Partial unique index: guarantees a given job can only ever produce one
    # JOB_COMPLETED coin transaction, even if the completion endpoint is
    # called twice concurrently — the second INSERT raises IntegrityError,
    # which app/services/reward_service.py treats as "already awarded".
    # Reward redemptions are deliberately NOT covered by this index, since
    # redeeming the same reward twice is a legitimate, separate action.
    op.execute(
        "CREATE UNIQUE INDEX uq_coin_transactions_job_completed "
        "ON coin_transactions (reference_id) "
        "WHERE type = 'JOB_COMPLETED' AND reference_type = 'job'"
    )


def downgrade() -> None:
    op.execute("DROP INDEX IF EXISTS uq_coin_transactions_job_completed")
    op.drop_index(op.f("ix_coin_transactions_created_at"), table_name="coin_transactions")
    op.drop_index(op.f("ix_coin_transactions_user_id"), table_name="coin_transactions")
    op.drop_table("coin_transactions")
    coin_transaction_type_enum.drop(op.get_bind(), checkfirst=True)
    op.drop_table("coin_wallets")
