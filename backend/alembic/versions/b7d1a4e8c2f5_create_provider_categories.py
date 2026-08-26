"""create provider_categories

Revision ID: b7d1a4e8c2f5
Revises: a1c9f2e6b3d4
Create Date: 2026-08-26 09:05:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'b7d1a4e8c2f5'
down_revision: Union[str, Sequence[str], None] = 'a1c9f2e6b3d4'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "provider_categories",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("provider_id", sa.Integer(), nullable=False),
        sa.Column("category_id", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["provider_id"], ["users.id"]),
        sa.ForeignKeyConstraint(["category_id"], ["categories.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint(
            "provider_id", "category_id", name="uq_provider_categories_provider_id_category_id"
        ),
    )
    op.create_index(
        op.f("ix_provider_categories_provider_id"), "provider_categories", ["provider_id"]
    )
    op.create_index(
        op.f("ix_provider_categories_category_id"), "provider_categories", ["category_id"]
    )


def downgrade() -> None:
    op.drop_index(op.f("ix_provider_categories_category_id"), table_name="provider_categories")
    op.drop_index(op.f("ix_provider_categories_provider_id"), table_name="provider_categories")
    op.drop_table("provider_categories")
