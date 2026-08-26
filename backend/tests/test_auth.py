import jwt

from app.config import settings


def _register(client, email="new@example.com", password="s3cret-pass", role="CLIENT"):
    return client.post(
        "/register",
        json={
            "email": email,
            "full_name": "New User",
            "phone_number": "+9779800000000",
            "password": password,
            "role": role,
        },
    )


def test_token_carries_the_users_role_as_a_client_side_hint(client) -> None:
    response = _register(client, email="provider@example.com", role="PROVIDER")

    token = response.json()["access_token"]
    payload = jwt.decode(token, settings.jwt_secret_key, algorithms=[settings.jwt_algorithm])

    assert payload["role"] == "PROVIDER"


def test_register_returns_a_usable_token(client) -> None:
    response = _register(client)

    assert response.status_code == 201
    token = response.json()["access_token"]

    jobs_response = client.get("/jobs", headers={"Authorization": f"Bearer {token}"})
    assert jobs_response.status_code == 200


def test_register_without_a_role_defaults_to_client(client) -> None:
    response = client.post(
        "/register",
        json={
            "email": "no-role@example.com",
            "full_name": "New User",
            "phone_number": "+9779800000000",
            "password": "s3cret-pass",
        },
    )

    assert response.status_code == 201
    token = response.json()["access_token"]
    payload = jwt.decode(token, settings.jwt_secret_key, algorithms=[settings.jwt_algorithm])
    assert payload["role"] == "CLIENT"


def test_register_rejects_duplicate_email(client) -> None:
    _register(client, email="dupe@example.com")

    response = _register(client, email="dupe@example.com")

    assert response.status_code == 400


def test_login_succeeds_with_correct_password(client) -> None:
    _register(client, email="login@example.com", password="correct-pass")

    response = client.post("/login", json={"email": "login@example.com", "password": "correct-pass"})

    assert response.status_code == 200
    assert "access_token" in response.json()


def test_login_rejects_wrong_password(client) -> None:
    _register(client, email="login2@example.com", password="correct-pass")

    response = client.post("/login", json={"email": "login2@example.com", "password": "wrong-pass"})

    assert response.status_code == 401


def test_login_rejects_unknown_email(client) -> None:
    response = client.post("/login", json={"email": "nobody@example.com", "password": "whatever"})

    assert response.status_code == 401
