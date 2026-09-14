"""The job feed must never be empty just because a provider hasn't picked a
category."""

from sqlalchemy import text


def _seed_category(pg_engine, name, slug):
    with pg_engine.begin() as conn:
        return conn.execute(
            text(
                "INSERT INTO categories (name, slug, is_active, sort_order) "
                "VALUES (:name, :slug, true, 0) RETURNING id"
            ),
            {"name": name, "slug": slug},
        ).scalar_one()


def _post(client, headers, title, category_id=1, amount="1000.00"):
    return client.post(
        "/jobs",
        json={
            "title": title,
            "description": "d",
            "category_id": category_id,
            "offered_amount": amount,
        },
        headers=headers,
    ).json()


class TestFeedDoesNotDependOnCategorySelection:
    def test_provider_with_no_services_still_sees_every_open_job(self, client, register) -> None:
        """The reported behaviour: no category selected meant no jobs at all.
        A provider's services rank the feed; they never gate it."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        _post(client, client_headers, "Cook lunch")

        assert client.get("/users/me/categories", headers=provider_headers).json() == []

        feed = client.get("/jobs", headers=provider_headers).json()
        assert [j["title"] for j in feed] == ["Cook lunch"]
        assert feed[0]["matches_my_services"] is False

    def test_registered_services_surface_matching_jobs_without_choosing_again(
        self, client, register, pg_engine
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        plumbing_id = _seed_category(pg_engine, "Plumbing", "plumbing")
        provider_headers = register("provider@example.com", role="PROVIDER")
        client.put(
            "/users/me/categories", json={"category_ids": [plumbing_id]}, headers=provider_headers
        )
        _post(client, client_headers, "Cook lunch", category_id=1)
        _post(client, client_headers, "Fix pipe", category_id=plumbing_id)

        # No category_id parameter at all — the server already knows.
        feed = client.get("/jobs", headers=provider_headers).json()

        assert [j["title"] for j in feed] == ["Fix pipe", "Cook lunch"]
        assert feed[0]["matches_my_services"] is True
        assert feed[1]["matches_my_services"] is False

    def test_services_chosen_at_registration_rank_the_first_feed(
        self, client, register, pg_engine
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        plumbing_id = _seed_category(pg_engine, "Plumbing", "plumbing")
        _post(client, client_headers, "Cook lunch", category_id=1)
        _post(client, client_headers, "Fix pipe", category_id=plumbing_id)

        token = client.post(
            "/register",
            json={
                "email": "newprovider@example.com",
                "full_name": "New Provider",
                "phone_number": "+9779800000001",
                "password": "s3cret-pass",
                "role": "PROVIDER",
                "category_ids": [plumbing_id],
            },
        ).json()["access_token"]
        headers = {"Authorization": f"Bearer {token}"}

        assert [c["id"] for c in client.get("/users/me/categories", headers=headers).json()] == [
            plumbing_id
        ]
        feed = client.get("/jobs", headers=headers).json()
        assert feed[0]["title"] == "Fix pipe"
        assert feed[0]["matches_my_services"] is True

    def test_the_feed_only_contains_jobs_that_can_still_be_taken(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        taker = register("taker@example.com", role="PROVIDER")
        browser = register("browser@example.com", role="PROVIDER")
        draft = client.post(
            "/jobs",
            json={
                "title": "Draft job",
                "description": "d",
                "category_id": 1,
                "offered_amount": "10.00",
                "publish": False,
            },
            headers=client_headers,
        ).json()
        taken = _post(client, client_headers, "Taken job")
        open_job = _post(client, client_headers, "Open job")
        client.post(f"/jobs/{taken['id']}/bids/accept-offer", headers=taker)

        titles = {j["title"] for j in client.get("/jobs", headers=browser).json()}

        assert titles == {"Open job"}
        assert draft["status"] == "DRAFT"
        assert open_job["status"] == "PUBLISHED"

    def test_a_provider_only_sees_their_own_offers_on_a_job(self, client, register) -> None:
        """A competitor's price is not theirs to read. This endpoint used to
        hand the full list to any authenticated caller."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("a@example.com", role="PROVIDER")
        provider_b = register("b@example.com", role="PROVIDER")
        job = _post(client, client_headers, "Cook lunch")
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=provider_a)
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_b)

        seen_by_a = client.get(f"/jobs/{job['id']}/bids", headers=provider_a).json()
        seen_by_client = client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()

        assert [b["amount"] for b in seen_by_a] == ["900.00"]
        assert sorted(b["amount"] for b in seen_by_client) == ["800.00", "900.00"]

    def test_a_settled_job_is_private_to_the_two_people_doing_it(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        outsider = register("outsider@example.com", role="PROVIDER")
        job = _post(client, client_headers, "Cook lunch")
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)

        assert client.get(f"/jobs/{job['id']}", headers=outsider).status_code == 403
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).status_code == 200
        assert client.get(f"/jobs/{job['id']}", headers=provider_headers).status_code == 200


class TestProviderEngagements:
    def test_engagements_report_the_stage_of_each_job_the_provider_acted_on(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        offered = _post(client, client_headers, "Offer sent job")
        hired = _post(client, client_headers, "Hired job")
        client.post(f"/jobs/{offered['id']}/bids", json={"amount": "900.00"}, headers=provider_headers)
        client.post(f"/jobs/{hired['id']}/bids/accept-offer", headers=provider_headers)

        stages = {
            row["job"]["title"]: row["stage"]
            for row in client.get("/users/me/engagements", headers=provider_headers).json()
        }

        assert stages == {"Offer sent job": "OFFER_SENT", "Hired job": "HIRED"}

    def test_a_revised_offer_appears_once_at_its_current_price(self, client, register) -> None:
        """Three revisions must not read as three jobs to take."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers, "Cook lunch")
        for amount in ("900.00", "950.00", "1100.00"):
            client.post(f"/jobs/{job['id']}/bids", json={"amount": amount}, headers=provider_headers)

        rows = client.get("/users/me/engagements", headers=provider_headers).json()

        assert len(rows) == 1
        assert rows[0]["my_offer"]["amount"] == "1100.00"
        assert rows[0]["my_offer"]["status"] == "PENDING"

    def test_stages_follow_the_job_all_the_way_to_closed(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers, "Cook lunch")
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)

        def stage():
            return client.get("/users/me/engagements", headers=provider_headers).json()[0]["stage"]

        assert stage() == "HIRED"
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        assert stage() == "WORKING"
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
        assert stage() == "AWAITING_PAYMENT"
        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)
        assert stage() == "AWAITING_PAYMENT"
        client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)
        assert stage() == "CLOSED"

    def test_a_provider_who_lost_the_job_sees_it_as_not_selected(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        winner = register("winner@example.com", role="PROVIDER")
        loser = register("loser@example.com", role="PROVIDER")
        job = _post(client, client_headers, "Cook lunch")
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=loser)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=winner)

        rows = client.get("/users/me/engagements", headers=loser).json()

        assert rows[0]["stage"] == "NOT_SELECTED"
