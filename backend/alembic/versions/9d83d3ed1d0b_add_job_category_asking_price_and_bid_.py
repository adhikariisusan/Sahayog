"""add job category, asking_price, and bid status

Revision ID: 9d83d3ed1d0b
Revises: 924eb14cd0d9
Create Date: 2026-08-23 00:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = '9d83d3ed1d0b'
down_revision: Union[str, Sequence[str], None] = '924eb14cd0d9'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


job_category_enum = sa.Enum(
    'PLUMBING', 'ELECTRICAL', 'CLEANING', 'CARPENTRY', 'PAINTING',
    'MOVING', 'GARDENING', 'APPLIANCE_REPAIR', 'OTHER',
    name='jobcategory',
)
bid_status_enum = sa.Enum('PENDING', 'ACCEPTED', 'REJECTED', name='bidstatus')


def upgrade() -> None:
    """Upgrade schema."""
    # add_column() doesn't create the enum type on its own (unlike
    # create_table()), so both are created explicitly here first — same
    # gotcha as the `role` column in c4af533aa758.
    job_category_enum.create(op.get_bind(), checkfirst=True)
    bid_status_enum.create(op.get_bind(), checkfirst=True)

    # No server_default for category/asking_price: pre-production app, no
    # real data to preserve, and there's no honest value to backfill onto
    # an existing row. bids.status DOES get a server_default of PENDING —
    # that's not a guess, every pre-existing bid genuinely had no
    # accept/reject decision made on it yet.
    op.add_column('jobs', sa.Column('category', job_category_enum, nullable=False))
    op.add_column('jobs', sa.Column('asking_price', sa.Numeric(10, 2), nullable=False))
    op.add_column(
        'bids',
        sa.Column('status', bid_status_enum, nullable=False, server_default='PENDING'),
    )


def downgrade() -> None:
    """Downgrade schema."""
    op.drop_column('bids', 'status')
    op.drop_column('jobs', 'asking_price')
    op.drop_column('jobs', 'category')
    bid_status_enum.drop(op.get_bind(), checkfirst=True)
    job_category_enum.drop(op.get_bind(), checkfirst=True)
