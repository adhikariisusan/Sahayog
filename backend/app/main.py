from fastapi import Depends, FastAPI, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Bid, Job, JobStatus, User, UserRole
from app.schemas import (
    BidCreate,
    BidRead,
    JobCreate,
    JobRead,
    JobTransitionRequest,
    LoginRequest,
    RegisterRequest,
    TokenResponse,
)
from app.security import create_access_token, get_current_user, hash_password, verify_password
from app.services.job_service import InvalidJobTransitionError, transition_job_status

app = FastAPI(title="Sahayog API")


def _require_role(user: User, role: UserRole) -> None:
    if user.role != role:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=f"Only {role.value.lower()}s can do this",
        )


def _get_job_or_404(db: Session, job_id: int) -> Job:
    job = db.get(Job, job_id)
    if job is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Job not found")
    return job


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/register", response_model=TokenResponse, status_code=status.HTTP_201_CREATED)
def register(payload: RegisterRequest, db: Session = Depends(get_db)) -> TokenResponse:
    existing = db.scalar(select(User).where(User.email == payload.email))
    if existing is not None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email already registered")

    user = User(
        email=payload.email,
        full_name=payload.full_name,
        role=payload.role,
        hashed_password=hash_password(payload.password),
    )
    db.add(user)
    db.commit()

    return TokenResponse(access_token=create_access_token(user.email, user.role))


@app.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)) -> TokenResponse:
    user = db.scalar(select(User).where(User.email == payload.email))
    if user is None or not verify_password(payload.password, user.hashed_password):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Incorrect email or password")

    return TokenResponse(access_token=create_access_token(user.email, user.role))


@app.get("/jobs", response_model=list[JobRead])
def list_jobs(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Job]:
    return list(db.scalars(select(Job)))


@app.get("/jobs/{job_id}/bids", response_model=list[BidRead])
def list_job_bids(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Bid]:
    _get_job_or_404(db, job_id)
    return list(db.scalars(select(Bid).where(Bid.job_id == job_id)))


@app.get("/users/me/jobs", response_model=list[JobRead])
def list_my_jobs(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Job]:
    return list(db.scalars(select(Job).where(Job.client_id == current_user.id)))


@app.post("/jobs", response_model=JobRead, status_code=status.HTTP_201_CREATED)
def create_job(
    payload: JobCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Job:
    _require_role(current_user, UserRole.CLIENT)

    job = Job(title=payload.title, description=payload.description, client_id=current_user.id)
    db.add(job)
    db.commit()
    db.refresh(job)
    return job


@app.post("/jobs/{job_id}/bids", response_model=BidRead, status_code=status.HTTP_201_CREATED)
def create_bid(
    job_id: int,
    payload: BidCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Bid:
    _require_role(current_user, UserRole.PROVIDER)
    job = _get_job_or_404(db, job_id)

    if job.status not in (JobStatus.PUBLISHED, JobStatus.BIDS_RECEIVED):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Job is not open for bids")

    bid = Bid(job_id=job.id, provider_id=current_user.id, amount=payload.amount)
    db.add(bid)

    if job.status == JobStatus.PUBLISHED:
        transition_job_status(job, JobStatus.BIDS_RECEIVED)

    db.commit()
    db.refresh(bid)
    return bid


@app.post("/jobs/{job_id}/transitions", response_model=JobRead)
def transition_job(
    job_id: int,
    payload: JobTransitionRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Job:
    job = _get_job_or_404(db, job_id)

    if current_user.role != UserRole.CLIENT or job.client_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the job's client can change its status",
        )

    try:
        transition_job_status(job, payload.target_status)
    except InvalidJobTransitionError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    db.commit()
    db.refresh(job)
    return job
