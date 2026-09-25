from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from sqlalchemy import delete, func, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import DeviceToken, SavedAddress, User
from app.schemas import (
    ChangePasswordRequest,
    DeleteAccountRequest,
    DeviceTokenRegister,
    DeviceTokenUnregister,
    SavedAddressCreate,
    SavedAddressRead,
    UserLocationUpdate,
    UserProfileUpdate,
    UserRead,
    UserStatsRead,
)
from app.security import get_current_user, hash_password, verify_password
from app.services.account_deletion_service import delete_account
from app.services.avatar_service import (
    InvalidAvatarError,
    build_avatar_storage_key,
    validate_avatar,
)
from app.services.storage_service import (
    StorageNotConfiguredError,
    StorageUploadError,
    public_url,
    upload_object,
)
from app.services.user_stats_service import compute_stats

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


@router.post("/users/me/change-password", status_code=status.HTTP_204_NO_CONTENT)
def change_my_password(
    payload: ChangePasswordRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> None:
    """Requires the current password — unlike /auth/password-reset/*, which
    exists precisely for someone who no longer has it. A Google-only account
    (no `hashed_password` at all) can't use this path; `verify_password`
    already treats a None hash as "wrong password", so it fails the same
    way a mistyped one would rather than needing a special case here."""
    if not verify_password(payload.current_password, current_user.hashed_password):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Current password is incorrect")

    current_user.hashed_password = hash_password(payload.new_password)
    db.commit()


@router.post("/users/me/delete", status_code=status.HTTP_204_NO_CONTENT)
def delete_my_account(
    payload: DeleteAccountRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> None:
    """Permanently deletes (anonymizes) the caller's account — see
    app/services/account_deletion_service.py for exactly what that means
    and why it isn't a hard row delete. Irreversible: once committed, there
    is no "undo" and no way back into this account."""
    needs_password = current_user.hashed_password is not None
    if needs_password and (
        payload.password is None or not verify_password(payload.password, current_user.hashed_password)
    ):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Incorrect password")

    delete_account(db, current_user)
    db.commit()


@router.post("/users/me/avatar", response_model=UserRead)
async def upload_my_avatar(
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> User:
    """Replaces the picture other people see next to this account's name.
    A single slot, not a gallery — unlike job attachments, a new upload
    here replaces the old one rather than adding to it."""
    content = await file.read()
    mime_type = file.content_type or "application/octet-stream"
    try:
        validate_avatar(mime_type=mime_type, file_size_bytes=len(content))
    except InvalidAvatarError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    storage_key = build_avatar_storage_key(user_id=current_user.id, mime_type=mime_type)
    try:
        upload_object(storage_key=storage_key, content=content, content_type=mime_type)
    except StorageNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc)) from exc
    except StorageUploadError as exc:
        raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc

    current_user.avatar_url = public_url(storage_key)
    db.commit()
    db.refresh(current_user)
    return current_user


@router.get("/users/me/stats", response_model=UserStatsRead)
def get_my_stats(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> UserStatsRead:
    """A role-shaped activity summary for the caller's own profile — a
    provider's bid/hire/complete funnel, or a client's request history.
    See app/services/user_stats_service.py."""
    return UserStatsRead(**compute_stats(db, current_user))


@router.post("/users/me/device-tokens", status_code=status.HTTP_204_NO_CONTENT)
def register_my_device_token(
    payload: DeviceTokenRegister,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> None:
    """Registers this install for push notifications. `token` is globally
    unique (see DeviceToken's docstring) — re-registering a token already
    on file, for this account or a different one, just repoints it rather
    than erroring, so a re-login or a shared device reassigns it cleanly."""
    existing = db.scalar(select(DeviceToken).where(DeviceToken.token == payload.token))
    if existing is not None:
        existing.user_id = current_user.id
        existing.platform = payload.platform
    else:
        db.add(DeviceToken(user_id=current_user.id, token=payload.token, platform=payload.platform))
    db.commit()


@router.post("/users/me/device-tokens/unregister", status_code=status.HTTP_204_NO_CONTENT)
def unregister_my_device_token(
    payload: DeviceTokenUnregister,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> None:
    """Called on logout, so a device that signs into a different account
    next doesn't keep receiving this one's pushes in the meantime."""
    db.execute(
        delete(DeviceToken).where(DeviceToken.token == payload.token, DeviceToken.user_id == current_user.id)
    )
    db.commit()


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
