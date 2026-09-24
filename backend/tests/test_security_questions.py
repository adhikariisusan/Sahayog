"""Password reset via a user's two chosen security-question answers — the
optional, no-SMTP-required alternative to the emailed code."""

from app.models import SecurityQuestion


def _seed_questions(db_session) -> list[int]:
    """Two active questions plus one inactive one, so tests can also prove
    an inactive question is rejected. Returns the two active ids."""
    active = [
        SecurityQuestion(text="What city were you born in?", is_active=True, sort_order=0),
        SecurityQuestion(text="What was your first pet's name?", is_active=True, sort_order=1),
    ]
    inactive = SecurityQuestion(text="Retired question", is_active=False, sort_order=2)
    db_session.add_all([*active, inactive])
    db_session.commit()
    for q in active + [inactive]:
        db_session.refresh(q)
    return [active[0].id, active[1].id, inactive.id]


def _set_answers(client, headers, q1, q2, a1="Kathmandu", a2="Whiskers"):
    return client.put(
        "/users/me/security-questions",
        json={"answers": [{"question_id": q1, "answer": a1}, {"question_id": q2, "answer": a2}]},
        headers=headers,
    )


class TestListSecurityQuestions:
    def test_returns_only_active_questions(self, client, db_session) -> None:
        q1, q2, inactive_id = _seed_questions(db_session)

        response = client.get("/security-questions")

        assert response.status_code == 200
        ids = {q["id"] for q in response.json()}
        assert ids == {q1, q2}
        assert inactive_id not in ids

    def test_requires_no_authentication(self, client, db_session) -> None:
        _seed_questions(db_session)
        assert client.get("/security-questions").status_code == 200


class TestSetSecurityAnswers:
    def test_sets_two_answers(self, client, register, db_session) -> None:
        q1, q2, _ = _seed_questions(db_session)
        headers = register("client@example.com")

        response = _set_answers(client, headers, q1, q2)

        assert response.status_code == 204

    def test_requires_authentication(self, client, db_session) -> None:
        q1, q2, _ = _seed_questions(db_session)
        response = client.put(
            "/users/me/security-questions",
            json={"answers": [{"question_id": q1, "answer": "a"}, {"question_id": q2, "answer": "b"}]},
        )
        assert response.status_code == 401

    def test_rejects_anything_other_than_two_answers(self, client, register, db_session) -> None:
        q1, _q2, _ = _seed_questions(db_session)
        headers = register("client@example.com")

        response = client.put(
            "/users/me/security-questions",
            json={"answers": [{"question_id": q1, "answer": "a"}]},
            headers=headers,
        )

        assert response.status_code == 400

    def test_rejects_the_same_question_twice(self, client, register, db_session) -> None:
        q1, _q2, _ = _seed_questions(db_session)
        headers = register("client@example.com")

        response = _set_answers(client, headers, q1, q1)

        assert response.status_code == 400

    def test_rejects_an_inactive_question(self, client, register, db_session) -> None:
        q1, _q2, inactive_id = _seed_questions(db_session)
        headers = register("client@example.com")

        response = _set_answers(client, headers, q1, inactive_id)

        assert response.status_code == 400

    def test_setting_again_replaces_the_previous_pair(self, client, register, db_session) -> None:
        q1, q2, _ = _seed_questions(db_session)
        headers = register("client@example.com")
        _set_answers(client, headers, q1, q2, a1="Kathmandu", a2="Whiskers")

        response = _set_answers(client, headers, q1, q2, a1="Pokhara", a2="Rex")
        assert response.status_code == 204

        confirm = client.post(
            "/auth/password-reset/security-questions/confirm",
            json={
                "email": "client@example.com",
                "answers": [
                    {"question_id": q1, "answer": "Kathmandu"},
                    {"question_id": q2, "answer": "Whiskers"},
                ],
                "new_password": "new-password-1",
            },
        )
        assert confirm.status_code == 400


class TestStartSecurityQuestionReset:
    def test_returns_the_accounts_two_questions(self, client, register, db_session) -> None:
        q1, q2, _ = _seed_questions(db_session)
        headers = register("client@example.com")
        _set_answers(client, headers, q1, q2)

        response = client.post(
            "/auth/password-reset/security-questions/start", json={"email": "client@example.com"}
        )

        assert response.status_code == 200
        assert {q["id"] for q in response.json()} == {q1, q2}

    def test_404_for_an_unknown_email(self, client, db_session) -> None:
        _seed_questions(db_session)

        response = client.post(
            "/auth/password-reset/security-questions/start", json={"email": "nobody@example.com"}
        )

        assert response.status_code == 404

    def test_404_when_the_account_never_set_questions_up(self, client, register, db_session) -> None:
        _seed_questions(db_session)
        register("client@example.com")

        response = client.post(
            "/auth/password-reset/security-questions/start", json={"email": "client@example.com"}
        )

        assert response.status_code == 404


