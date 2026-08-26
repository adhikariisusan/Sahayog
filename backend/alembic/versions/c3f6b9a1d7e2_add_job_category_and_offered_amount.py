"""add job category_id and offered_amount

Revision ID: c3f6b9a1d7e2
Revises: b7d1a4e8c2f5
Create Date: 2026-08-26 09:10:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'c3f6b9a1d7e2'
down_revision: Union[str, Sequence[str], None] = 'b7d1a4e8c2f5'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column("jobs", sa.Column("category_id", sa.Integer(), nullable=True))
    op.add_column("jobs", sa.Column("offered_amount", sa.Numeric(precision=10, scale=2), nullable=True))

    # Backfill any pre-existing rows (dev/test data only — this project has
    # no production deployment yet) before tightening to NOT NULL: unset
    # category_id goes to the catch-all "other" category, unset
    # offered_amount to 0.00 since there's no real historical price to use.
    bind = op.get_bind()
    other_category_id = bind.execute(sa.text("SELECT id FROM categories WHERE slug = 'other'")).scalar_one()
    bind.execute(
        sa.text("UPDATE jobs SET category_id = :cid WHERE category_id IS NULL"),
        {"cid": other_category_id},
    )
    bind.execute(sa.text("UPDATE jobs SET offered_amount = 0 WHERE offered_amount IS NULL"))

    op.alter_column("jobs", "category_id", nullable=False)
    op.alter_column("jobs", "offered_amount", nullable=False)
    op.create_foreign_key("fk_jobs_category_id_categories", "jobs", "categories", ["category_id"], ["id"])
    op.create_index(op.f("ix_jobs_category_id"), "jobs", ["category_id"])
    op.create_index(op.f("ix_jobs_status"), "jobs", ["status"])
    op.create_index(op.f("ix_jobs_client_id"), "jobs", ["client_id"])


def downgrade() -> None:
    op.drop_index(op.f("ix_jobs_client_id"), table_name="jobs")
    op.drop_index(op.f("ix_jobs_status"), table_name="jobs")
    op.drop_index(op.f("ix_jobs_category_id"), table_name="jobs")
    op.drop_constraint("fk_jobs_category_id_categories", "jobs", type_="foreignkey")
    op.drop_column("jobs", "offered_amount")
    op.drop_column("jobs", "category_id")
