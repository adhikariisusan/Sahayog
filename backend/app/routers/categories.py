from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Category, ProviderCategory, User, UserRole
from app.routers.deps import replace_provider_categories, validate_category_ids
from app.schemas import CategoryRead, ProviderCategoriesUpdate
from app.security import get_current_user

router = APIRouter(tags=["categories"])


@router.get("/categories", response_model=list[CategoryRead])
def list_categories(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Category]:
    return list(db.scalars(select(Category).where(Category.is_active).order_by(Category.sort_order)))


@router.get("/categories/{category_id}", response_model=CategoryRead)
def get_category(
    category_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Category:
    category = db.get(Category, category_id)
    if category is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Category not found")
    return category


@router.get("/users/me/categories", response_model=list[CategoryRead])
def get_my_categories(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Category]:
    return list(
        db.scalars(
            select(Category)
            .join(ProviderCategory, ProviderCategory.category_id == Category.id)
            .where(ProviderCategory.provider_id == current_user.id)
        )
    )


@router.put("/users/me/categories", response_model=list[CategoryRead])
def update_my_categories(
    payload: ProviderCategoriesUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Category]:
    if current_user.role != UserRole.PROVIDER:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only providers can set provider categories",
        )

    category_ids = set(payload.category_ids)
    validate_category_ids(db, category_ids)

    replace_provider_categories(db, current_user.id, category_ids)
    db.commit()

    return list(
        db.scalars(
            select(Category)
            .join(ProviderCategory, ProviderCategory.category_id == Category.id)
            .where(ProviderCategory.provider_id == current_user.id)
        )
    )
