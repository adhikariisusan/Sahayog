from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import CoinTransaction, CoinWallet, Reward, User
from app.schemas import CoinTransactionRead, CoinWalletRead, RewardRead
from app.security import get_current_user
from app.services.reward_service import (
    InsufficientCoinsError,
    RewardNotFoundError,
    get_or_create_wallet,
    redeem_reward,
)

router = APIRouter(tags=["wallet"])


@router.get("/wallet", response_model=CoinWalletRead)
def get_wallet(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> CoinWallet:
    return get_or_create_wallet(db, current_user.id)


@router.get("/wallet/transactions", response_model=list[CoinTransactionRead])
def list_wallet_transactions(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[CoinTransaction]:
    return list(
        db.scalars(
            select(CoinTransaction)
            .where(CoinTransaction.user_id == current_user.id)
            .order_by(CoinTransaction.created_at.desc())
        )
    )


@router.get("/rewards", response_model=list[RewardRead])
def list_rewards(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Reward]:
    return list(db.scalars(select(Reward).where(Reward.is_active)))


@router.post("/rewards/{reward_id}/redeem", response_model=CoinTransactionRead)
def redeem_reward_endpoint(
    reward_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> CoinTransaction:
    try:
        return redeem_reward(db, user_id=current_user.id, reward_id=reward_id)
    except RewardNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc
    except InsufficientCoinsError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
