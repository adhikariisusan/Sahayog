import decimal

import pytest

from app.models import Job, JobCategory, JobStatus, User
from app.security import hash_password


@pytest.fixture
def auth_headers(client):
    response = client.post(
        "/register",
        json={
            "email": "caller@example.com",
            "full_name": "Cal Caller",
            "phone_number": "+9779800000000",
            "password": "s3cret-pass",
            "role": "CLIENT",
        },
    )
    assert response.status_code == 201
    token = response.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def test_list_jobs_requires_authentication(client) -> None:
    response = client.get("/jobs")

    assert response.status_code == 401


def test_list_jobs_returns_seeded_jobs(client, db_session, auth_headers) -> None:
    owner = User(
        email="owner@example.com",
        full_name="Ana Owner",
        phone_number="+9779800000000",
        role="CLIENT",
        hashed_password=hash_password("owner-pass"),
    )
    db_session.add(owner)
    db_session.flush()
    db_session.add(
        Job(
            title="Fix leaking sink",
            description="Pipe under the sink is dripping",
            category=JobCategory.PLUMBING,
            asking_price=decimal.Decimal("100.00"),
            status=JobStatus.PUBLISHED,
            client_id=owner.id,
            category_id=1,
            offered_amount=decimal.Decimal("1000.00"),
        )
    )
    db_session.commit()

    response = client.get("/jobs", headers=auth_headers)

    assert response.status_code == 200
    body = response.json()
    assert len(body) == 1
    assert body[0]["title"] == "Fix leaking sink"
    assert body[0]["status"] == "PUBLISHED"


def test_list_jobs_returns_empty_list_when_none_exist(client, auth_headers) -> None:
    response = client.get("/jobs", headers=auth_headers)

    assert response.status_code == 200
    assert response.json() == []
