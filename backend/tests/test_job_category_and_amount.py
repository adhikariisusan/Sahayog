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


def _create_job(client, headers, **overrides):
    payload = {"title": "Fix leaking sink", "description": "Kitchen tap", "category_id": 1, "offered_amount": "1000.00"}
    payload.update(overrides)
    return client.post("/jobs", json=payload, headers=headers)


class TestJobRequiresCategory:
    def test_missing_category_id_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.post(
            "/jobs",
            json={"title": "t", "description": "d", "offered_amount": "100.00"},
            headers=headers,
        )

        assert response.status_code == 422

    def test_nonexistent_category_id_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = _create_job(client, headers, category_id=999999)

        assert response.status_code == 400

    def test_inactive_category_is_rejected(self, client, register, pg_engine) -> None:
        headers = register("client@example.com", role="CLIENT")
        with pg_engine.begin() as conn:
            inactive_id = conn.execute(
                text(
                    "INSERT INTO categories (name, slug, is_active, sort_order) "
                    "VALUES ('Retired', 'retired', false, 0) RETURNING id"
                )
            ).scalar_one()

        response = _create_job(client, headers, category_id=inactive_id)

        assert response.status_code == 400


class TestJobOfferedAmount:
    def test_offered_amount_is_stored_and_returned(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = _create_job(client, headers, offered_amount="3000.00")

        assert response.status_code == 201
        assert response.json()["offered_amount"] == "3000.00"

    def test_non_positive_offered_amount_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = _create_job(client, headers, offered_amount="0")

        assert response.status_code == 422

    def test_job_belongs_to_the_creating_client(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        job = _create_job(client, headers).json()

        my_jobs = client.get("/users/me/jobs", headers=headers).json()
        assert any(j["id"] == job["id"] for j in my_jobs)


class TestJobsFilterByCategory:
    """GET /jobs is the discovery feed: open jobs the CALLER could take. It
    never includes the caller's own jobs, so these read it as a provider."""

    def test_filters_jobs_by_a_single_category(self, client, register, pg_engine) -> None:
        headers = register("client@example.com", role="CLIENT")
        viewer = register("viewer@example.com", role="PROVIDER")
        plumbing_id = _seed_category(pg_engine, "Plumbing", "plumbing")
        cooking_job = _create_job(client, headers, title="Cook lunch", category_id=1).json()
        plumbing_job = _create_job(client, headers, title="Fix pipe", category_id=plumbing_id).json()

        response = client.get(f"/jobs?category_id={plumbing_id}", headers=viewer)

        body = response.json()
        ids = {j["id"] for j in body}
        assert plumbing_job["id"] in ids
        assert cooking_job["id"] not in ids

    def test_filters_jobs_by_multiple_categories(self, client, register, pg_engine) -> None:
        headers = register("client@example.com", role="CLIENT")
        viewer = register("viewer@example.com", role="PROVIDER")
        plumbing_id = _seed_category(pg_engine, "Plumbing", "plumbing")
        electrical_id = _seed_category(pg_engine, "Electrical", "electrical")
        cooking_job = _create_job(client, headers, title="Cook lunch", category_id=1).json()
        plumbing_job = _create_job(client, headers, title="Fix pipe", category_id=plumbing_id).json()
        electrical_job = _create_job(client, headers, title="Fix fan", category_id=electrical_id).json()

        response = client.get(
            f"/jobs?category_id={plumbing_id}&category_id={electrical_id}", headers=viewer
        )

        ids = {j["id"] for j in response.json()}
        assert ids == {plumbing_job["id"], electrical_job["id"]}
        assert cooking_job["id"] not in ids

    def test_no_filter_returns_every_open_job(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        viewer = register("viewer@example.com", role="PROVIDER")
        _create_job(client, headers, title="Job A")
        _create_job(client, headers, title="Job B")

        response = client.get("/jobs", headers=viewer)

        assert len(response.json()) == 2

    def test_a_client_never_sees_their_own_jobs_in_the_feed(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        _create_job(client, headers, title="Job A")

        assert client.get("/jobs", headers=headers).json() == []
        # Their own requests live under /users/me/jobs, which is where the
        # client app reads them.
        assert len(client.get("/users/me/jobs", headers=headers).json()) == 1
