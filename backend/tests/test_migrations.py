"""Guards the gap that let a broken deployment ship: the rest of the suite
builds its schema with `Base.metadata.create_all()`, which never runs a
single migration. Every test can therefore pass while the Alembic chain is
incomplete — and a server started against a real, un-migrated database then
500s on *every* request, because the models select columns the database
doesn't have.

These tests run the real chain against a real throwaway database and compare
the result to the models, so "the migrations are missing something" fails
here instead of in someone's dev environment.
"""

from __future__ import annotations

import pytest
from alembic import command
from alembic.config import Config
from sqlalchemy import create_engine, inspect, text

from app.config import settings
from app.database import Base

MIGRATION_DB_NAME = "sahayog_migration_check"


def _url(db_name: str) -> str:
    return settings.database_url.rsplit("/", 1)[0] + f"/{db_name}"


def _admin_engine():
    return create_engine(_url("postgres"), isolation_level="AUTOCOMMIT")


def _alembic_config(db_url: str) -> Config:
    config = Config("alembic.ini")
    config.set_main_option("sqlalchemy.url", db_url)
    return config


@pytest.fixture(scope="module")
def migrated_engine():
    """A database built the way production is: by running every migration."""
    admin = _admin_engine()
    with admin.connect() as conn:
        conn.execute(text(f'DROP DATABASE IF EXISTS "{MIGRATION_DB_NAME}"'))
        conn.execute(text(f'CREATE DATABASE "{MIGRATION_DB_NAME}"'))
    admin.dispose()

    url = _url(MIGRATION_DB_NAME)
    command.upgrade(_alembic_config(url), "head")
    engine = create_engine(url)

    yield engine

    engine.dispose()
    admin = _admin_engine()
    with admin.connect() as conn:
        conn.execute(text(f'DROP DATABASE IF EXISTS "{MIGRATION_DB_NAME}"'))
    admin.dispose()


def _model_columns() -> dict[str, set[str]]:
    return {
        table.name: {column.name for column in table.columns}
        for table in Base.metadata.tables.values()
    }


class TestMigrationsMatchTheModels:
    def test_every_model_table_exists_after_migrating(self, migrated_engine) -> None:
        actual = set(inspect(migrated_engine).get_table_names()) - {"alembic_version"}
        missing = set(_model_columns()) - actual
        assert not missing, f"tables the models declare but no migration creates: {sorted(missing)}"

    def test_every_model_column_exists_after_migrating(self, migrated_engine) -> None:
        """The exact failure this suite missed: `users.avatar_url` existed in
        the model and in no applied migration, so every query selecting a
        User raised UndefinedColumn."""
        inspector = inspect(migrated_engine)
        problems: list[str] = []
        for table, expected in _model_columns().items():
            if table not in inspector.get_table_names():
                continue
            actual = {c["name"] for c in inspector.get_columns(table)}
            for column in sorted(expected - actual):
                problems.append(f"{table}.{column}")
        assert not problems, f"columns the models declare but no migration creates: {problems}"

    def test_no_migrated_table_has_columns_the_models_dropped(self, migrated_engine) -> None:
        """The mirror image: a column left behind by migrations that the
        models no longer know about is dead weight and a stale contract."""
        inspector = inspect(migrated_engine)
        expected = _model_columns()
        problems: list[str] = []
        for table, columns in expected.items():
            if table not in inspector.get_table_names():
                continue
            actual = {c["name"] for c in inspector.get_columns(table)}
            for column in sorted(actual - columns):
                problems.append(f"{table}.{column}")
        assert not problems, f"columns migrations create that the models don't declare: {problems}"

    def test_the_invariant_bearing_indexes_are_created_by_migrations(self, migrated_engine) -> None:
        """These aren't cosmetic: they are what make "one live offer per
        provider", "one acceptance per job", "one payment per job", and "one
        conversation per job" true of the data rather than only of the code.

        The payment/conversation checks specifically assert a unique INDEX
        (matching `unique=True` on the model), not merely a unique
        constraint by some other name — a migration that builds uniqueness
        via a differently-shaped constraint is still functionally unique,
        but drifts from what `Base.metadata.create_all()` (and `alembic
        check`) expect from the model, which is exactly the bug e7db12d70e26
        fixed."""
        inspector = inspect(migrated_engine)
        bid_indexes = {index["name"] for index in inspector.get_indexes("bids")}
        assert "uq_bids_one_pending_per_provider_job" in bid_indexes
        assert "uq_bids_one_accepted_per_job" in bid_indexes

        payment_indexes = {index["name"]: index["unique"] for index in inspector.get_indexes("job_payments")}
        assert payment_indexes.get("ix_job_payments_job_id") is True

        conversation_indexes = {
            index["name"]: index["unique"] for index in inspector.get_indexes("conversations")
        }
        assert conversation_indexes.get("ix_conversations_job_id") is True

    def test_the_enum_values_the_code_uses_all_exist(self, migrated_engine) -> None:
        """A missing enum value fails at INSERT time, deep inside a request,
        rather than at import — so it has to be checked here."""
        from app.models import BidStatus, JobStatus, NotificationType, PaymentMethod

        with migrated_engine.connect() as conn:
            for enum_name, python_enum in (
                ("jobstatus", JobStatus),
                ("bidstatus", BidStatus),
                ("notificationtype", NotificationType),
                ("paymentmethod", PaymentMethod),
            ):
                actual = set(
                    conn.scalars(text(f"SELECT unnest(enum_range(NULL::{enum_name}))")).all()
                )
                missing = {member.value for member in python_enum} - actual
                assert not missing, f"{enum_name} is missing {sorted(missing)}"

    def test_the_chain_can_be_stepped_back_and_forward_again(self, migrated_engine) -> None:
        """A migration that cannot be undone can't be rolled back in an
        incident, and one that can't be re-applied breaks the next deploy."""
        config = _alembic_config(_url(MIGRATION_DB_NAME))
        command.downgrade(config, "-1")
        command.upgrade(config, "head")

        inspector = inspect(migrated_engine)
        assert "job_payments" in inspector.get_table_names()
        assert "avatar_url" in {c["name"] for c in inspector.get_columns("users")}
