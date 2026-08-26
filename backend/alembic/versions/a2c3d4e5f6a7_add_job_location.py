"""add job location fields

Revision ID: a2c3d4e5f6a7
Revises: f1b2c3d4e5f6
Create Date: 2026-08-26 10:05:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'a2c3d4e5f6a7'
down_revision: Union[str, Sequence[str], None] = 'f1b2c3d4e5f6'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # Plain float columns, not a PostGIS geography type: this dev machine's
    # Postgres doesn't have the PostGIS extension installed. Distance uses
    # the Haversine formula (app/services/location_service.py) — a real
    # calculation from real coordinates, not spatially indexed. Migrating to
    # a geography column + GiST index later is additive.
    op.add_column("jobs", sa.Column("latitude", sa.Float(), nullable=True))
    op.add_column("jobs", sa.Column("longitude", sa.Float(), nullable=True))
    op.add_column("jobs", sa.Column("address", sa.String(), nullable=True))


def downgrade() -> None:
    op.drop_column("jobs", "address")
    op.drop_column("jobs", "longitude")
    op.drop_column("jobs", "latitude")