class TestConfirmSecurityQuestionReset:
    def _confirm(self, client, email, q1, q2, a1, a2, new_password="new-password-1"):
        return client.post(
            "/auth/password-reset/security-questions/confirm",
            json={
                "email": email,
                "answers": [{"question_id": q1, "answer": a1}, {"question_id": q2, "answer": a2}],
                "new_password": new_password,
            },
        )

    def test_correct_answers_reset_the_password_and_log_in(self, client, register, db_session) -> None:
        q1, q2, _ = _seed_questions(db_session)
        headers = register("client@example.com", password="original-pass")
        _set_answers(client, headers, q1, q2, a1="Kathmandu", a2="Whiskers")

        response = self._confirm(
            client, "client@example.com", q1, q2, "Kathmandu", "Whiskers", new_password="brand-new-pass"
        )

        assert response.status_code == 200
        token = response.json()["access_token"]
        assert client.get("/jobs", headers={"Authorization": f"Bearer {token}"}).status_code == 200
        assert client.post(
            "/login", json={"email": "client@example.com", "password": "original-pass"}
        ).status_code == 401
        assert client.post(
            "/login", json={"email": "client@example.com", "password": "brand-new-pass"}
        ).status_code == 200

    def test_answers_are_not_case_or_whitespace_sensitive(self, client, register, db_session) -> None:
        q1, q2, _ = _seed_questions(db_session)
        headers = register("client@example.com")
        _set_answers(client, headers, q1, q2, a1="Kathmandu", a2="Whiskers")

        response = self._confirm(client, "client@example.com", q1, q2, "  KATHMANDU ", "whiskers")

        assert response.status_code == 200

    def test_a_wrong_answer_is_rejected(self, client, register, db_session) -> None:
        q1, q2, _ = _seed_questions(db_session)
        headers = register("client@example.com")
        _set_answers(client, headers, q1, q2, a1="Kathmandu", a2="Whiskers")

        response = self._confirm(client, "client@example.com", q1, q2, "Kathmandu", "wrong")

        assert response.status_code == 400

    def test_an_unknown_email_is_rejected_the_same_way(self, client, db_session) -> None:
        _seed_questions(db_session)

        response = self._confirm(client, "nobody@example.com", 1, 2, "a", "b")

        assert response.status_code == 400

    def test_a_short_new_password_is_rejected(self, client, register, db_session) -> None:
        q1, q2, _ = _seed_questions(db_session)
        headers = register("client@example.com")
        _set_answers(client, headers, q1, q2, a1="Kathmandu", a2="Whiskers")

        response = self._confirm(
            client, "client@example.com", q1, q2, "Kathmandu", "Whiskers", new_password="short"
        )

        assert response.status_code == 422

    def test_five_wrong_attempts_lock_the_account_out(self, client, register, db_session) -> None:
        q1, q2, _ = _seed_questions(db_session)
        headers = register("client@example.com")
        _set_answers(client, headers, q1, q2, a1="Kathmandu", a2="Whiskers")

        for _ in range(5):
            response = self._confirm(client, "client@example.com", q1, q2, "Kathmandu", "wrong")
            assert response.status_code == 400

        # The correct answers no longer work either, until the lockout expires.
        response = self._confirm(client, "client@example.com", q1, q2, "Kathmandu", "Whiskers")
        assert response.status_code == 400
        assert "Too many wrong attempts" in response.json()["detail"]

    def test_a_correct_attempt_resets_the_failed_attempt_counter(
        self, client, register, db_session
    ) -> None:
        q1, q2, _ = _seed_questions(db_session)
        headers = register("client@example.com")
        _set_answers(client, headers, q1, q2, a1="Kathmandu", a2="Whiskers")

        for _ in range(3):
            self._confirm(client, "client@example.com", q1, q2, "Kathmandu", "wrong")

        response = self._confirm(client, "client@example.com", q1, q2, "Kathmandu", "Whiskers")
        assert response.status_code == 200
