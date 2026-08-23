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


class TestCreateJob:
    def test_client_can_create_a_job_defaulting_to_draft(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = _create_job(client, headers)

        assert response.status_code == 201
        body = response.json()
        assert body["title"] == "Fix leaking sink"
        assert body["status"] == "DRAFT"

    def test_a_provider_role_account_can_also_create_a_job(self, client, register) -> None:
        headers = register("provider@example.com", role="PROVIDER")

        response = _create_job(client, headers)

        assert response.status_code == 201

    def test_unauthenticated_cannot_create_a_job(self, client) -> None:
        response = client.post("/jobs", json={"title": "t", "description": "d"})

        assert response.status_code == 401


class TestCreateBid:
    def test_provider_can_bid_on_a_published_job_and_it_moves_to_bids_received(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")

        job_id = _create_job(client, client_headers).json()["id"]
        client.post(
            f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers
        )

        response = client.post(
            f"/jobs/{job_id}/bids", json={"amount": "150.00"}, headers=provider_headers
        )

        assert response.status_code == 201
        assert response.json()["amount"] == "150.00"

        job_response = client.get("/jobs", headers=client_headers)
        job = next(j for j in job_response.json() if j["id"] == job_id)
        assert job["status"] == "BIDS_RECEIVED"

    def test_second_bid_on_bids_received_job_succeeds_without_retransitioning(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")

        job_id = _create_job(client, client_headers).json()["id"]
        client.post(
            f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers
        )
        client.post(f"/jobs/{job_id}/bids", json={"amount": "100.00"}, headers=provider_headers)

        response = client.post(
            f"/jobs/{job_id}/bids", json={"amount": "120.00"}, headers=provider_headers
        )

        assert response.status_code == 201

    def test_cannot_bid_on_your_own_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job_id = _create_job(client, client_headers).json()["id"]
        client.post(
            f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers
        )

        response = client.post(
            f"/jobs/{job_id}/bids", json={"amount": "100.00"}, headers=client_headers
        )

        assert response.status_code == 400
        assert response.json()["detail"] == "You cannot bid on your own job"

    def test_a_client_role_account_can_also_bid_on_someone_elses_job(self, client, register) -> None:
        owner_headers = register("owner2@example.com", role="CLIENT")
        bidder_headers = register("bidder@example.com", role="CLIENT")
        job_id = _create_job(client, owner_headers).json()["id"]
        client.post(
            f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=owner_headers
        )

        response = client.post(
            f"/jobs/{job_id}/bids", json={"amount": "100.00"}, headers=bidder_headers
        )

        assert response.status_code == 201

    def test_bid_on_draft_job_is_rejected(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]

        response = client.post(
            f"/jobs/{job_id}/bids", json={"amount": "100.00"}, headers=provider_headers
        )

        assert response.status_code == 400

    def test_bid_on_nonexistent_job_is_404(self, client, register) -> None:
        provider_headers = register("provider@example.com", role="PROVIDER")

        response = client.post("/jobs/999999/bids", json={"amount": "100.00"}, headers=provider_headers)

        assert response.status_code == 404

    def test_non_positive_bid_amount_is_rejected(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        client.post(
            f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers
        )

        response = client.post(f"/jobs/{job_id}/bids", json={"amount": "0"}, headers=provider_headers)

        assert response.status_code == 422


class TestTransitionJob:
    def test_owning_client_can_publish_a_draft_job(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job_id = _create_job(client, headers).json()["id"]

        response = client.post(f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=headers)

        assert response.status_code == 200
        assert response.json()["status"] == "PUBLISHED"

    def test_non_owning_client_cannot_transition_the_job(self, client, register) -> None:
        owner_headers = register("owner@example.com", role="CLIENT")
        other_headers = register("other@example.com", role="CLIENT")
        job_id = _create_job(client, owner_headers).json()["id"]

        response = client.post(
            f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=other_headers
        )

        assert response.status_code == 403

    def test_non_owning_bidder_cannot_transition_a_job_even_the_accepted_to_in_progress_edge(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        for target in ("PUBLISHED", "BIDS_RECEIVED", "ACCEPTED"):
            client.post(f"/jobs/{job_id}/transitions", json={"target_status": target}, headers=client_headers)

        response = client.post(
            f"/jobs/{job_id}/transitions", json={"target_status": "IN_PROGRESS"}, headers=provider_headers
        )

        assert response.status_code == 403

    def test_illegal_transition_is_rejected_with_400(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job_id = _create_job(client, headers).json()["id"]

        response = client.post(f"/jobs/{job_id}/transitions", json={"target_status": "COMPLETED"}, headers=headers)

        assert response.status_code == 400

    def test_transitioning_nonexistent_job_is_404(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.post("/jobs/999999/transitions", json={"target_status": "PUBLISHED"}, headers=headers)

        assert response.status_code == 404

    def test_full_lifecycle_through_the_api(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]

        client.post(f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers)
        client.post(f"/jobs/{job_id}/bids", json={"amount": "100.00"}, headers=provider_headers)

        for target in ("ACCEPTED", "IN_PROGRESS", "COMPLETED"):
            response = client.post(
                f"/jobs/{job_id}/transitions", json={"target_status": target}, headers=client_headers
            )
            assert response.status_code == 200
            assert response.json()["status"] == target
