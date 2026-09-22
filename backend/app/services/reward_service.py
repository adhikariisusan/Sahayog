from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models import CoinTransaction, CoinTransactionType, CoinWallet, Reward

# Configurable reward rule — not scattered through the app as a magic
# number. A "higher-value job = more coins" rule would extend this
# function's signature, not change every call site.
JOB_COMPLETION_REWARD_COINS = 10


class InsufficientCoinsError(Exception):
    pass


class RewardNotFoundError(Exception):
    pass


def get_or_create_wallet(db: Session, user_id: int) -> CoinWallet:
    wallet = db.scalar(select(CoinWallet).where(CoinWallet.user_id == user_id))
    if wallet is None:
        wallet = CoinWallet(user_id=user_id, balance=0)
        db.add(wallet)
        db.flush()
    return wallet


def award_job_completion_coins(db: Session, *, provider_id: int, job_id: int) -> CoinTransaction | None:
    """Awards JOB_COMPLETION_REWARD_COINS to the provider for completing
    `job_id`, or does nothing if that job already paid out.

    Idempotent via a partial unique index (see the migration) on
    (reference_id) WHERE type='JOB_COMPLETED' AND reference_type='job' — at
    most one such transaction can ever exist per job. The insert runs in a
    SAVEPOINT so a duplicate-completion race (two concurrent "complete
    this job" calls) only aborts this coin award, not the job-status
    update that's part of the same outer transaction.
    """
    transaction = CoinTransaction(
        user_id=provider_id,
        amount=JOB_COMPLETION_REWARD_COINS,
        type=CoinTransactionType.JOB_COMPLETED,
        reference_type="job",
        reference_id=job_id,
        description=f"Completed job #{job_id}",
    )
    try:
        with db.begin_nested():
            db.add(transaction)
            db.flush()
    except IntegrityError:
        return None

    wallet = get_or_create_wallet(db, provider_id)
    wallet.balance += JOB_COMPLETION_REWARD_COINS
    db.flush()
    return transaction


def redeem_reward(db: Session, *, user_id: int, reward_id: int) -> CoinTransaction:
    reward = db.get(Reward, reward_id)
    if reward is None or not reward.is_active:
        raise RewardNotFoundError(f"Reward {reward_id} not found")

    wallet = get_or_create_wallet(db, user_id)

    # Atomic conditional decrement — mirrors bid_service.accept_bid's
    # pattern: the WHERE re-checks the balance at UPDATE time, so a
    # concurrent redemption can never push the balance negative.
    result = db.execute(
        update(CoinWallet)
        .where(CoinWallet.id == wallet.id, CoinWallet.balance >= reward.cost)
        .values(balance=CoinWallet.balance - reward.cost)
    )
    # `.rowcount` is real at runtime (`Session.execute(update(...))` returns
    # a `CursorResult`) — mypy only sees `execute()`'s declared `Result[Any]`
    # return type, which doesn't expose it. Same false positive as every
    # `.rowcount` check in bid_service.py.
    if result.rowcount == 0:  # type: ignore[attr-defined]
        raise InsufficientCoinsError(f"Insufficient balance: have {wallet.balance}, need {reward.cost}")

    transaction = CoinTransaction(
        user_id=user_id,
        amount=-reward.cost,
        type=CoinTransactionType.REWARD_REDEMPTION,
        reference_type="reward",
        reference_id=reward.id,
        description=f"Redeemed: {reward.name}",
    )
    db.add(transaction)
    db.commit()
    db.refresh(transaction)
    return transaction
