import decimal

import pytest
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError

from app.models import Bid, Job, JobCategory, JobStatus, User, UserRole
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
        category=JobCategory.PLUMBING,
        asking_price=decimal.Decimal("100.00"),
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
                "INSERT INTO jobs (title, description, category, asking_price, status, client_id) "
                "VALUES ('t', 'd', 'PLUMBING', 100.00, 'NOT_A_REAL_STATUS', :client_id)"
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
