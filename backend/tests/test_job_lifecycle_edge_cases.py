"""Everything that can go wrong when two things happen at once, when a
button is tapped twice, or when a screen is acting on a stale picture of a
job. All of it must be settled by the server."""

from concurrent.futures import ThreadPoolExecutor

from sqlalchemy import text


def _post(client, headers, title="Cook lunch", amount="1000.00"):
    return client.post(
        "/jobs",
        json={"title": title, "description": "d", "category_id": 1, "offered_amount": amount},
        headers=headers,
    ).json()


class TestOnlyOneProviderCanTakeAJob:
    def test_two_providers_racing_to_accept_leaves_exactly_one_winner(
        self, client, register, pg_engine
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("a@example.com", role="PROVIDER")
        provider_b = register("b@example.com", role="PROVIDER")
        job = _post(client, client_headers)

        def take(headers):
            return client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=headers)

        with ThreadPoolExecutor(max_workers=2) as executor:
            responses = [
                f.result()
                for f in [executor.submit(take, provider_a), executor.submit(take, provider_b)]
            ]

        codes = sorted(r.status_code for r in responses)
        assert codes == [201, 409]

        with pg_engine.begin() as conn:
            accepted = conn.execute(
                text("SELECT count(*) FROM bids WHERE job_id = :job_id AND status = 'ACCEPTED'"),
                {"job_id": job["id"]},
            ).scalar_one()
            conversations = conn.execute(
                text("SELECT count(*) FROM conversations WHERE job_id = :job_id"),
                {"job_id": job["id"]},
            ).scalar_one()
        assert accepted == 1
        assert conversations == 1

    def test_the_same_provider_tapping_accept_repeatedly_is_hired_once(
        self, client, register, pg_engine
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)

        def take():
            return client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)

        with ThreadPoolExecutor(max_workers=5) as executor:
            responses = [f.result() for f in [executor.submit(take) for _ in range(5)]]

        assert all(r.status_code in (200, 201) for r in responses)
        assert len({r.json()["id"] for r in responses}) == 1

        with pg_engine.begin() as conn:
            bids = conn.execute(
                text("SELECT count(*) FROM bids WHERE job_id = :job_id"), {"job_id": job["id"]}
            ).scalar_one()
            conversations = conn.execute(
                text("SELECT count(*) FROM conversations WHERE job_id = :job_id"),
                {"job_id": job["id"]},
            ).scalar_one()
        # One offer, one acceptance, one conversation — however many taps.
        assert bids == 1
        assert conversations == 1

    def test_a_second_provider_cannot_take_a_job_that_is_already_gone(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("a@example.com", role="PROVIDER")
        provider_b = register("b@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_a)

        response = client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_b)

        assert response.status_code == 409
        assert response.json()["detail"] == "This job has already been taken"

    def test_a_client_cannot_hire_a_second_provider_for_the_same_job(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("a@example.com", role="PROVIDER")
        provider_b = register("b@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        bid_a = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=provider_a
        ).json()
        bid_b = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "950.00"}, headers=provider_b
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid_a['id']}/accept", headers=client_headers)

        second = client.post(f"/jobs/{job['id']}/bids/{bid_b['id']}/accept", headers=client_headers)

        assert second.status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["accepted_bid_id"] == bid_a["id"]

    def test_a_provider_taking_the_asking_price_retires_their_own_counter_offer(
        self, client, register
    ) -> None:
        """Otherwise they would be asking two prices at once, and the client's
        screen would show an open negotiation on a settled job."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers, amount="1000.00")
        counter = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers
        ).json()

        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)

        offers = {b["id"]: b for b in client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()}
        assert offers[counter["id"]]["status"] == "SUPERSEDED"
        assert sum(1 for b in offers.values() if b["status"] == "ACCEPTED") == 1
        # And the agreed price is the one that was actually accepted.
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["agreed_amount"] == "1000.00"


class TestStaleScreensCannotAct:
    def test_accepting_an_offer_on_a_job_that_was_already_taken_fails(
        self, client, register
    ) -> None:
        """The client's Offers list was rendered before a provider took the
        job at the asking price. Tapping Accept on the stale row must fail."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("a@example.com", role="PROVIDER")
        provider_b = register("b@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        stale_bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=provider_a
        ).json()
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_b)

        response = client.post(
            f"/jobs/{job['id']}/bids/{stale_bid['id']}/accept", headers=client_headers
        )

        assert response.status_code == 400

    def test_starting_work_that_is_already_started_is_a_no_op(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)

        response = client.post(f"/jobs/{job['id']}/start", headers=provider_headers)

        assert response.status_code == 200
        started = [
            n for n in client.get("/notifications", headers=client_headers).json()
            if n["type"] == "JOB_STARTED"
        ]
        # One notification, not one per tap.
        assert len(started) == 1

    def test_a_completed_job_cannot_go_back_to_in_progress(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        assert client.post(f"/jobs/{job['id']}/start", headers=provider_headers).status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "COMPLETED"

    def test_work_cannot_be_completed_before_it_is_started(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)

        assert client.post(f"/jobs/{job['id']}/complete", headers=provider_headers).status_code == 400

    def test_a_closed_job_refuses_every_action_including_repeats(self, client, register) -> None:
        """Idempotency is only ever against the state an action produces. A
        job that is over must not quietly accept "mark the work finished"
        again just because it once passed through COMPLETED."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)

        assert client.post(f"/jobs/{job['id']}/start", headers=provider_headers).status_code == 400
        assert client.post(f"/jobs/{job['id']}/complete", headers=provider_headers).status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "CLOSED"

    def test_a_provider_who_lost_can_still_see_what_became_of_the_job(
        self, client, register
    ) -> None:
        """Their own bidding history is theirs to read — but only their own
        offers on it, never a competitor's price."""
        client_headers = register("client@example.com", role="CLIENT")
        winner = register("winner@example.com", role="PROVIDER")
        loser = register("loser@example.com", role="PROVIDER")
        stranger = register("stranger@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=loser)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=winner)

        seen = client.get(f"/jobs/{job['id']}", headers=loser)
        assert seen.status_code == 200
        offers = client.get(f"/jobs/{job['id']}/bids", headers=loser).json()
        assert [b["amount"] for b in offers] == ["900.00"]

        # Somebody with no involvement at all still gets nothing.
        assert client.get(f"/jobs/{job['id']}", headers=stranger).status_code == 403

    def test_a_provider_who_lost_cannot_drive_the_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        winner = register("winner@example.com", role="PROVIDER")
        loser = register("loser@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=loser)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=winner)

        for action in ("start", "complete", "payments/confirm"):
            assert client.post(f"/jobs/{job['id']}/{action}", headers=loser).status_code == 403


class TestNoOfferAfterTheJobIsGone:
    def test_an_accepted_job_takes_no_new_offers(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        taker = register("taker@example.com", role="PROVIDER")
        latecomer = register("late@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=taker)

        response = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "500.00"}, headers=latecomer
        )

        assert response.status_code == 400
        assert "no longer open" in response.json()["detail"]

    def test_declining_an_offer_leaves_the_job_open_for_the_others(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("a@example.com", role="PROVIDER")
        provider_b = register("b@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        bid_a = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=provider_a
        ).json()
        bid_b = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "950.00"}, headers=provider_b
        ).json()

        client.post(f"/jobs/{job['id']}/bids/{bid_a['id']}/reject", headers=client_headers)
        accepted = client.post(f"/jobs/{job['id']}/bids/{bid_b['id']}/accept", headers=client_headers)

        assert accepted.status_code == 200
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["agreed_amount"] == "950.00"

    def test_declining_twice_is_a_no_op(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=provider_headers
        ).json()

        first = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/reject", headers=client_headers)
        second = client.post(f"/jobs/{job['id']}/bids/{bid['id']}/reject", headers=client_headers)

        assert first.status_code == second.status_code == 200
        declined = [
            n for n in client.get("/notifications", headers=provider_headers).json()
            if n["type"] == "OFFER_REJECTED"
        ]
        assert len(declined) == 1

    def test_a_provider_can_offer_again_after_being_declined(self, client, register) -> None:
        """Declining one price is not a ban — the negotiation can continue."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/reject", headers=client_headers)

        again = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "850.00"}, headers=provider_headers
        )

        assert again.status_code == 201
        offers = {b["id"]: b["status"] for b in
                  client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()}
        assert offers[bid["id"]] == "REJECTED"
        assert sum(1 for s in offers.values() if s == "PENDING") == 1
