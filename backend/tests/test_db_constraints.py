import decimal

import pytest
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError, IntegrityError

from app.models import Bid, Job, JobStatus, User, UserRole
from app.security import hash_password


def _make_user(email: str, role: UserRole = UserRole.CLIENT) -> User:
    return User(
        email=email,
        full_name="Test User",
        phone_number="+9779800000000",
        role=role,
        hashed_password=hash_password("password"),
    )


def _seed_job(db_session) -> Job:
    user = _make_user("client@example.com")
    db_session.add(user)
    db_session.flush()
    job = Job(
        title="Fix leaking sink",
        description="Pipe under the sink is dripping",
        status=JobStatus.PUBLISHED,
        client_id=user.id,
        category_id=1,
        offered_amount=decimal.Decimal("1000.00"),
    )
    db_session.add(job)
    db_session.commit()
    return job


def test_job_status_rejects_value_outside_the_enum(db_session) -> None:
    """Postgres' native enum type must reject values SQLAlchemy's Python-side
    Enum check never sees. Bypass the ORM with raw SQL to prove the *database*
    enforces this, not just the client."""
    user = _make_user("client@example.com")
    db_session.add(user)
    db_session.flush()

    with pytest.raises(DBAPIError):
        db_session.execute(
            text(
                "INSERT INTO jobs (title, description, category_id, offered_amount, status, client_id) "
                "VALUES ('t', 'd', 1, 100.00, 'NOT_A_REAL_STATUS', :client_id)"
            ),
            {"client_id": user.id},
        )
        db_session.commit()

    db_session.rollback()


def test_bid_amount_preserves_numeric_precision_at_the_boundary(db_session) -> None:
    """Numeric(10, 2) allows up to 8 integer digits + 2 decimal digits.
    A Decimal at that exact boundary must round-trip without drift."""
    job = _seed_job(db_session)
    provider = _make_user("provider@example.com", role=UserRole.PROVIDER)
    db_session.add(provider)
    db_session.flush()

    boundary_amount = decimal.Decimal("99999999.99")
    db_session.add(Bid(job_id=job.id, provider_id=provider.id, amount=boundary_amount))
    db_session.commit()

    stored = db_session.query(Bid).one()
    assert stored.amount == boundary_amount


def test_bid_amount_exceeding_precision_is_rejected(db_session) -> None:
    """One digit past the boundary must fail at the database, not silently
    truncate — this is exactly the kind of overflow SQLite never enforces."""
    job = _seed_job(db_session)
    provider = _make_user("provider@example.com", role=UserRole.PROVIDER)
    db_session.add(provider)
    db_session.flush()

    too_large = decimal.Decimal("123456789.99")
    db_session.add(Bid(job_id=job.id, provider_id=provider.id, amount=too_large))

    with pytest.raises(DBAPIError):
        db_session.commit()

    db_session.rollback()


class TestOfferConstraintsAreEnforcedByTheDatabase:
    """The business rules that matter are enforced by indexes, so they hold
    even against a direct INSERT — not only against requests that happen to
    go through the endpoint."""

    def _job_and_provider(self, pg_engine):
        with pg_engine.begin() as conn:
            client_id = conn.execute(
                text(
                    "INSERT INTO users (email, full_name, phone_number, hashed_password, role) "
                    "VALUES ('c@example.com', 'C', '+977', 'x', 'CLIENT') RETURNING id"
                )
            ).scalar_one()
            provider_id = conn.execute(
                text(
                    "INSERT INTO users (email, full_name, phone_number, hashed_password, role) "
                    "VALUES ('p@example.com', 'P', '+977', 'x', 'PROVIDER') RETURNING id"
                )
            ).scalar_one()
            job_id = conn.execute(
                text(
                    "INSERT INTO jobs (title, description, category_id, offered_amount, status, client_id) "
                    "VALUES ('t', 'd', 1, 100, 'BIDS_RECEIVED', :client_id) RETURNING id"
                ),
                {"client_id": client_id},
            ).scalar_one()
        return job_id, provider_id

    def _insert_bid(self, conn, job_id, provider_id, amount, status):
        conn.execute(
            text(
                "INSERT INTO bids (job_id, provider_id, amount, status) "
                "VALUES (:job_id, :provider_id, :amount, :status)"
            ),
            {"job_id": job_id, "provider_id": provider_id, "amount": amount, "status": status},
        )

    def test_a_provider_cannot_hold_two_pending_offers_on_one_job(self, pg_engine) -> None:
        job_id, provider_id = self._job_and_provider(pg_engine)
        with pg_engine.begin() as conn:
            self._insert_bid(conn, job_id, provider_id, 90, "PENDING")

        with pytest.raises(IntegrityError):
            with pg_engine.begin() as conn:
                self._insert_bid(conn, job_id, provider_id, 95, "PENDING")

    def test_retired_offers_do_not_block_a_new_one(self, pg_engine) -> None:
        job_id, provider_id = self._job_and_provider(pg_engine)
        with pg_engine.begin() as conn:
            self._insert_bid(conn, job_id, provider_id, 90, "SUPERSEDED")
            self._insert_bid(conn, job_id, provider_id, 92, "REJECTED")
            self._insert_bid(conn, job_id, provider_id, 95, "PENDING")

        with pg_engine.begin() as conn:
            count = conn.execute(
                text("SELECT count(*) FROM bids WHERE job_id = :job_id"), {"job_id": job_id}
            ).scalar_one()
        assert count == 3

    def test_a_job_cannot_have_two_accepted_offers(self, pg_engine) -> None:
        job_id, provider_id = self._job_and_provider(pg_engine)
        with pg_engine.begin() as conn:
            other_provider = conn.execute(
                text(
                    "INSERT INTO users (email, full_name, phone_number, hashed_password, role) "
                    "VALUES ('p2@example.com', 'P2', '+977', 'x', 'PROVIDER') RETURNING id"
                )
            ).scalar_one()
            self._insert_bid(conn, job_id, provider_id, 90, "ACCEPTED")

        with pytest.raises(IntegrityError):
            with pg_engine.begin() as conn:
                self._insert_bid(conn, job_id, other_provider, 95, "ACCEPTED")

    def test_a_job_cannot_have_two_payments(self, pg_engine) -> None:
        job_id, provider_id = self._job_and_provider(pg_engine)

        with pg_engine.begin() as conn:
            conn.execute(
                text(
                    "INSERT INTO job_payments (job_id, amount, method, confirmed_by_user_id) "
                    "VALUES (:job_id, 100, 'CASH_ON_COMPLETION', :user_id)"
                ),
                {"job_id": job_id, "user_id": provider_id},
            )

        with pytest.raises(IntegrityError):
            with pg_engine.begin() as conn:
                conn.execute(
                    text(
                        "INSERT INTO job_payments (job_id, amount, method, confirmed_by_user_id) "
                        "VALUES (:job_id, 100, 'CASH_ON_COMPLETION', :user_id)"
                    ),
                    {"job_id": job_id, "user_id": provider_id},
                )
