"""The client's one-time 1-5 star rating of the provider, once a job is
CLOSED, and the resulting cached rating showing up wherever a provider is
serialized (ParticipantRead.rating_avg/rating_count)."""


def _closed_job(client, client_headers, provider_headers, amount="1000.00"):
    job = client.post(
        "/jobs",
        json={
            "title": "Fix leaking sink",
            "description": "Kitchen tap",
            "category_id": 1,
            "offered_amount": amount,
        },
        headers=client_headers,
    ).json()
    client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
    client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
    client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
    client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)
    client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)
    return job


class TestRateProvider:
    def test_client_rates_the_provider(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _closed_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/ratings", json={"stars": 5}, headers=client_headers)

        assert response.status_code == 201
        assert response.json()["stars"] == 5
        assert response.json()["job_id"] == job["id"]

    def test_rating_is_rejected_before_closed(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = client.post(
            "/jobs",
            json={"title": "Fix tap", "description": "d", "category_id": 1, "offered_amount": "1000.00"},
            headers=client_headers,
        ).json()
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)

        response = client.post(f"/jobs/{job['id']}/ratings", json={"stars": 5}, headers=client_headers)

        assert response.status_code == 400

    def test_provider_cannot_rate_their_own_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _closed_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/ratings", json={"stars": 5}, headers=provider_headers)

        assert response.status_code == 403

    def test_a_job_cannot_be_rated_twice(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _closed_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/ratings", json={"stars": 4}, headers=client_headers)

        response = client.post(f"/jobs/{job['id']}/ratings", json={"stars": 1}, headers=client_headers)

        assert response.status_code == 400

    def test_stars_out_of_range_is_rejected(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _closed_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/ratings", json={"stars": 6}, headers=client_headers)

        assert response.status_code == 422

    def test_job_read_reflects_the_rating(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _closed_job(client, client_headers, provider_headers)
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["rating_stars"] is None

        client.post(f"/jobs/{job['id']}/ratings", json={"stars": 3}, headers=client_headers)

        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["rating_stars"] == 3

    def test_providers_rating_average_shows_up_on_the_bid(self, client, register) -> None:
        client_headers = register("client1@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        first_job = _closed_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{first_job['id']}/ratings", json={"stars": 4}, headers=client_headers)

        client_headers_2 = register("client2@example.com", role="CLIENT")
        second_job = _closed_job(client, client_headers_2, provider_headers)
        client.post(f"/jobs/{second_job['id']}/ratings", json={"stars": 2}, headers=client_headers_2)

        third_job = client.post(
            "/jobs",
            json={"title": "Paint room", "description": "d", "category_id": 1, "offered_amount": "500.00"},
            headers=client_headers_2,
        ).json()
        client.post(f"/jobs/{third_job['id']}/bids", json={"amount": "500.00"}, headers=provider_headers)
        bids = client.get(f"/jobs/{third_job['id']}/bids", headers=client_headers_2).json()

        assert bids[0]["provider"]["rating_avg"] == 3.0
        assert bids[0]["provider"]["rating_count"] == 2


class TestJobsCompletedCount:
    def test_incremented_once_the_job_closes(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = client.post(
            "/jobs",
            json={"title": "Fix tap", "description": "d", "category_id": 1, "offered_amount": "1000.00"},
            headers=client_headers,
        ).json()
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        bids = client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()
        assert bids[0]["provider"]["jobs_completed_count"] == 0

        client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        bids = client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()
        assert bids[0]["provider"]["jobs_completed_count"] == 1

    def test_incremented_by_an_admin_forcing_a_dispute_closed(self, client, register, db_session) -> None:
        from sqlalchemy import text

        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        admin_headers = register("admin@example.com", role="CLIENT")
        db_session.execute(
            text("UPDATE users SET is_admin = true WHERE email = :email"),
            {"email": "admin@example.com"},
        )
        db_session.commit()

        job = client.post(
            "/jobs",
            json={"title": "Fix tap", "description": "d", "category_id": 1, "offered_amount": "1000.00"},
            headers=client_headers,
        ).json()
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/disputes", headers=client_headers)

        client.post(
            f"/jobs/{job['id']}/disputes/resolve",
            json={"outcome": "CLOSE", "note": "Verified with both parties."},
            headers=admin_headers,
        )

        bids = client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()
        assert bids[0]["provider"]["jobs_completed_count"] == 1
