"""add user phone_number

Revision ID: f1b2c3d4e5f6
Revises: e4a7d1f3c6b8
Create Date: 2026-08-26 10:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'f1b2c3d4e5f6'
down_revision: Union[str, Sequence[str], None] = 'e4a7d1f3c6b8'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column("users", sa.Column("phone_number", sa.String(), nullable=True))
    # Dev-only backfill — no production deployment exists yet, so there's no
    # real historical phone number to use for pre-existing rows.
    op.execute("UPDATE users SET phone_number = '+000000000' WHERE phone_number IS NULL")
    op.alter_column("users", "phone_number", nullable=False)


def downgrade() -> None:
    op.drop_column("users", "phone_number")
