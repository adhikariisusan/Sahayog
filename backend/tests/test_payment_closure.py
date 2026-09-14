"""The job does not end when the work ends — it ends when BOTH sides of the
Cash/QR Dual-Handshake settlement are confirmed: the client's "Job Done"
and the provider's "Payment Received". Either alone leaves it waiting."""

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
        assert state["job_done_confirmed"] is False
        assert state["payment_received_confirmed"] is False
        assert client.get(f"/jobs/{job['id']}/payment", headers=client_headers).status_code == 404

    def test_provider_confirming_alone_does_not_close_the_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        assert response.status_code == 201
        assert response.json()["method"] == "CASH_ON_COMPLETION"
        for headers in (client_headers, provider_headers):
            state = client.get(f"/jobs/{job['id']}", headers=headers).json()
            assert state["status"] == "COMPLETED"
            assert state["payment_received_confirmed"] is True
            assert state["job_done_confirmed"] is False

    def test_client_confirming_alone_does_not_close_the_job(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)

        assert response.status_code == 201
        for headers in (client_headers, provider_headers):
            state = client.get(f"/jobs/{job['id']}", headers=headers).json()
            assert state["status"] == "COMPLETED"
            assert state["job_done_confirmed"] is True
            assert state["payment_received_confirmed"] is False

    def test_both_sides_confirming_closes_the_job_regardless_of_order(self, client, register) -> None:
        for first, second in (("provider", "client"), ("client", "provider")):
            client_headers = register(f"client-{first}{second}@example.com", role="CLIENT")
            provider_headers = register(f"provider-{first}{second}@example.com", role="PROVIDER")
            job = _worked_job(client, client_headers, provider_headers)
            actions = {
                "provider": (f"/jobs/{job['id']}/payments/confirm", provider_headers),
                "client": (f"/jobs/{job['id']}/payments/confirm-job-done", client_headers),
            }

            path, headers = actions[first]
            client.post(path, headers=headers)
            still_open = client.get(f"/jobs/{job['id']}", headers=client_headers).json()
            assert still_open["status"] == "COMPLETED"

            path, headers = actions[second]
            client.post(path, headers=headers)

            for viewer in (client_headers, provider_headers):
                state = client.get(f"/jobs/{job['id']}", headers=viewer).json()
                assert state["status"] == "CLOSED"
                assert state["job_done_confirmed"] is True
                assert state["payment_received_confirmed"] is True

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
        confirmation — job_payments.job_id is unique, so this is true at
        the database level, not because a button was disabled."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        first = client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)
        second = client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        assert first.status_code == 201
        assert second.status_code == 200
        assert second.json()["id"] == first.json()["id"]
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "COMPLETED"

    def test_confirming_job_done_twice_records_one_confirmation(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        first = client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)
        second = client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)

        assert first.status_code == 201
        assert second.status_code == 200
        assert second.json()["id"] == first.json()["id"]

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

    def test_cannot_confirm_job_done_before_the_work_is_marked_complete(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _accepted_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)

        assert response.status_code == 400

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

    def test_only_the_client_can_confirm_job_done(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        other_client = register("other@example.com", role="CLIENT")
        job = _worked_job(client, client_headers, provider_headers)

        # Not the provider either: "the work was done to my satisfaction" is
        # the client's call, not theirs to confirm on their own behalf.
        assert client.post(
            f"/jobs/{job['id']}/payments/confirm-job-done", headers=provider_headers
        ).status_code == 403
        assert client.post(
            f"/jobs/{job['id']}/payments/confirm-job-done", headers=other_client
        ).status_code == 403

    def test_a_closed_job_accepts_no_further_actions(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        other_provider = register("other@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)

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
        assert client.post(f"/jobs/{job['id']}/disputes", headers=client_headers).status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "CLOSED"

    def test_the_second_confirmation_notifies_both_parties(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)

        for headers in (client_headers, provider_headers):
            notifications = client.get("/notifications", headers=headers).json()
            confirmed = [n for n in notifications if n["type"] == "PAYMENT_CONFIRMED"]
            assert confirmed
            assert "Rs. 1,000.00" in confirmed[0]["body"]

    def test_the_first_confirmation_nudges_the_other_party(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)

        client_notifications = client.get("/notifications", headers=client_headers).json()
        provider_notifications = client.get("/notifications", headers=provider_headers).json()
        assert any(n["type"] == "AWAITING_YOUR_CONFIRMATION" for n in client_notifications)
        assert not any(n["type"] == "PAYMENT_CONFIRMED" for n in client_notifications)
        assert not any(n["type"] == "AWAITING_YOUR_CONFIRMATION" for n in provider_notifications)

    def test_the_chat_records_the_closure(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)
        conversation_id = client.get(
            f"/jobs/{job['id']}/conversation", headers=client_headers
        ).json()["id"]

        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)

        bodies = [
            m["body"]
            for m in client.get(
                f"/conversations/{conversation_id}/messages", headers=client_headers
            ).json()
        ]
        assert any("Both sides confirmed the Rs. 1,000.00 settlement" in body for body in bodies)

    def test_contact_stays_available_after_the_job_closes(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers)

        response = client.get(f"/jobs/{job['id']}/contact", headers=provider_headers)

        assert response.status_code == 200


class TestDisputes:
    def test_either_party_can_raise_a_dispute_once_completed(self, client, register) -> None:
        for disputer in ("client", "provider"):
            client_headers = register(f"client-{disputer}@example.com", role="CLIENT")
            provider_headers = register(f"provider-{disputer}@example.com", role="PROVIDER")
            job = _worked_job(client, client_headers, provider_headers)
            headers = client_headers if disputer == "client" else provider_headers

            response = client.post(f"/jobs/{job['id']}/disputes", headers=headers)

            assert response.status_code == 200
            assert response.json()["status"] == "DISPUTED"

    def test_an_outsider_cannot_raise_a_dispute(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        outsider = register("outsider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/disputes", headers=outsider)

        assert response.status_code == 403

    def test_cannot_dispute_before_the_work_is_marked_complete(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _accepted_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/disputes", headers=client_headers)

        assert response.status_code == 400

    def test_a_dispute_is_a_dead_end(self, client, register) -> None:
        """No resolution path exists yet — see JobStatus.DISPUTED's
        docstring. This just documents that the state is reached correctly
        and nothing (payment confirmation included) moves it further."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/disputes", headers=client_headers)

        assert client.post(
            f"/jobs/{job['id']}/payments/confirm", headers=provider_headers
        ).status_code == 400
        assert client.post(
            f"/jobs/{job['id']}/payments/confirm-job-done", headers=client_headers
        ).status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "DISPUTED"

    def test_disputing_notifies_the_other_party(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)

        client.post(f"/jobs/{job['id']}/disputes", headers=client_headers)

        provider_notifications = client.get("/notifications", headers=provider_headers).json()
        assert any(n["type"] == "DISPUTE_RAISED" for n in provider_notifications)
        client_notifications = client.get("/notifications", headers=client_headers).json()
        assert not any(n["type"] == "DISPUTE_RAISED" for n in client_notifications)

    def test_disputing_twice_is_rejected(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _worked_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/disputes", headers=client_headers)

        response = client.post(f"/jobs/{job['id']}/disputes", headers=provider_headers)

        assert response.status_code == 400
