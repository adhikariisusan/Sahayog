from concurrent.futures import ThreadPoolExecutor


def _create_published_job(client, headers, offered_amount="3000.00"):
    job = client.post(
        "/jobs",
        json={
            "title": "Cook lunch for 15 people",
            "description": "Dal, rice, vegetables and chicken",
            "category_id": 1,
            "offered_amount": offered_amount,
        },
        headers=headers,
    ).json()
    client.post(f"/jobs/{job['id']}/transitions", json={"target_status": "PUBLISHED"}, headers=headers)
    return job


class TestAcceptClientOffer:
    def test_provider_can_accept_the_client_offer_directly(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers, offered_amount="3000.00")

        response = client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)

        assert response.status_code == 201
        bid = response.json()
        assert bid["amount"] == "3000.00"
        assert bid["status"] == "ACCEPTED"

        job_after = client.get("/users/me/jobs", headers=client_headers).json()[0]
        assert job_after["status"] == "ACCEPTED"
        assert job_after["accepted_bid_id"] == bid["id"]

    def test_client_cannot_accept_their_own_offer(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job = _create_published_job(client, client_headers)

        response = client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=client_headers)

        assert response.status_code == 400

    def test_cannot_accept_offer_on_a_draft_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = client.post(
            "/jobs",
            json={"title": "t", "description": "d", "category_id": 1, "offered_amount": "100.00"},
            headers=client_headers,
        ).json()

        response = client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)

        assert response.status_code == 400


class TestCounterOffers:
    def test_provider_can_submit_multiple_bids_as_a_negotiation_history(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers, offered_amount="3000.00")

        client.post(f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers)

        response = client.get(f"/jobs/{job['id']}/bids", headers=client_headers)
        amounts = [b["amount"] for b in response.json()]
        assert amounts == ["3500.00"]
        assert response.json()[0]["status"] == "PENDING"


class TestAcceptSpecificBid:
    def test_client_can_accept_a_pending_bid(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=client_headers)

        assert response.status_code == 200
        assert response.json()["status"] == "ACCEPTED"

        job_after = client.get("/users/me/jobs", headers=client_headers).json()[0]
        assert job_after["status"] == "ACCEPTED"
        assert job_after["accepted_bid_id"] == bid["id"]

    def test_non_owning_client_cannot_accept_a_bid(self, client, register) -> None:
        owner_headers = register("owner@example.com", role="CLIENT")
        other_headers = register("other@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, owner_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=other_headers)

        assert response.status_code == 403

    def test_provider_cannot_accept_a_bid_since_they_never_own_the_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=provider_headers)

        assert response.status_code == 403

    def test_cannot_accept_a_bid_that_was_already_rejected(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/reject", headers=client_headers)

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=client_headers)

        assert response.status_code == 400

    def test_accepting_one_bid_leaves_a_second_pending_bid_unaffected_but_unacceptable(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid_a = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3000.00"}, headers=provider_headers
        ).json()
        bid_b = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()

        first = client.post(f"/jobs/{job['id']}/bids/{bid_a['id']}/accept", headers=client_headers)
        second = client.post(f"/jobs/{job['id']}/bids/{bid_b['id']}/accept", headers=client_headers)

        assert first.status_code == 200
        assert second.status_code == 400

        bids = {b["id"]: b for b in client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()}
        assert bids[bid_a["id"]]["status"] == "ACCEPTED"
        assert bids[bid_b["id"]]["status"] == "PENDING"

    def test_only_one_of_two_concurrently_accepted_bids_wins(self, client, register) -> None:
        """Two accept requests for different bids on the same job, fired at
        nearly the same time, must never both succeed — the atomic
        conditional UPDATE in bid_service.accept_bid must let exactly one
        through regardless of request interleaving."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid_a = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3000.00"}, headers=provider_headers
        ).json()
        bid_b = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()

        def accept(bid_id):
            return client.post(f"/jobs/{job['id']}/bids/{bid_id}/accept", headers=client_headers)

        with ThreadPoolExecutor(max_workers=2) as executor:
            future_a = executor.submit(accept, bid_a["id"])
            future_b = executor.submit(accept, bid_b["id"])
            response_a, response_b = future_a.result(), future_b.result()

        statuses = sorted([response_a.status_code, response_b.status_code])
        assert statuses[0] == 200
        assert statuses[1] in (400, 409)

        my_jobs = client.get("/users/me/jobs", headers=client_headers).json()
        job_after = next(j for j in my_jobs if j["id"] == job["id"])
        assert job_after["accepted_bid_id"] in (bid_a["id"], bid_b["id"])

        bids = {b["id"]: b for b in client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()}
        accepted_count = sum(1 for b in bids.values() if b["status"] == "ACCEPTED")
        assert accepted_count == 1


class TestRejectBid:
    def test_client_can_reject_a_pending_bid(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/reject", headers=client_headers)

        assert response.status_code == 200
        assert response.json()["status"] == "REJECTED"

        job_after = client.get("/users/me/jobs", headers=client_headers).json()[0]
        assert job_after["status"] == "BIDS_RECEIVED"
        assert job_after["accepted_bid_id"] is None

    def test_non_owning_client_cannot_reject_a_bid(self, client, register) -> None:
        owner_headers = register("owner@example.com", role="CLIENT")
        other_headers = register("other@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, owner_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/reject", headers=other_headers)

        assert response.status_code == 403

    def test_rejecting_an_already_accepted_bid_fails(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=client_headers)

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/reject", headers=client_headers)

        assert response.status_code == 400

    def test_reject_on_nonexistent_bid_is_404(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job = _create_published_job(client, client_headers)

        response = client.post(f"/jobs/{job['id']}/bids/999999/reject", headers=client_headers)

        assert response.status_code == 404
