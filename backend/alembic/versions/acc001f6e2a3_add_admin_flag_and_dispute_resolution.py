"""add admin flag and dispute resolution

A single is_admin flag on User (not a role, not a separate table — nothing
in the system yet needs a second privilege tier), plus the fields that
record how and why an admin resolved a DISPUTED job: the outcome
(CLOSE/REOPEN), a required note, when, and by whom.

Revision ID: acc001f6e2a3
Revises: d1e81faf8b14
Create Date: 2026-09-14 11:48:32.325107

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'acc001f6e2a3'
down_revision: Union[str, Sequence[str], None] = 'd1e81faf8b14'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

dispute_resolution_enum = sa.Enum("CLOSE", "REOPEN", name="disputeresolution")


def upgrade() -> None:
    with op.get_context().autocommit_block():
        op.execute("ALTER TYPE notificationtype ADD VALUE IF NOT EXISTS 'DISPUTE_RESOLVED'")

    # Unlike most other server_default columns added this way (e.g.
    # messages.is_system in a9f3c1d7b204), the default is kept permanently
    # rather than dropped after backfilling — see is_admin's docstring in
    # models.py for why: a privilege flag should fail closed, not open, if
    # some insert path ever forgets to set it explicitly.
    op.add_column(
        "users", sa.Column("is_admin", sa.Boolean(), nullable=False, server_default=sa.false())
    )

    dispute_resolution_enum.create(op.get_bind())
    op.add_column("jobs", sa.Column("dispute_resolution", dispute_resolution_enum, nullable=True))
    op.add_column("jobs", sa.Column("dispute_resolution_note", sa.String(), nullable=True))
    op.add_column("jobs", sa.Column("dispute_resolved_at", sa.DateTime(), nullable=True))
    op.add_column("jobs", sa.Column("dispute_resolved_by_user_id", sa.Integer(), nullable=True))
    op.create_foreign_key(
        "jobs_dispute_resolved_by_user_id_fkey", "jobs", "users", ["dispute_resolved_by_user_id"], ["id"]
    )


def downgrade() -> None:
    op.drop_constraint("jobs_dispute_resolved_by_user_id_fkey", "jobs", type_="foreignkey")
    op.drop_column("jobs", "dispute_resolved_by_user_id")
    op.drop_column("jobs", "dispute_resolved_at")
    op.drop_column("jobs", "dispute_resolution_note")
    op.drop_column("jobs", "dispute_resolution")
    dispute_resolution_enum.drop(op.get_bind())

    op.drop_column("users", "is_admin")

    # Enum values are deliberately left in place: Postgres cannot remove a
    # value from an enum type, and recreating the type would require
    # rewriting every column that uses it.
