"""fix conversation and job payment unique index shape

`Conversation.job_id` and `JobPayment.job_id` are both declared
`unique=True` in models.py, which SQLAlchemy renders as one unique index.
The migrations that originally created them (b3d4e5f6a7b8, a9f3c1d7b204)
instead built a separate named UniqueConstraint plus a plain non-unique
index — functionally still unique, but a different DDL shape than the
models declare, which is exactly what `alembic check` exists to catch (and
does: it fails against `head` without this migration). This makes the two
match: drop each constraint + its non-unique index, replace both with one
true unique index, keeping the original index names so nothing else that
references them by name needs to change.

Revision ID: e7db12d70e26
Revises: 9ae1561fcd9b
Create Date: 2026-09-13 20:43:16.134536

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'e7db12d70e26'
down_revision: Union[str, Sequence[str], None] = '9ae1561fcd9b'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.drop_constraint("conversations_job_id_key", "conversations", type_="unique")
    op.drop_index("ix_conversations_job_id", table_name="conversations")
    op.create_index("ix_conversations_job_id", "conversations", ["job_id"], unique=True)

    op.drop_constraint("uq_job_payments_job_id", "job_payments", type_="unique")
    op.drop_index("ix_job_payments_job_id", table_name="job_payments")
    op.create_index("ix_job_payments_job_id", "job_payments", ["job_id"], unique=True)


def downgrade() -> None:
    op.drop_index("ix_job_payments_job_id", table_name="job_payments")
    op.create_index("ix_job_payments_job_id", "job_payments", ["job_id"])
    op.create_unique_constraint("uq_job_payments_job_id", "job_payments", ["job_id"])

    op.drop_index("ix_conversations_job_id", table_name="conversations")
    op.create_index("ix_conversations_job_id", "conversations", ["job_id"])
    op.create_unique_constraint("conversations_job_id_key", "conversations", ["job_id"])
