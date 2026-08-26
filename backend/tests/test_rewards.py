class TestWallet:
    def test_new_user_has_a_zero_balance_wallet(self, client, register) -> None:
        headers = register("provider@example.com", role="PROVIDER")

        response = client.get("/wallet", headers=headers)

        assert response.status_code == 200
        assert response.json()["balance"] == 0

    def test_wallet_requires_authentication(self, client) -> None:
        response = client.get("/wallet")

        assert response.status_code == 401

    def test_transactions_start_empty(self, client, register) -> None:
        headers = register("provider@example.com", role="PROVIDER")

        response = client.get("/wallet/transactions", headers=headers)

        assert response.status_code == 200
        assert response.json() == []


class TestRewardCatalog:
    def test_lists_seeded_rewards(self, client, register) -> None:
        headers = register("provider@example.com", role="PROVIDER")

        response = client.get("/rewards", headers=headers)

        assert response.status_code == 200
        names = {r["name"] for r in response.json()}
        assert "Priority Job Alerts" in names


class TestRedeemReward:
    def _cheapest_reward(self, client, headers):
        rewards = client.get("/rewards", headers=headers).json()
        return min(rewards, key=lambda r: r["cost"])

    def _give_coins(self, db_session, user_email: str, amount: int) -> None:
        from app.models import CoinTransaction, CoinTransactionType, CoinWallet, User

        user = db_session.query(User).filter(User.email == user_email).one()
        wallet = db_session.query(CoinWallet).filter(CoinWallet.user_id == user.id).one()
        wallet.balance += amount
        db_session.add(
            CoinTransaction(
                user_id=user.id,
                amount=amount,
                type=CoinTransactionType.JOB_COMPLETED,
                reference_type="job",
                reference_id=999999,
                description="test seed",
            )
        )
        db_session.commit()

    def test_redeem_succeeds_with_sufficient_balance(self, client, register, db_session) -> None:
        headers = register("provider@example.com", role="PROVIDER")
        reward = self._cheapest_reward(client, headers)
        self._give_coins(db_session, "provider@example.com", reward["cost"])

        response = client.post(f"/rewards/{reward['id']}/redeem", headers=headers)

        assert response.status_code == 200
        assert response.json()["amount"] == -reward["cost"]

        wallet = client.get("/wallet", headers=headers).json()
        assert wallet["balance"] == 0

    def test_redeem_fails_with_insufficient_balance(self, client, register) -> None:
        headers = register("provider@example.com", role="PROVIDER")
        reward = self._cheapest_reward(client, headers)

        response = client.post(f"/rewards/{reward['id']}/redeem", headers=headers)

        assert response.status_code == 400

        wallet = client.get("/wallet", headers=headers).json()
        assert wallet["balance"] == 0

    def test_redeem_nonexistent_reward_is_404(self, client, register) -> None:
        headers = register("provider@example.com", role="PROVIDER")

        response = client.post("/rewards/999999/redeem", headers=headers)

        assert response.status_code == 404

    def test_balance_never_goes_negative_after_redemption(self, client, register, db_session) -> None:
        headers = register("provider@example.com", role="PROVIDER")
        reward = self._cheapest_reward(client, headers)
        self._give_coins(db_session, "provider@example.com", reward["cost"])

        client.post(f"/rewards/{reward['id']}/redeem", headers=headers)
        second = client.post(f"/rewards/{reward['id']}/redeem", headers=headers)

        assert second.status_code == 400
        wallet = client.get("/wallet", headers=headers).json()
        assert wallet["balance"] >= 0

    def test_redeem_requires_authentication(self, client, register) -> None:
        headers = register("provider@example.com", role="PROVIDER")
        reward = self._cheapest_reward(client, headers)

        response = client.post(f"/rewards/{reward['id']}/redeem")

        assert response.status_code == 401
