from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.main import app
from app.models import Job, JobStatus, User

engine = create_engine(
    "sqlite:///:memory:",
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(bind=engine)
Base.metadata.create_all(engine)


def _override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


app.dependency_overrides[get_db] = _override_get_db
client = TestClient(app)


def test_list_jobs_returns_seeded_jobs() -> None:
    db = TestingSessionLocal()
    user = User(email="client@example.com", full_name="Ana Client")
    db.add(user)
    db.flush()
    db.add(
        Job(
            title="Fix leaking sink",
            description="Pipe under the sink is dripping",
            status=JobStatus.PUBLISHED,
            client_id=user.id,
        )
    )
    db.commit()
    db.close()

    response = client.get("/jobs")

    assert response.status_code == 200
    body = response.json()
    assert len(body) == 1
    assert body[0]["title"] == "Fix leaking sink"
    assert body[0]["status"] == "PUBLISHED"
