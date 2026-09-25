"""Route-layer helpers shared by more than one router.

Every other `_get_*_or_404` / `_assert_*` helper is used from exactly one
router and lives there instead. These three are the exceptions: job lookup
is needed by both jobs and conversations (a job's conversation is reached
via /jobs/{id}/conversation), and the category-set helpers are needed by
both auth (signup picks a provider's services) and categories (editing them
later).
"""

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Category, Job, ProviderCategory


def get_job_or_404(db: Session, job_id: int) -> Job:
    job = db.get(Job, job_id)
    if job is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Job not found")
    return job


def replace_provider_categories(db: Session, provider_id: int, category_ids: set[int]) -> None:
    """Sets a provider's services to exactly `category_ids`.

    A full replace rather than an incremental diff, so submitting the same
    selection twice (a double-tapped Save, a retry) converges on the same
    rows instead of accumulating duplicates — provider_categories already
    has a unique (provider_id, category_id) constraint backing that up.
    """
    db.query(ProviderCategory).filter(ProviderCategory.provider_id == provider_id).delete()
    for category_id in sorted(category_ids):
        db.add(ProviderCategory(provider_id=provider_id, category_id=category_id))
    db.flush()


def validate_category_ids(db: Session, category_ids: set[int]) -> None:
    if not category_ids:
        return
    found_ids = set(
        db.scalars(select(Category.id).where(Category.id.in_(category_ids), Category.is_active))
    )
    missing = category_ids - found_ids
    if missing:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Invalid category ids: {sorted(missing)}",
        )
