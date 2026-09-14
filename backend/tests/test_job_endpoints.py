def _create_job(client, headers, title="Fix leaking sink", description="Kitchen tap", publish=True):
    return client.post(
        "/jobs",
        json={
            "title": title,
            "description": description,
            "category_id": 1,
            "offered_amount": "1000.00",
            "publish": publish,
        },
        headers=headers,
    )


class TestCreateJob:
    def test_creating_a_job_publishes_it_in_the_same_request(self, client, register) -> None:
        """Creating and publishing used to be two calls, so a failure between
        them stranded a request the client had already confirmed as an
        invisible draft with no way back to it."""
        headers = register("client@example.com", role="CLIENT")

        response = _create_job(client, headers)

        assert response.status_code == 201
        body = response.json()
        assert body["title"] == "Fix leaking sink"
        assert body["status"] == "PUBLISHED"
        assert body["agreed_amount"] is None

    def test_a_job_can_still_be_held_back_as_a_draft(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = _create_job(client, headers, publish=False)

        assert response.json()["status"] == "DRAFT"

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

        response = client.post(
            f"/jobs/{job_id}/bids", json={"amount": "150.00"}, headers=provider_headers
        )

        assert response.status_code == 201
        assert response.json()["amount"] == "150.00"

        job = client.get(f"/jobs/{job_id}", headers=client_headers).json()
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
        assert response.json()["detail"] == "You cannot make an offer on your own job"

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
        job_id = _create_job(client, client_headers, publish=False).json()["id"]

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
        job_id = _create_job(client, headers, publish=False).json()["id"]

        response = client.post(f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=headers)

        assert response.status_code == 200
        assert response.json()["status"] == "PUBLISHED"

    def test_non_owning_client_cannot_transition_the_job(self, client, register) -> None:
        owner_headers = register("owner@example.com", role="CLIENT")
        other_headers = register("other@example.com", role="CLIENT")
        job_id = _create_job(client, owner_headers, publish=False).json()["id"]

        response = client.post(
            f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=other_headers
        )

        assert response.status_code == 403

    def test_non_owning_bidder_cannot_transition_a_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]

        response = client.post(
            f"/jobs/{job_id}/transitions", json={"target_status": "IN_PROGRESS"}, headers=provider_headers
        )

        assert response.status_code == 403

    def test_publishing_an_already_published_job_is_idempotent(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job_id = _create_job(client, headers).json()["id"]

        response = client.post(
            f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=headers
        )

        assert response.status_code == 200
        assert response.json()["status"] == "PUBLISHED"

    def test_a_client_cannot_declare_their_own_job_accepted(self, client, register) -> None:
        """The hole this closes: /transitions used to accept any edge the
        state machine allowed, so a client could mark their own job ACCEPTED
        with no accepted offer, no provider and no conversation behind it.
        Publishing is now the only status a client sets directly."""
        headers = register("client@example.com", role="CLIENT")
        job_id = _create_job(client, headers).json()["id"]

        for target in ("BIDS_RECEIVED", "ACCEPTED", "IN_PROGRESS", "COMPLETED", "CLOSED"):
            response = client.post(
                f"/jobs/{job_id}/transitions", json={"target_status": target}, headers=headers
            )
            assert response.status_code == 400, target

        after = client.get(f"/jobs/{job_id}", headers=headers).json()
        assert after["status"] == "PUBLISHED"
        assert after["accepted_bid_id"] is None

    def test_illegal_transition_is_rejected_with_400(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job_id = _create_job(client, headers, publish=False).json()["id"]

        response = client.post(f"/jobs/{job_id}/transitions", json={"target_status": "COMPLETED"}, headers=headers)

        assert response.status_code == 400

    def test_transitioning_nonexistent_job_is_404(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.post("/jobs/999999/transitions", json={"target_status": "PUBLISHED"}, headers=headers)

        assert response.status_code == 404

    def test_full_lifecycle_through_the_real_actions(self, client, register) -> None:
        """Post -> counter-offer -> client accepts -> start -> work complete
        -> payment confirmed -> closed. Each step is driven by the party who
        legitimately causes it, which is the only way any of them happen."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]

        bid = client.post(
            f"/jobs/{job_id}/bids", json={"amount": "1200.00", "note": "Parts cost more"},
            headers=provider_headers,
        ).json()
        assert client.get(f"/jobs/{job_id}", headers=client_headers).json()["status"] == "BIDS_RECEIVED"

        client.post(f"/jobs/{job_id}/bids/{bid['id']}/accept", headers=client_headers)
        assert client.get(f"/jobs/{job_id}", headers=client_headers).json()["agreed_amount"] == "1200.00"

        for action, expected in (
            ("start", "IN_PROGRESS"),
            ("complete", "COMPLETED"),
        ):
            response = client.post(f"/jobs/{job_id}/{action}", headers=provider_headers)
            assert response.status_code == 200
            assert response.json()["status"] == expected

        # Marking the work complete is NOT the end — both sides still have
        # to confirm their half of the Dual-Handshake settlement.
        payment = client.post(f"/jobs/{job_id}/payments/confirm", headers=provider_headers)
        assert payment.status_code == 201
        assert payment.json()["amount"] == "1200.00"

        after_provider_only = client.get(f"/jobs/{job_id}", headers=client_headers).json()
        assert after_provider_only["status"] == "COMPLETED"
        assert after_provider_only["payment_received_confirmed"] is True
        assert after_provider_only["job_done_confirmed"] is False

        client.post(f"/jobs/{job_id}/payments/confirm-job-done", headers=client_headers)

        final = client.get(f"/jobs/{job_id}", headers=client_headers).json()
        assert final["status"] == "CLOSED"
        assert final["job_done_confirmed"] is True
        assert final["payment_received_confirmed"] is True
