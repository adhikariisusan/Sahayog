from unittest.mock import patch

import jwt

from app.routers import auth
from app.config import settings
from app.services.google_auth_service import InvalidGoogleTokenError


def _stub_google_claims(email: str, full_name: str = "Google User", avatar_url: str | None = "https://pic.example/a.png"):
    return {"email": email, "full_name": full_name, "avatar_url": avatar_url}


def test_new_user_gets_signup_token_not_an_account(client):
    with patch.object(settings, "google_web_client_id", "test-web-client-id"), patch.object(
        auth, "verify_google_id_token", return_value=_stub_google_claims("newgoogle@example.com")
    ):
        response = client.post("/auth/google", json={"id_token": "fake-token"})

    assert response.status_code == 200, response.text
    body = response.json()
    assert body["needs_registration"] is True
    assert body["access_token"] is None
    assert body["signup_token"]
    assert body["full_name"] == "Google User"


def test_complete_registration_creates_client_account(client):
    with patch.object(settings, "google_web_client_id", "test-web-client-id"), patch.object(
        auth, "verify_google_id_token", return_value=_stub_google_claims("newclient@example.com")
    ):
        signup = client.post("/auth/google", json={"id_token": "fake-token"}).json()

    response = client.post(
        "/auth/google/complete-registration",
        json={
            "signup_token": signup["signup_token"],
            "phone_number": "+9779800000001",
            "role": "CLIENT",
        },
    )
    assert response.status_code == 201, response.text
    token = response.json()["access_token"]

    me = client.get("/users/me", headers={"Authorization": f"Bearer {token}"})
    assert me.status_code == 200
    assert me.json()["email"] == "newclient@example.com"
    assert me.json()["role"] == "CLIENT"


def test_complete_registration_as_provider_with_categories(client):
    # Category id 1 always exists in tests — see conftest's
    # _seed_default_category.
    with patch.object(settings, "google_web_client_id", "test-web-client-id"), patch.object(
        auth, "verify_google_id_token", return_value=_stub_google_claims("newprovider@example.com")
    ):
        signup = client.post("/auth/google", json={"id_token": "fake-token"}).json()

    response = client.post(
        "/auth/google/complete-registration",
        json={
            "signup_token": signup["signup_token"],
            "phone_number": "+9779800000002",
            "role": "PROVIDER",
            "category_ids": [1],
        },
    )
    assert response.status_code == 201, response.text


def test_existing_user_logs_in_directly(client, register):
    register("linked@example.com", password="s3cret-pass")

    with patch.object(settings, "google_web_client_id", "test-web-client-id"), patch.object(
        auth, "verify_google_id_token", return_value=_stub_google_claims("linked@example.com")
    ):
        response = client.post("/auth/google", json={"id_token": "fake-token"})

    assert response.status_code == 200, response.text
    body = response.json()
    assert body["needs_registration"] is False
    assert body["access_token"]

    me = client.get("/users/me", headers={"Authorization": f"Bearer {body['access_token']}"})
    assert me.status_code == 200
    assert me.json()["email"] == "linked@example.com"


def test_google_auth_not_configured_returns_503(client):
    with patch.object(settings, "google_web_client_id", ""):
        response = client.post("/auth/google", json={"id_token": "fake-token"})
    assert response.status_code == 503


def test_invalid_google_token_returns_401(client):
    with patch.object(settings, "google_web_client_id", "test-web-client-id"), patch.object(
        auth, "verify_google_id_token", side_effect=InvalidGoogleTokenError("bad token")
    ):
        response = client.post("/auth/google", json={"id_token": "garbage"})
    assert response.status_code == 401


def test_expired_signup_token_rejected(client):
    from datetime import datetime, timedelta, timezone

    expired_token = jwt.encode(
        {
            "purpose": "google_signup",
            "email": "expired@example.com",
            "full_name": "Expired",
            "avatar_url": None,
            "exp": datetime.now(timezone.utc) - timedelta(minutes=1),
        },
        settings.jwt_secret_key,
        algorithm=settings.jwt_algorithm,
    )
    response = client.post(
        "/auth/google/complete-registration",
        json={"signup_token": expired_token, "phone_number": "+9779800000003", "role": "CLIENT"},
    )
    assert response.status_code == 400


def test_signup_token_email_registered_mid_flow_is_rejected(client, register):
    with patch.object(settings, "google_web_client_id", "test-web-client-id"), patch.object(
        auth, "verify_google_id_token", return_value=_stub_google_claims("race@example.com")
    ):
        signup = client.post("/auth/google", json={"id_token": "fake-token"}).json()

    # Someone else (or the same person via a different path) registers this
    # email with a real password before the Google signup is completed.
    register("race@example.com", password="s3cret-pass")

    response = client.post(
        "/auth/google/complete-registration",
        json={"signup_token": signup["signup_token"], "phone_number": "+9779800000004", "role": "CLIENT"},
    )
    assert response.status_code == 400


def test_google_only_account_cannot_password_login(client):
    with patch.object(settings, "google_web_client_id", "test-web-client-id"), patch.object(
        auth, "verify_google_id_token", return_value=_stub_google_claims("nopassword@example.com")
    ):
        signup = client.post("/auth/google", json={"id_token": "fake-token"}).json()

    client.post(
        "/auth/google/complete-registration",
        json={"signup_token": signup["signup_token"], "phone_number": "+9779800000005", "role": "CLIENT"},
    )

    response = client.post(
        "/login", json={"email": "nopassword@example.com", "password": "anything-at-all"}
    )
    assert response.status_code == 401
