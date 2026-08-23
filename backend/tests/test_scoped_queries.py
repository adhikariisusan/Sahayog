def _create_job(
    client,
    headers,
    title="Fix leaking sink",
    description="Kitchen tap",
    category="PLUMBING",
    asking_price="100.00",
):
    return client.post(
        "/jobs",
        json={
            "title": title,
            "description": description,
            "category": category,
            "asking_price": asking_price,
        },
        headers=headers,
    )


def test_created_job_includes_accepted_bid_id_defaulting_to_null(client, register) -> None:
    headers = register("client@example.com", role="CLIENT")

    job = _create_job(client, headers).json()

    assert job["accepted_bid_id"] is None
    assert job["category"] == "PLUMBING"
    assert job["asking_price"] == "100.00"


class TestListJobBids:
    def test_returns_bids_for_the_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        client.post(
            f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers
        )
        client.post(f"/jobs/{job_id}/bids", json={"amount": "100.00"}, headers=provider_headers)
        client.post(f"/jobs/{job_id}/bids", json={"amount": "120.00"}, headers=provider_headers)

        response = client.get(f"/jobs/{job_id}/bids", headers=client_headers)

        assert response.status_code == 200
        amounts = {bid["amount"] for bid in response.json()}
        assert amounts == {"100.00", "120.00"}

    def test_returns_empty_list_when_no_bids(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job_id = _create_job(client, headers).json()["id"]

        response = client.get(f"/jobs/{job_id}/bids", headers=headers)

        assert response.status_code == 200
        assert response.json() == []

    def test_only_returns_bids_for_the_requested_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_a_id = _create_job(client, client_headers, title="Job A").json()["id"]
        job_b_id = _create_job(client, client_headers, title="Job B").json()["id"]
        for job_id in (job_a_id, job_b_id):
            client.post(
                f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers
            )
        client.post(f"/jobs/{job_a_id}/bids", json={"amount": "100.00"}, headers=provider_headers)
        client.post(f"/jobs/{job_b_id}/bids", json={"amount": "200.00"}, headers=provider_headers)

        response = client.get(f"/jobs/{job_a_id}/bids", headers=client_headers)

        body = response.json()
        assert len(body) == 1
        assert body[0]["amount"] == "100.00"

    def test_404_for_nonexistent_job(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.get("/jobs/999999/bids", headers=headers)

        assert response.status_code == 404

    def test_requires_authentication(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job_id = _create_job(client, headers).json()["id"]

        response = client.get(f"/jobs/{job_id}/bids")

        assert response.status_code == 401


class TestListMyJobs:
    def test_client_sees_only_their_own_jobs(self, client, register) -> None:
        owner_headers = register("owner@example.com", role="CLIENT")
        other_headers = register("other@example.com", role="CLIENT")
        _create_job(client, owner_headers, title="Owner's job")
        _create_job(client, other_headers, title="Other's job")

        response = client.get("/users/me/jobs", headers=owner_headers)

        assert response.status_code == 200
        titles = [job["title"] for job in response.json()]
        assert titles == ["Owner's job"]

    def test_provider_sees_no_jobs(self, client, register) -> None:
        headers = register("provider@example.com", role="PROVIDER")

        response = client.get("/users/me/jobs", headers=headers)

        assert response.status_code == 200
        assert response.json() == []

    def test_requires_authentication(self, client) -> None:
        response = client.get("/users/me/jobs")

        assert response.status_code == 401
