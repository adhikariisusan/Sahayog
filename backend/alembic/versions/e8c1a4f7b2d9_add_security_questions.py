"""add security questions

An optional, email-free password-reset path: a fixed catalog of security
questions, a user's two chosen answers (hashed), and a time-windowed
lockout on the reset attempt itself. See app/models.py's SecurityQuestion/
UserSecurityAnswer docstrings and app/services/security_question_service.py.

Revision ID: e8c1a4f7b2d9
Revises: d5b6f3a9c1e7
Create Date: 2026-09-23 16:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'e8c1a4f7b2d9'
down_revision: Union[str, Sequence[str], None] = 'd5b6f3a9c1e7'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


security_questions_table = sa.table(
    "security_questions",
    sa.column("text", sa.String),
    sa.column("is_active", sa.Boolean),
    sa.column("sort_order", sa.Integer),
)

QUESTIONS: list[str] = [
    "What city were you born in?",
    "What was the name of your first pet?",
    "What was your childhood nickname?",
    "What is your mother's maiden name?",
    "What was the name of your first school?",
    "What was the make of your first vehicle?",
]


def upgrade() -> None:
    op.add_column(
        "users",
        sa.Column("security_reset_failed_attempts", sa.Integer(), nullable=False, server_default="0"),
    )
    op.add_column("users", sa.Column("security_reset_locked_until", sa.DateTime(), nullable=True))

    op.create_table(
        "security_questions",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("text", sa.String(), nullable=False),
        sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column("sort_order", sa.Integer(), nullable=False, server_default="0"),
    )
    op.bulk_insert(
        security_questions_table,
        [{"text": text, "is_active": True, "sort_order": i} for i, text in enumerate(QUESTIONS)],
    )

    op.create_table(
        "user_security_answers",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("question_id", sa.Integer(), sa.ForeignKey("security_questions.id"), nullable=False),
        sa.Column("answer_hash", sa.String(), nullable=False),
        sa.Column("created_at", sa.DateTime(), server_default=sa.func.now(), nullable=False),
        sa.UniqueConstraint("user_id", "question_id"),
    )
    op.create_index("ix_user_security_answers_user_id", "user_security_answers", ["user_id"])


def downgrade() -> None:
    op.drop_index("ix_user_security_answers_user_id", table_name="user_security_answers")
    op.drop_table("user_security_answers")
    op.drop_table("security_questions")
    op.drop_column("users", "security_reset_locked_until")
    op.drop_column("users", "security_reset_failed_attempts")
