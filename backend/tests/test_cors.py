from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_allows_localhost_origin_preflight_in_development() -> None:
    response = client.options(
        "/register",
        headers={
            "Origin": "http://localhost:54321",
            "Access-Control-Request-Method": "POST",
        },
    )

    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == "http://localhost:54321"


def test_rejects_an_untrusted_origin() -> None:
    response = client.options(
        "/register",
        headers={
            "Origin": "http://evil.example.com",
            "Access-Control-Request-Method": "POST",
        },
    )

    assert "access-control-allow-origin" not in response.headers
