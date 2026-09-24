"""Forgot-password: an emailed 6-digit code, capped attempts, and no way
for a caller to tell whether a given email even has an account."""

from unittest.mock import patch

import pytest

from app.config import settings
from app.services import password_reset_service


@pytest.fixture
def email_configured():
    """Points email_service at fake SMTP settings without ever making a
    real network call — every test here also monkeypatches
    send_password_reset_email directly, so this only exists to pass the
    `email_configured` gate."""
    with patch.object(settings, "smtp_host", "smtp.test"), patch.object(
        settings, "smtp_from_address", "noreply@test.example"
    ):
        yield


def _register(client, email="client@example.com", password="s3cret-pass"):
    return client.post(
        "/register",
        json={
            "email": email,
            "full_name": "Test Client",
            "phone_number": "+9779800000000",
            "password": password,
            "role": "CLIENT",
        },
    )


def _capture_sent_code(monkeypatch):
    sent = {}

    def fake_send(to_email, code):
        sent["to_email"] = to_email
        sent["code"] = code

    monkeypatch.setattr(password_reset_service, "send_password_reset_email", fake_send)
    return sent


class TestRequestReset:
    def test_sends_a_code_for_a_real_account(self, client, email_configured, monkeypatch) -> None:
        _register(client, email="client@example.com")
        sent = _capture_sent_code(monkeypatch)

        response = client.post("/auth/password-reset/request", json={"email": "client@example.com"})

        assert response.status_code == 200
        assert sent["to_email"] == "client@example.com"
        assert len(sent["code"]) == 6
        assert sent["code"].isdigit()

    def test_looks_identical_for_an_email_with_no_account(self, client, email_configured, monkeypatch) -> None:
        sent = _capture_sent_code(monkeypatch)

        response = client.post("/auth/password-reset/request", json={"email": "nobody@example.com"})

        assert response.status_code == 200
        assert sent == {}

    def test_503_when_email_is_not_configured(self, client) -> None:
        _register(client, email="client@example.com")

        response = client.post("/auth/password-reset/request", json={"email": "client@example.com"})

        assert response.status_code == 503

    def test_unconfigured_503_does_not_reveal_whether_the_account_exists(self, client) -> None:
        _register(client, email="client@example.com")

        real_account = client.post(
            "/auth/password-reset/request", json={"email": "client@example.com"}
        )
        no_account = client.post("/auth/password-reset/request", json={"email": "nobody@example.com"})

        assert real_account.status_code == no_account.status_code == 503

    def test_a_new_request_invalidates_the_previous_code(self, client, email_configured, monkeypatch) -> None:
        _register(client, email="client@example.com")
        sent = _capture_sent_code(monkeypatch)

        client.post("/auth/password-reset/request", json={"email": "client@example.com"})
        old_code = sent["code"]
        client.post("/auth/password-reset/request", json={"email": "client@example.com"})
        new_code = sent["code"]

        confirm = client.post(
            "/auth/password-reset/confirm",
            json={"email": "client@example.com", "code": old_code, "new_password": "new-password-1"},
        )
        assert confirm.status_code == 400
        assert old_code != new_code


class TestConfirmReset:
    def test_a_valid_code_resets_the_password_and_logs_in(self, client, email_configured, monkeypatch) -> None:
        _register(client, email="client@example.com", password="original-pass")
        sent = _capture_sent_code(monkeypatch)
        client.post("/auth/password-reset/request", json={"email": "client@example.com"})

        response = client.post(
            "/auth/password-reset/confirm",
            json={"email": "client@example.com", "code": sent["code"], "new_password": "brand-new-pass"},
        )

        assert response.status_code == 200
        token = response.json()["access_token"]
        # The new token actually works.
        assert client.get("/jobs", headers={"Authorization": f"Bearer {token}"}).status_code == 200

        old_password_login = client.post(
            "/login", json={"email": "client@example.com", "password": "original-pass"}
        )
        assert old_password_login.status_code == 401
        new_password_login = client.post(
            "/login", json={"email": "client@example.com", "password": "brand-new-pass"}
        )
        assert new_password_login.status_code == 200

    def test_a_wrong_code_is_rejected(self, client, email_configured, monkeypatch) -> None:
        _register(client, email="client@example.com")
        _capture_sent_code(monkeypatch)
        client.post("/auth/password-reset/request", json={"email": "client@example.com"})

        response = client.post(
            "/auth/password-reset/confirm",
            json={"email": "client@example.com", "code": "000000", "new_password": "new-password-1"},
        )

        assert response.status_code == 400

    def test_a_code_cannot_be_reused(self, client, email_configured, monkeypatch) -> None:
        _register(client, email="client@example.com")
        sent = _capture_sent_code(monkeypatch)
        client.post("/auth/password-reset/request", json={"email": "client@example.com"})

        first = client.post(
            "/auth/password-reset/confirm",
            json={"email": "client@example.com", "code": sent["code"], "new_password": "new-password-1"},
        )
        second = client.post(
            "/auth/password-reset/confirm",
            json={"email": "client@example.com", "code": sent["code"], "new_password": "new-password-2"},
        )

        assert first.status_code == 200
        assert second.status_code == 400

    def test_five_wrong_guesses_exhaust_the_code(self, client, email_configured, monkeypatch) -> None:
        _register(client, email="client@example.com")
        sent = _capture_sent_code(monkeypatch)
        client.post("/auth/password-reset/request", json={"email": "client@example.com"})

        for _ in range(5):
            response = client.post(
                "/auth/password-reset/confirm",
                json={"email": "client@example.com", "code": "000000", "new_password": "new-password-1"},
            )
            assert response.status_code == 400

        # The real code no longer works either, even though it was never
        # itself guessed wrong — the code as a whole is spent.
        response = client.post(
            "/auth/password-reset/confirm",
            json={"email": "client@example.com", "code": sent["code"], "new_password": "new-password-1"},
        )
        assert response.status_code == 400

    def test_no_outstanding_code_is_rejected(self, client) -> None:
        _register(client, email="client@example.com")

        response = client.post(
            "/auth/password-reset/confirm",
            json={"email": "client@example.com", "code": "123456", "new_password": "new-password-1"},
        )

        assert response.status_code == 400

    def test_an_unknown_email_is_rejected_the_same_way(self, client) -> None:
        response = client.post(
            "/auth/password-reset/confirm",
            json={"email": "nobody@example.com", "code": "123456", "new_password": "new-password-1"},
        )

        assert response.status_code == 400

    def test_a_short_new_password_is_rejected(self, client, email_configured, monkeypatch) -> None:
        _register(client, email="client@example.com")
        sent = _capture_sent_code(monkeypatch)
        client.post("/auth/password-reset/request", json={"email": "client@example.com"})

        response = client.post(
            "/auth/password-reset/confirm",
            json={"email": "client@example.com", "code": sent["code"], "new_password": "short"},
        )

        assert response.status_code == 422

    def test_a_google_only_account_is_never_sent_a_code(self, client, db_session, email_configured, monkeypatch) -> None:
        from app.models import User, UserRole

        db_session.add(
            User(
                email="google-only@example.com",
                full_name="Google User",
                phone_number="+9779800000001",
                role=UserRole.CLIENT,
                hashed_password=None,
            )
        )
        db_session.commit()
        sent = _capture_sent_code(monkeypatch)

        response = client.post(
            "/auth/password-reset/request", json={"email": "google-only@example.com"}
        )

        assert response.status_code == 200
        assert sent == {}
