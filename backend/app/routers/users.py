from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import SavedAddress, User
from app.schemas import (
    SavedAddressCreate,
    SavedAddressRead,
    UserLocationUpdate,
    UserProfileUpdate,
    UserRead,
)
from app.security import get_current_user

router = APIRouter(tags=["users"])

_MAX_SAVED_ADDRESSES = 15


@router.get("/users/me", response_model=UserRead)
def get_me(current_user: User = Depends(get_current_user)) -> User:
    return current_user


@router.patch("/users/me", response_model=UserRead)
def update_me(
    payload: UserProfileUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> User:
    """Edit the parts of a profile the owner controls. `avatar_url` is what
    the other party sees in a chat header; `full_name` is what they are
    called there."""
    fields = payload.model_dump(exclude_unset=True)
    if fields.get("full_name"):
        current_user.full_name = fields["full_name"].strip()
    if "avatar_url" in fields:
        avatar = fields["avatar_url"]
        current_user.avatar_url = avatar.strip() if isinstance(avatar, str) and avatar.strip() else None
    db.commit()
    db.refresh(current_user)
    return current_user


@router.put("/users/me/location", response_model=UserRead)
def update_my_location(
    payload: UserLocationUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> User:
    """Sets the current user's location — used as the origin for distance/
    ETA to a job (see GET /jobs/{id}/route). Real device GPS should call
    this when available; without it (e.g. simulators, desktop dev), the
    caller can set any coordinate manually."""
    current_user.latitude = payload.latitude
    current_user.longitude = payload.longitude
    db.commit()
    db.refresh(current_user)
    return current_user


@router.get("/users/me/addresses", response_model=list[SavedAddressRead])
def list_my_addresses(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[SavedAddress]:
    return list(
        db.scalars(
            select(SavedAddress)
            .where(SavedAddress.user_id == current_user.id)
            .order_by(SavedAddress.created_at.desc())
        )
    )


@router.post("/users/me/addresses", response_model=SavedAddressRead, status_code=status.HTTP_201_CREATED)
def create_my_address(
    payload: SavedAddressCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> SavedAddress:
    existing_count = db.scalar(
        select(func.count()).select_from(SavedAddress).where(SavedAddress.user_id == current_user.id)
    )
    if existing_count and existing_count >= _MAX_SAVED_ADDRESSES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"You can save up to {_MAX_SAVED_ADDRESSES} addresses. Delete one to add another.",
        )

    address = SavedAddress(
        user_id=current_user.id,
        label=payload.label.strip(),
        address=payload.address.strip(),
        latitude=payload.latitude,
        longitude=payload.longitude,
    )
    db.add(address)
    db.commit()
    db.refresh(address)
    return address


@router.delete("/users/me/addresses/{address_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_my_address(
    address_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> None:
    address = db.get(SavedAddress, address_id)
    if address is None or address.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Saved address not found")
    db.delete(address)
    db.commit()
