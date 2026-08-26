import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text
from sqlalchemy.orm import sessionmaker

from app.config import settings
from app.database import Base, get_db
from app.main import app

TEST_DB_NAME = "sahayog_test"


def _admin_engine():
    admin_url = settings.database_url.rsplit("/", 1)[0] + "/postgres"
    return create_engine(admin_url, isolation_level="AUTOCOMMIT")


@pytest.fixture(scope="session")
def pg_engine():
    """Session-scoped engine bound to a throwaway Postgres database.

    Created fresh and dropped at the end of the run so tests never touch
    the real dev database, while still exercising real Postgres behavior
    (enum enforcement, Numeric precision) that SQLite can't.
    """
    admin_engine = _admin_engine()
    with admin_engine.connect() as conn:
        conn.execute(text(f'DROP DATABASE IF EXISTS "{TEST_DB_NAME}"'))
        conn.execute(text(f'CREATE DATABASE "{TEST_DB_NAME}"'))
    admin_engine.dispose()

    test_db_url = settings.database_url.rsplit("/", 1)[0] + f"/{TEST_DB_NAME}"
    engine = create_engine(test_db_url)
    Base.metadata.create_all(engine)

    yield engine

    engine.dispose()
    admin_engine = _admin_engine()
    with admin_engine.connect() as conn:
        conn.execute(text(f'DROP DATABASE IF EXISTS "{TEST_DB_NAME}"'))
    admin_engine.dispose()


@pytest.fixture(autouse=True)
def _clean_tables(pg_engine):
    """Truncate all tables before every test so tests are order-independent.

    Uses `.tables` (unordered), not `.sorted_tables`: TRUNCATE ... CASCADE
    is one atomic statement and doesn't need dependency order, and jobs/bids
    have a genuine FK cycle (bids.job_id, jobs.accepted_bid_id) that makes
    `.sorted_tables` emit a SAWarning on every call.
    """
    table_names = ", ".join(t.name for t in Base.metadata.tables.values())
    with pg_engine.begin() as conn:
        conn.execute(text(f"TRUNCATE TABLE {table_names} RESTART IDENTITY CASCADE"))
    yield


@pytest.fixture(autouse=True)
def _seed_default_category(_clean_tables, pg_engine):
    """Guarantees category id 1 ("Cooking") exists for every test.

    Tests build their schema via `Base.metadata.create_all`, not the real
    seed migration, so nothing else populates `categories`. Jobs require a
    valid `category_id`; rather than threading a `category_id` fixture
    through every job-creation call site, tests that don't care which
    category just hardcode `1` — safe because `_clean_tables` restarts the
    id sequence before this runs, so this is always the first (and only)
    row inserted.
    """
    with pg_engine.begin() as conn:
        conn.execute(
            text(
                "INSERT INTO categories (name, slug, is_active, sort_order) "
                "VALUES ('Cooking', 'cooking', true, 0)"
            )
        )


@pytest.fixture
def db_session(pg_engine):
    session_factory = sessionmaker(bind=pg_engine)
    session = session_factory()
    try:
        yield session
    finally:
        session.close()


@pytest.fixture
def client(pg_engine):
    session_factory = sessionmaker(bind=pg_engine)

    def _override_get_db():
        db = session_factory()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = _override_get_db
    with TestClient(app) as test_client:
        yield test_client
    app.dependency_overrides.pop(get_db, None)


@pytest.fixture
def register(client):
    """Registers a user via the real /register endpoint and returns an
    Authorization header dict for it, ready to pass to `client.<verb>(...)`."""

    def _register(
        email: str,
        role: str = "CLIENT",
        password: str = "s3cret-pass",
        full_name: str = "Test User",
    ) -> dict[str, str]:
        response = client.post(
            "/register",
            json={"email": email, "full_name": full_name, "password": password, "role": role},
        )
        assert response.status_code == 201, response.text
        token = response.json()["access_token"]
        return {"Authorization": f"Bearer {token}"}

    return _register
