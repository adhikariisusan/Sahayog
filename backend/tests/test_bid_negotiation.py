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
            json={
                "title": "t",
                "description": "d",
                "category_id": 1,
                "offered_amount": "100.00",
                # Explicitly held back as a draft: POST /jobs publishes by
                # default so a request a client confirmed can't be stranded
                # invisible by a failure between two separate calls.
                "publish": False,
            },
            headers=client_headers,
        ).json()
        assert job["status"] == "DRAFT"

        response = client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)

        assert response.status_code == 400


class TestCounterOffers:
    def test_a_counter_offer_does_not_accept_anything(self, client, register) -> None:
        """The bug this guards: a counter-offer is a proposal. It must leave
        the job open, leave the agreed price unset, and create no
        conversation — nothing is settled until someone explicitly agrees."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers, offered_amount="1000.00")

        client.post(f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers)

        after = client.get(f"/jobs/{job['id']}", headers=client_headers).json()
        assert after["status"] == "BIDS_RECEIVED"
        assert after["accepted_bid_id"] is None
        assert after["agreed_amount"] is None
        assert client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).status_code == 404

        offers = client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()
        assert [b["amount"] for b in offers] == ["800.00"]
        assert offers[0]["status"] == "PENDING"

    def test_counter_offer_carries_a_note_the_client_can_read(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers, offered_amount="1500.00")

        created = client.post(
            f"/jobs/{job['id']}/bids",
            json={"amount": "2000.00", "note": "Extra plumbing work is required."},
            headers=provider_headers,
        )
        assert created.status_code == 201
        assert created.json()["note"] == "Extra plumbing work is required."

        offers = client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()
        assert offers[0]["note"] == "Extra plumbing work is required."
        # And it reaches the client in the notification, not only in a list
        # they might never open.
        bodies = [n["body"] for n in client.get("/notifications", headers=client_headers).json()]
        assert any("Extra plumbing work is required." in body for body in bodies)

    def test_resubmitting_the_identical_offer_is_a_no_op(self, client, register) -> None:
        """A double tap, or a retry after a timeout swallowed the response,
        must not turn one offer into two."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers, offered_amount="3000.00")

        first = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00", "note": "Bigger load"},
            headers=provider_headers,
        )
        second = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00", "note": "Bigger load"},
            headers=provider_headers,
        )

        assert first.status_code == 201
        assert second.status_code == 200
        assert second.json()["id"] == first.json()["id"]

        offers = client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()
        assert len(offers) == 1
        # One offer, one notification — not two of each.
        received = [
            n for n in client.get("/notifications", headers=client_headers).json()
            if n["type"] in ("OFFER_RECEIVED", "COUNTER_OFFER_RECEIVED")
        ]
        assert len(received) == 1

    def test_revising_an_offer_supersedes_the_previous_one(self, client, register) -> None:
        """A provider may change their mind, but never hold two live offers
        on the same job — that is what let one provider flood a client with
        duplicate competing requests."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers, offered_amount="3000.00")

        first = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()
        second = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3200.00"}, headers=provider_headers
        ).json()

        offers = {b["id"]: b["status"] for b in
                  client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()}
        assert offers[first["id"]] == "SUPERSEDED"
        assert offers[second["id"]] == "PENDING"
        assert sum(1 for status in offers.values() if status == "PENDING") == 1

    def test_a_superseded_offer_can_no_longer_be_accepted(self, client, register) -> None:
        """The client's screen may still be showing the old price. Acting on
        it must fail server-side rather than binding anyone to a number the
        provider has withdrawn."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers, offered_amount="3000.00")
        stale = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "4000.00"}, headers=provider_headers)

        response = client.post(f"/jobs/{job['id']}/bids/{stale['id']}/accept", headers=client_headers)

        assert response.status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["agreed_amount"] is None

    def test_repeated_concurrent_counter_offers_create_only_one_live_offer(
        self, client, register
    ) -> None:
        """Six simultaneous submissions — the shape of a jammed button on a
        slow connection. The partial unique index is what makes this safe,
        so at most one survives as live regardless of interleaving."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers, offered_amount="3000.00")

        def submit(amount):
            return client.post(
                f"/jobs/{job['id']}/bids", json={"amount": amount}, headers=provider_headers
            )

        with ThreadPoolExecutor(max_workers=6) as executor:
            futures = [executor.submit(submit, f"{3100 + i * 10}.00") for i in range(6)]
            responses = [f.result() for f in futures]

        assert any(r.status_code in (200, 201) for r in responses)
        assert all(r.status_code in (200, 201, 409) for r in responses)

        offers = client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()
        assert sum(1 for b in offers if b["status"] == "PENDING") == 1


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

    def test_accepting_one_providers_offer_settles_the_competing_one(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("a@example.com", role="PROVIDER")
        provider_b = register("b@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid_a = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3000.00"}, headers=provider_a
        ).json()
        bid_b = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_b
        ).json()

        first = client.post(f"/jobs/{job['id']}/bids/{bid_a['id']}/accept", headers=client_headers)
        second = client.post(f"/jobs/{job['id']}/bids/{bid_b['id']}/accept", headers=client_headers)

        assert first.status_code == 200
        assert second.status_code == 400

        bids = {b["id"]: b for b in client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()}
        assert bids[bid_a["id"]]["status"] == "ACCEPTED"
        assert bids[bid_b["id"]]["status"] == "REJECTED"

    def test_only_one_of_two_concurrently_accepted_bids_wins(self, client, register) -> None:
        """Two accept requests for different bids on the same job, fired at
        nearly the same time, must never both succeed — the atomic
        conditional UPDATE in bid_service.accept_bid must let exactly one
        through regardless of request interleaving."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("a@example.com", role="PROVIDER")
        provider_b = register("b@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid_a = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3000.00"}, headers=provider_a
        ).json()
        bid_b = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_b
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


