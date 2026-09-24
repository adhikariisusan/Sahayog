def _create_accepted_job(client, client_headers, provider_headers):
    job = client.post(
        "/jobs",
        json={"title": "Fix leaking sink", "description": "Kitchen tap", "category_id": 1, "offered_amount": "1000.00"},
        headers=client_headers,
    ).json()
    client.post(f"/jobs/{job['id']}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers)
    client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
    return job


class TestPhonePrivacy:
    def test_own_phone_number_is_in_users_me(self, client, register) -> None:
        """The one exception to phone-number privacy: an account's own
        owner reading it back on their own profile. There is no
        GET /users/{id}, so /users/me is never a path to someone else's
        number — see the other tests below for the third-party surfaces
        that must still hide it."""
        headers = register("client@example.com", role="CLIENT", phone_number="+9779811111111")

        response = client.get("/users/me", headers=headers)

        assert response.json()["phone_number"] == "+9779811111111"

    def test_phone_number_is_never_in_job_or_bid_payloads(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)

        job_body = client.get("/users/me/jobs", headers=client_headers).json()
        bids_body = client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()

        assert "phone_number" not in job_body[0]
        assert all("phone_number" not in bid for bid in bids_body)

    def test_contact_hidden_before_completion(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)

        response = client.get(f"/jobs/{job['id']}/contact", headers=provider_headers)

        assert response.status_code == 403

    def test_contact_hidden_while_in_progress(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)

        response = client.get(f"/jobs/{job['id']}/contact", headers=provider_headers)

        assert response.status_code == 403

    def test_contact_visible_to_accepted_provider_after_completion(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        response = client.get(f"/jobs/{job['id']}/contact", headers=provider_headers)

        assert response.status_code == 200
        assert response.json()["phone_number"]

    def test_contact_not_visible_to_an_unrelated_provider_even_after_completion(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        other_provider_headers = register("other_provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        response = client.get(f"/jobs/{job['id']}/contact", headers=other_provider_headers)

        assert response.status_code == 403

    def test_contact_requires_authentication(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job = client.post(
            "/jobs",
            json={"title": "t", "description": "d", "category_id": 1, "offered_amount": "100.00"},
            headers=client_headers,
        ).json()

        response = client.get(f"/jobs/{job['id']}/contact")

        assert response.status_code == 401
