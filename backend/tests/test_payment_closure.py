"""The job does not end when the work ends — it ends when the provider
confirms they were paid."""

from concurrent.futures import ThreadPoolExecutor


def _accepted_job(client, client_headers, provider_headers, amount="1000.00"):
    job = client.post(
        "/jobs",
        json={
            "title": "Fix leaking sink",
            "description": "Kitchen tap",
            "category_id": 1,
            "offered_amount": amount,
        },
        headers=client_headers,
    ).json()
    client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
    return job


def _worked_job(client, client_headers, provider_headers, amount="1000.00"):
    job = _accepted_job(client, client_headers, provider_headers, amount)
    client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
    client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
    return job


class TestPaymentClosesTheJob:
    def test_marking_work_complete_does_not_close_the_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        state = client.get(f"/jobs/{job['id']}", headers=client_headers).json()
        assert state["status"] == "COMPLETED"
        assert state["payment_confirmed"] is False
        assert client.get(f"/jobs/{job['id']}/payment", headers=client_headers).status_code == 404

    def test_provider_confirming_payment_closes_the_job_for_both_sides(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        assert response.status_code == 201
        assert response.json()["method"] == "CASH_ON_COMPLETION"
        # Both parties read the same closed state — neither sees a job the
        # other doesn't.
        for headers in (client_headers, provider_headers):
            state = client.get(f"/jobs/{job['id']}", headers=headers).json()
            assert state["status"] == "CLOSED"
            assert state["payment_confirmed"] is True

    def test_the_recorded_amount_is_the_agreed_price_not_the_asking_price(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = client.post(
            "/jobs",
            json={"title": "t", "description": "d", "category_id": 1, "offered_amount": "1000.00"},
            headers=client_headers,
        ).json()
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=client_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        payment = client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers).json()

        assert payment["amount"] == "800.00"

    def test_confirming_payment_twice_records_one_payment(self, client, register) -> None:
        """A double tap or a retry after a timeout must not produce a second
        payment record — job_payments.job_id is unique, so this is true at
        the database level, not because a button was disabled."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        first = client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)
        second = client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        assert first.status_code == 201
        assert second.status_code == 200
        assert second.json()["id"] == first.json()["id"]
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "CLOSED"

    def test_concurrent_payment_confirmations_record_one_payment(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        def confirm():
            return client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        with ThreadPoolExecutor(max_workers=4) as executor:
            responses = [f.result() for f in [executor.submit(confirm) for _ in range(4)]]

        assert all(r.status_code in (200, 201) for r in responses)
        assert len({r.json()["id"] for r in responses}) == 1

    def test_cannot_confirm_payment_before_the_work_is_marked_complete(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _accepted_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        assert response.status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "ACCEPTED"

    def test_only_the_accepted_provider_can_confirm_payment(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        outsider = register("outsider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        # Not the client either: the provider is the one who knows whether
        # money actually arrived.
        assert client.post(
            f"/jobs/{job['id']}/payments/confirm", headers=client_headers
        ).status_code == 403
        assert client.post(
            f"/jobs/{job['id']}/payments/confirm", headers=outsider
        ).status_code == 403
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "COMPLETED"

    def test_a_closed_job_accepts_no_further_actions(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        other_provider = register("other@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        assert client.post(f"/jobs/{job['id']}/start", headers=provider_headers).status_code == 400
        assert client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "10.00"}, headers=other_provider
        ).status_code == 400
        assert client.post(
            f"/jobs/{job['id']}/bids/accept-offer", headers=other_provider
        ).status_code == 409
        assert client.post(
            f"/jobs/{job['id']}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers
        ).status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "CLOSED"

    def test_the_client_is_told_when_payment_is_confirmed(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        notifications = client.get("/notifications", headers=client_headers).json()
        confirmed = [n for n in notifications if n["type"] == "PAYMENT_CONFIRMED"]
        assert confirmed
        assert "Rs. 1,000.00" in confirmed[0]["body"]

    def test_the_chat_records_the_closure(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)
        conversation_id = client.get(
            f"/jobs/{job['id']}/conversation", headers=client_headers
        ).json()["id"]

        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        bodies = [
            m["body"]
            for m in client.get(
                f"/conversations/{conversation_id}/messages", headers=client_headers
            ).json()
        ]
        assert any("Payment of Rs. 1,000.00 confirmed received" in body for body in bodies)

    def test_contact_stays_available_after_the_job_closes(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        response = client.get(f"/jobs/{job['id']}/contact", headers=provider_headers)

        assert response.status_code == 200
