from concurrent.futures import ThreadPoolExecutor


def _create_accepted_job(client, client_headers, provider_headers, offered_amount="1000.00"):
    """Client creates+publishes a job, provider accepts the offer directly
    — leaves the job in ACCEPTED with `provider_headers` as the winner."""
    job = client.post(
        "/jobs",
        json={"title": "Fix leaking sink", "description": "Kitchen tap", "category_id": 1, "offered_amount": offered_amount},
        headers=client_headers,
    ).json()
    client.post(f"/jobs/{job['id']}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers)
    client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
    return job


class TestStartWork:
    def test_accepted_provider_can_start_work(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/start", headers=provider_headers)

        assert response.status_code == 200
        assert response.json()["status"] == "IN_PROGRESS"

    def test_client_cannot_start_work(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/start", headers=client_headers)

        assert response.status_code == 403

    def test_unrelated_provider_cannot_start_work(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        other_provider_headers = register("other_provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/start", headers=other_provider_headers)

        assert response.status_code == 403

    def test_cannot_start_a_job_that_was_never_accepted(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = client.post(
            "/jobs",
            json={"title": "t", "description": "d", "category_id": 1, "offered_amount": "100.00"},
            headers=client_headers,
        ).json()

        response = client.post(f"/jobs/{job['id']}/start", headers=provider_headers)

        assert response.status_code == 403


class TestCompleteWork:
    def test_accepted_provider_can_complete_work_and_earns_coins(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)

        response = client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        assert response.status_code == 200
        assert response.json()["status"] == "COMPLETED"

        wallet = client.get("/wallet", headers=provider_headers)
        assert wallet.json()["balance"] == 10

    def test_client_cannot_complete_work(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)

        response = client.post(f"/jobs/{job['id']}/complete", headers=client_headers)

        assert response.status_code == 403

    def test_cannot_complete_before_starting(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        assert response.status_code == 400

    def test_completing_twice_awards_coins_only_once(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        # Repeating the action the provider already completed returns the
        # same job rather than an error they can do nothing about — but it
        # must not pay out twice.
        second = client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
        assert second.status_code == 200
        assert second.json()["status"] == "COMPLETED"

        wallet = client.get("/wallet", headers=provider_headers)
        assert wallet.json()["balance"] == 10

    def test_concurrent_completion_calls_award_coins_only_once(self, client, register) -> None:
        """The genuine race this guards against: two "complete this job"
        requests that both read IN_PROGRESS before either commits. The
        partial unique index on coin_transactions is what actually
        prevents double-crediting here, not the state machine (which only
        blocks a *second, later* call once the job is already COMPLETED).
        """
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)

        def complete():
            return client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        with ThreadPoolExecutor(max_workers=2) as executor:
            future_a = executor.submit(complete)
            future_b = executor.submit(complete)
            response_a, response_b = future_a.result(), future_b.result()

        assert 200 in (response_a.status_code, response_b.status_code)

        wallet = client.get("/wallet", headers=provider_headers)
        assert wallet.json()["balance"] == 10

        transactions = client.get("/wallet/transactions", headers=provider_headers).json()
        job_completed_transactions = [t for t in transactions if t["type"] == "JOB_COMPLETED"]
        assert len(job_completed_transactions) == 1
