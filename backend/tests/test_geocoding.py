from unittest.mock import patch

import pytest

from app.config import settings
from app.services import geocoding_service


@pytest.fixture
def geoapify_configured():
    """Points geocoding_service at a fake key without ever making a real
    network call — every test here also monkeypatches `_get` directly, so
    this only exists to pass the `geoapify_configured` gate."""
    with patch.object(settings, "geoapify_api_key", "test-key"):
        yield


class TestAutocomplete:
    def test_returns_suggestions_from_geoapify(self, client, register, geoapify_configured, monkeypatch) -> None:
        headers = register("client@example.com", role="CLIENT")

        async def fake_get(path, params):
            assert path == "autocomplete"
            assert params["text"] == "kathmandu"
            return {
                "features": [
                    {
                        "properties": {
                            "formatted": "Kathmandu, Nepal",
                            "lat": 27.7172,
                            "lon": 85.3240,
                        }
                    }
                ]
            }

        monkeypatch.setattr(geocoding_service, "_get", fake_get)

        response = client.get("/geocode/autocomplete", params={"query": "kathmandu"}, headers=headers)

        assert response.status_code == 200
        assert response.json() == [
            {"formatted": "Kathmandu, Nepal", "latitude": 27.7172, "longitude": 85.324}
        ]

    def test_passes_a_proximity_bias_when_a_map_center_is_given(
        self, client, register, geoapify_configured, monkeypatch
    ) -> None:
        headers = register("client@example.com", role="CLIENT")
        seen_params = {}

        async def fake_get(path, params):
            seen_params.update(params)
            return {"features": []}

        monkeypatch.setattr(geocoding_service, "_get", fake_get)

        client.get(
            "/geocode/autocomplete",
            params={"query": "cafe", "near_lat": 27.7, "near_lon": 85.3},
            headers=headers,
        )

        assert seen_params["bias"] == "proximity:85.3,27.7"

    def test_empty_results_are_a_normal_empty_list(self, client, register, geoapify_configured, monkeypatch) -> None:
        headers = register("client@example.com", role="CLIENT")

        async def fake_get(path, params):
            return {"features": []}

        monkeypatch.setattr(geocoding_service, "_get", fake_get)

        response = client.get("/geocode/autocomplete", params={"query": "zzzzz"}, headers=headers)

        assert response.status_code == 200
        assert response.json() == []

    def test_503_when_not_configured(self, client, register) -> None:
        # Forced empty regardless of this machine's own backend/.env — a
        # dev machine with a real GEOAPIFY_API_KEY configured (the normal
        # case once someone has set one up) must not make this test
        # accidentally depend on local environment state.
        headers = register("client@example.com", role="CLIENT")

        with patch.object(settings, "geoapify_api_key", ""):
            response = client.get("/geocode/autocomplete", params={"query": "kathmandu"}, headers=headers)

        assert response.status_code == 503

    def test_502_when_geoapify_fails(self, client, register, geoapify_configured, monkeypatch) -> None:
        headers = register("client@example.com", role="CLIENT")

        async def failing_get(path, params):
            raise geocoding_service.GeocodingUpstreamError("Too many address searches right now. Please wait a moment.")

        monkeypatch.setattr(geocoding_service, "_get", failing_get)

        response = client.get("/geocode/autocomplete", params={"query": "kathmandu"}, headers=headers)

        assert response.status_code == 502
        assert "Too many address searches" in response.json()["detail"]

    def test_requires_authentication(self, client) -> None:
        response = client.get("/geocode/autocomplete", params={"query": "kathmandu"})

        assert response.status_code == 401

    def test_rejects_an_empty_query(self, client, register, geoapify_configured) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.get("/geocode/autocomplete", params={"query": ""}, headers=headers)

        assert response.status_code == 422


class TestReverse:
    def test_returns_the_best_match(self, client, register, geoapify_configured, monkeypatch) -> None:
        headers = register("client@example.com", role="CLIENT")

        async def fake_get(path, params):
            assert path == "reverse"
            assert params == {"lat": 27.7172, "lon": 85.324}
            return {
                "features": [
                    {"properties": {"formatted": "Durbar Marg, Kathmandu", "lat": 27.7172, "lon": 85.324}}
                ]
            }

        monkeypatch.setattr(geocoding_service, "_get", fake_get)

        response = client.get("/geocode/reverse", params={"lat": 27.7172, "lon": 85.324}, headers=headers)

        assert response.status_code == 200
        assert response.json()["formatted"] == "Durbar Marg, Kathmandu"

    def test_falls_back_to_the_coordinate_when_geoapify_has_no_match(
        self, client, register, geoapify_configured, monkeypatch
    ) -> None:
        headers = register("client@example.com", role="CLIENT")

        async def fake_get(path, params):
            return {"features": []}

        monkeypatch.setattr(geocoding_service, "_get", fake_get)

        response = client.get("/geocode/reverse", params={"lat": 1.0, "lon": 2.0}, headers=headers)

        assert response.status_code == 200
        body = response.json()
        assert body["latitude"] == 1.0
        assert body["longitude"] == 2.0

    def test_requires_authentication(self, client) -> None:
        response = client.get("/geocode/reverse", params={"lat": 1.0, "lon": 2.0})

        assert response.status_code == 401
