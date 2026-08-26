def _create_job(client, headers, **overrides):
    payload = {
        "title": "Fix leaking sink",
        "description": "Kitchen tap",
        "category_id": 1,
        "offered_amount": "1000.00",
    }
    payload.update(overrides)
    return client.post("/jobs", json=payload, headers=headers)


class TestUserLocation:
    def test_can_set_own_location(self, client, register) -> None:
        headers = register("provider@example.com", role="PROVIDER")

        response = client.put(
            "/users/me/location", json={"latitude": 27.7172, "longitude": 85.3240}, headers=headers
        )

        assert response.status_code == 200

    def test_requires_authentication(self, client) -> None:
        response = client.put("/users/me/location", json={"latitude": 27.7, "longitude": 85.3})

        assert response.status_code == 401


class TestJobLocation:
    def test_job_created_with_location_returns_it(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        job = _create_job(
            client, headers, latitude=27.7172, longitude=85.3240, address="Kathmandu, Nepal"
        ).json()

        assert job["latitude"] == 27.7172
        assert job["longitude"] == 85.3240
        assert job["address"] == "Kathmandu, Nepal"

    def test_job_without_location_has_null_fields(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        job = _create_job(client, headers).json()

        assert job["latitude"] is None
        assert job["longitude"] is None

    def test_get_job_location_endpoint(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers, latitude=27.7, longitude=85.3, address="Somewhere").json()

        response = client.get(f"/jobs/{job['id']}/location", headers=headers)

        assert response.status_code == 200
        assert response.json() == {"latitude": 27.7, "longitude": 85.3, "address": "Somewhere"}


class TestJobRoute:
    def test_computes_real_distance_between_provider_and_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        # Kathmandu (job) vs. Pokhara (provider) — a known, non-trivial
        # real-world distance, roughly 130-140 km apart.
        job = _create_job(client, client_headers, latitude=27.7172, longitude=85.3240).json()
        client.put(
            "/users/me/location", json={"latitude": 28.2096, "longitude": 83.9856}, headers=provider_headers
        )

        response = client.get(f"/jobs/{job['id']}/route", headers=provider_headers)

        assert response.status_code == 200
        body = response.json()
        assert 100 < body["distance_km"] < 170
        assert body["estimated_travel_time_minutes"] > 0

    def test_requires_job_location(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_job(client, client_headers).json()
        client.put(
            "/users/me/location", json={"latitude": 28.2, "longitude": 83.9}, headers=provider_headers
        )

        response = client.get(f"/jobs/{job['id']}/route", headers=provider_headers)

        assert response.status_code == 400

    def test_requires_caller_location(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_job(client, client_headers, latitude=27.7, longitude=85.3).json()

        response = client.get(f"/jobs/{job['id']}/route", headers=provider_headers)

        assert response.status_code == 400

    def test_zero_distance_for_same_coordinates(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_job(client, client_headers, latitude=27.7172, longitude=85.3240).json()
        client.put(
            "/users/me/location", json={"latitude": 27.7172, "longitude": 85.3240}, headers=provider_headers
        )

        response = client.get(f"/jobs/{job['id']}/route", headers=provider_headers)

        assert response.json()["distance_km"] == 0.0
