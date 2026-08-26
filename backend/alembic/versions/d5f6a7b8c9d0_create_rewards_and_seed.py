"""create rewards and seed catalog

Revision ID: d5f6a7b8c9d0
Revises: c4e5f6a7b8c9
Create Date: 2026-08-26 10:20:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'd5f6a7b8c9d0'
down_revision: Union[str, Sequence[str], None] = 'c4e5f6a7b8c9'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

rewards_table = sa.table(
    "rewards",
    sa.column("name", sa.String),
    sa.column("description", sa.String),
    sa.column("cost", sa.Integer),
    sa.column("is_active", sa.Boolean),
)


def upgrade() -> None:
    op.create_table(
        "rewards",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("name", sa.String(), nullable=False),
        sa.Column("description", sa.String(), nullable=True),
        sa.Column("cost", sa.Integer(), nullable=False),
        sa.Column("is_active", sa.Boolean(), nullable=False),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.PrimaryKeyConstraint("id"),
    )

    op.bulk_insert(
        rewards_table,
        [
            {
                "name": "Priority Job Alerts",
                "description": "Get notified about new matching jobs before other providers.",
                "cost": 50,
                "is_active": True,
            },
            {
                "name": "Profile Boost",
                "description": "Your profile appears higher in job matching for 7 days.",
                "cost": 100,
                "is_active": True,
            },
            {
                "name": "Sahayog Service Benefit",
                "description": "A small thank-you benefit from the Sahayog team.",
                "cost": 200,
                "is_active": True,
            },
        ],
    )


def downgrade() -> None:
    op.drop_table("rewards")
