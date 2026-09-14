"""What the app's red dots are made of. A dot has to stand for a persisted,
per-account fact — otherwise it survives a logout, or vanishes on a rebuild."""


def _post(client, headers, title="Cook lunch", amount="1000.00"):
    return client.post(
        "/jobs",
        json={"title": title, "description": "d", "category_id": 1, "offered_amount": amount},
        headers=headers,
    ).json()


class TestUnreadSummary:
    def test_a_new_offer_makes_the_clients_dot_appear_against_that_job(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)

        assert client.get("/notifications/summary", headers=client_headers).json() == {
            "unread_total": 0,
            "unread_messages": 0,
            "unread_by_job": {},
        }

        client.post(f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers)

        summary = client.get("/notifications/summary", headers=client_headers).json()
        assert summary["unread_total"] == 1
        assert summary["unread_by_job"] == {str(job["id"]): 1}

    def test_viewing_a_jobs_updates_clears_only_that_jobs_dot(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_a = _post(client, client_headers, title="Job A")
        job_b = _post(client, client_headers, title="Job B")
        client.post(f"/jobs/{job_a['id']}/bids", json={"amount": "800.00"}, headers=provider_headers)
        client.post(f"/jobs/{job_b['id']}/bids", json={"amount": "900.00"}, headers=provider_headers)

        summary = client.post(
            "/notifications/read", json={"job_id": job_a["id"]}, headers=client_headers
        ).json()

        assert summary["unread_by_job"] == {str(job_b["id"]): 1}
        assert summary["unread_total"] == 1

    def test_marking_read_is_idempotent(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers)

        first = client.post("/notifications/read", json={"all": True}, headers=client_headers).json()
        second = client.post("/notifications/read", json={"all": True}, headers=client_headers).json()

        assert first == second == {"unread_total": 0, "unread_messages": 0, "unread_by_job": {}}

    def test_read_state_survives_a_new_session_for_the_same_account(self, client) -> None:
        """Read state lives in the database, not in the app, so signing back
        in does not resurrect dots the user already cleared."""
        client.post(
            "/register",
            json={
                "email": "c@example.com", "full_name": "C", "phone_number": "+9779800000000",
                "password": "s3cret-pass", "role": "CLIENT",
            },
        )
        provider = client.post(
            "/register",
            json={
                "email": "p@example.com", "full_name": "P", "phone_number": "+9779800000001",
                "password": "s3cret-pass", "role": "PROVIDER",
            },
        ).json()["access_token"]
        first_login = client.post(
            "/login", json={"email": "c@example.com", "password": "s3cret-pass"}
        ).json()["access_token"]
        headers = {"Authorization": f"Bearer {first_login}"}
        job = _post(client, headers)
        client.post(
            f"/jobs/{job['id']}/bids",
            json={"amount": "800.00"},
            headers={"Authorization": f"Bearer {provider}"},
        )
        client.post("/notifications/read", json={"all": True}, headers=headers)

        second_login = client.post(
            "/login", json={"email": "c@example.com", "password": "s3cret-pass"}
        ).json()["access_token"]
        summary = client.get(
            "/notifications/summary", headers={"Authorization": f"Bearer {second_login}"}
        ).json()

        assert summary["unread_total"] == 0

    def test_a_summary_only_ever_describes_the_calling_account(self, client, register) -> None:
        """Switching accounts must not carry the previous one's dots over —
        the summary is scoped by the token, so it cannot."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers)

        assert client.get("/notifications/summary", headers=client_headers).json()["unread_total"] == 1
        assert client.get("/notifications/summary", headers=provider_headers).json() == {
            "unread_total": 0,
            "unread_messages": 0,
            "unread_by_job": {},
        }

    def test_one_account_cannot_clear_anothers_notifications(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers)

        client.post("/notifications/read", json={"all": True}, headers=provider_headers)

        assert client.get("/notifications/summary", headers=client_headers).json()["unread_total"] == 1

    def test_unread_messages_are_counted_and_cleared_by_opening_the_thread(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
        conversation_id = client.get(
            f"/jobs/{job['id']}/conversation", headers=client_headers
        ).json()["id"]
        client.post(
            f"/conversations/{conversation_id}/messages",
            json={"body": "On my way"},
            headers=provider_headers,
        )

        assert client.get("/notifications/summary", headers=client_headers).json()["unread_messages"] == 1
        assert client.get("/users/me/conversations", headers=client_headers).json()[0]["unread_count"] == 1

        client.get(f"/conversations/{conversation_id}/messages", headers=client_headers)

        summary = client.get("/notifications/summary", headers=client_headers).json()
        assert summary["unread_messages"] == 0
        assert client.get("/users/me/conversations", headers=client_headers).json()[0]["unread_count"] == 0

    def test_your_own_messages_are_never_unread_to_you(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
        conversation_id = client.get(
            f"/jobs/{job['id']}/conversation", headers=client_headers
        ).json()["id"]

        client.post(
            f"/conversations/{conversation_id}/messages",
            json={"body": "Hello"},
            headers=client_headers,
        )

        assert client.get("/notifications/summary", headers=client_headers).json()["unread_messages"] == 0

    def test_opening_a_chat_does_not_clear_a_pending_job_decision(self, client, register) -> None:
        """Reading a message is not the same as having seen that someone
        counter-offered — those are separate things the client still has to
        act on."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
        conversation_id = client.get(
            f"/jobs/{job['id']}/conversation", headers=client_headers
        ).json()["id"]
        client.post(
            f"/conversations/{conversation_id}/messages", json={"body": "Hi"}, headers=provider_headers
        )
        before = client.get("/notifications/summary", headers=client_headers).json()
        assert before["unread_by_job"][str(job["id"])] >= 1

        client.get(f"/conversations/{conversation_id}/messages", headers=client_headers)

        after = client.get("/notifications/summary", headers=client_headers).json()
        assert after["unread_messages"] == 0
        # The JOB_ACCEPTED notification is still unread — it was never read.
        assert after["unread_by_job"].get(str(job["id"])) == before["unread_by_job"][str(job["id"])]

    def test_every_meaningful_job_change_produces_a_notification(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _post(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=client_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)

        client_types = {n["type"] for n in client.get("/notifications", headers=client_headers).json()}
        provider_types = {
            n["type"] for n in client.get("/notifications", headers=provider_headers).json()
        }

        # Provider confirmed first, so the client is the one nudged to
        # confirm their own half before both sides land on PAYMENT_CONFIRMED.
        assert {
            "COUNTER_OFFER_RECEIVED",
            "JOB_STARTED",
            "JOB_COMPLETED",
            "AWAITING_YOUR_CONFIRMATION",
            "PAYMENT_CONFIRMED",
        } <= client_types
        # Both parties are told once the job actually closes, not just the
        # client — unlike the old single-sided flow.
        assert {"OFFER_ACCEPTED", "COINS_EARNED", "PAYMENT_CONFIRMED"} <= provider_types
