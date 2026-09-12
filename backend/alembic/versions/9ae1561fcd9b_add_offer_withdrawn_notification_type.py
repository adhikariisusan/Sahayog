"""add offer withdrawn notification type

BidStatus.WITHDRAWN has existed since the initial schema but no endpoint
ever set it. This adds the one thing actually missing to support a real
withdraw action: a notification type so the client learns a pending offer
was retracted, instead of it silently disappearing from their list.

Revision ID: 9ae1561fcd9b
Revises: a9f3c1d7b204
Create Date: 2026-09-12 15:41:49.413435

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = '9ae1561fcd9b'
down_revision: Union[str, Sequence[str], None] = 'a9f3c1d7b204'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # ALTER TYPE ... ADD VALUE cannot run inside a transaction block on
    # older Postgres, and alembic wraps migrations in one — autocommit_block
    # is the portable way round it (same pattern as a9f3c1d7b204).
    with op.get_context().autocommit_block():
        op.execute("ALTER TYPE notificationtype ADD VALUE IF NOT EXISTS 'OFFER_WITHDRAWN'")


def downgrade() -> None:
    # Enum values are deliberately left in place: Postgres cannot remove a
    # value from an enum type, and recreating the type would require
    # rewriting every column that uses it.
    pass
