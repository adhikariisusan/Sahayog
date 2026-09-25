"""add account deletion

Delete Account is a soft delete: `is_deleted`/`deleted_at` on users, both
nullable-safe with a permanent server default (fails closed, same reasoning
as `is_admin`). See app/services/account_deletion_service.py.

Revision ID: a4d8e1f3c9b7
Revises: e8c1a4f7b2d9
Create Date: 2026-09-24 00:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'a4d8e1f3c9b7'
down_revision: Union[str, Sequence[str], None] = 'e8c1a4f7b2d9'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "users",
        sa.Column("is_deleted", sa.Boolean(), nullable=False, server_default=sa.text("false")),
    )
    op.add_column("users", sa.Column("deleted_at", sa.DateTime(), nullable=True))


def downgrade() -> None:
    op.drop_column("users", "deleted_at")
    op.drop_column("users", "is_deleted")
