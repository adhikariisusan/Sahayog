"""add device tokens

Push notifications: one row per installed app per user, sent to via
Firebase Cloud Messaging (see app/services/push_service.py).

Revision ID: b6f2a8d4e1c3
Revises: a4d8e1f3c9b7
Create Date: 2026-09-25 00:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'b6f2a8d4e1c3'
down_revision: Union[str, Sequence[str], None] = 'a4d8e1f3c9b7'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

device_platform_enum = sa.Enum("ANDROID", "IOS", name="deviceplatform")


def upgrade() -> None:
    # No separate .create() call: op.create_table's own DDL for a new enum
    # column already issues CREATE TYPE — calling .create() first as well
    # (the pattern used elsewhere for an enum added to an EXISTING table via
    # add_column) double-creates it and fails with DuplicateObject.
    op.create_table(
        "device_tokens",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("token", sa.String(), nullable=False),
        sa.Column("platform", device_platform_enum, nullable=False),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(op.f("ix_device_tokens_user_id"), "device_tokens", ["user_id"])
    op.create_index(op.f("ix_device_tokens_token"), "device_tokens", ["token"], unique=True)


def downgrade() -> None:
    op.drop_index(op.f("ix_device_tokens_token"), table_name="device_tokens")
    op.drop_index(op.f("ix_device_tokens_user_id"), table_name="device_tokens")
    # drop_table's own DDL removes the column, but not the now-orphaned
    # Postgres type itself — drop that explicitly, mirroring drop_table not
    # doing it for us the way create_table creates it for us on the way up.
    op.drop_table("device_tokens")
    device_platform_enum.drop(op.get_bind())
