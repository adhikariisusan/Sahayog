"""make users.hashed_password nullable (Google sign-in accounts)

Revision ID: a1b2c3d4e5f7
Revises: be9cca545f2e
Create Date: 2026-09-17 00:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'a1b2c3d4e5f7'
down_revision: Union[str, Sequence[str], None] = 'be9cca545f2e'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.alter_column("users", "hashed_password", existing_type=sa.String(), nullable=True)


def downgrade() -> None:
    # A real downgrade would need a real password for any Google-only row
    # created in the meantime; none can exist before this feature ships, so
    # there is nothing to backfill here — matches how f1b2c3d4e5f6 (the
    # phone_number migration before it) only backfilled real pre-existing
    # rows, not hypothetical future ones.
    op.alter_column("users", "hashed_password", existing_type=sa.String(), nullable=False)
