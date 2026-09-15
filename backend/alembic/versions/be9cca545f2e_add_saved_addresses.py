"""add saved addresses

A client's reusable address book — see app.models.SavedAddress. Backs
GET/POST /users/me/addresses and DELETE /users/me/addresses/{id}.

Note: autogenerate against this dev database (the PostGIS/tiger-geocoder
Docker image) also picked up dozens of unrelated create/drop statements for
tiger-geocoder's own lookup tables (place_lookup, tabblock, edges, ...) —
those aren't part of this project's schema, just extension-installed tables
autogenerate doesn't know to ignore. Stripped by hand; this migration only
ever touches `saved_addresses`.

Revision ID: be9cca545f2e
Revises: acc001f6e2a3
Create Date: 2026-09-14 21:00:42.561654

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

# revision identifiers, used by Alembic.
revision: str = 'be9cca545f2e'
down_revision: Union[str, Sequence[str], None] = 'acc001f6e2a3'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        'saved_addresses',
        sa.Column('id', sa.Integer(), nullable=False),
        sa.Column('user_id', sa.Integer(), nullable=False),
        sa.Column('label', sa.String(), nullable=False),
        sa.Column('address', sa.String(), nullable=False),
        sa.Column('latitude', sa.Float(), nullable=False),
        sa.Column('longitude', sa.Float(), nullable=False),
        sa.Column('created_at', sa.DateTime(), server_default=sa.text('now()'), nullable=False),
        sa.ForeignKeyConstraint(['user_id'], ['users.id']),
        sa.PrimaryKeyConstraint('id'),
    )
    op.create_index(
        op.f('ix_saved_addresses_user_id'), 'saved_addresses', ['user_id'], unique=False
    )


def downgrade() -> None:
    op.drop_index(op.f('ix_saved_addresses_user_id'), table_name='saved_addresses')
    op.drop_table('saved_addresses')