class TestWithdrawBid:
    def test_provider_can_withdraw_their_own_pending_bid(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/withdraw", headers=provider_headers)

        assert response.status_code == 200
        assert response.json()["status"] == "WITHDRAWN"

        job_after = client.get("/users/me/jobs", headers=client_headers).json()[0]
        assert job_after["status"] == "BIDS_RECEIVED"
        assert job_after["accepted_bid_id"] is None

    def test_withdrawing_lets_the_provider_submit_a_fresh_offer(self, client, register) -> None:
        """The point of WITHDRAWN vs. SUPERSEDED: unlike a revised offer,
        withdrawing leaves nothing live, so the provider can come back with
        a brand new offer afterwards without hitting the one-pending-offer
        constraint."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/withdraw", headers=provider_headers)

        response = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3600.00"}, headers=provider_headers
        )

        assert response.status_code == 201
        assert response.json()["status"] == "PENDING"

    def test_withdrawing_notifies_the_client(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()

        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/withdraw", headers=provider_headers)

        notifications = client.get("/notifications", headers=client_headers).json()
        assert any(n["type"] == "OFFER_WITHDRAWN" for n in notifications)

    def test_withdrawing_is_idempotent(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/withdraw", headers=provider_headers)

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/withdraw", headers=provider_headers)

        assert response.status_code == 200
        assert response.json()["status"] == "WITHDRAWN"

    def test_a_different_provider_cannot_withdraw_someone_elses_bid(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        owner_provider = register("owner@example.com", role="PROVIDER")
        other_provider = register("other@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=owner_provider
        ).json()

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/withdraw", headers=other_provider)

        assert response.status_code == 403

    def test_the_client_cannot_withdraw_a_providers_bid(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/withdraw", headers=client_headers)

        assert response.status_code == 403

    def test_withdrawing_an_already_accepted_bid_fails(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "3500.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=client_headers)

        response = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/withdraw", headers=provider_headers)

        assert response.status_code == 400

    def test_withdraw_on_nonexistent_bid_is_404(self, client, register) -> None:
        provider_headers = register("provider@example.com", role="PROVIDER")
        client_headers = register("client@example.com", role="CLIENT")
        job = _create_published_job(client, client_headers)

        response = client.post(f"/jobs/{job['id']}/bids/999999/withdraw", headers=provider_headers)

        assert response.status_code == 404
