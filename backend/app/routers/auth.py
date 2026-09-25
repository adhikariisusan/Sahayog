from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import CoinWallet, SecurityQuestion, User
from app.routers.deps import replace_provider_categories, validate_category_ids
from app.schemas import (
    GoogleCompleteRegistrationRequest,
    GoogleSignInRequest,
    GoogleSignInResponse,
    LoginRequest,
    PasswordResetConfirmRequest,
    PasswordResetRequest,
    RegisterRequest,
    SecurityQuestionRead,
    SecurityQuestionResetConfirmRequest,
    SecurityQuestionResetRequest,
    SetSecurityAnswersRequest,
    TokenResponse,
)
from app.security import (
    create_access_token,
    create_google_signup_token,
    decode_google_signup_token,
    get_current_user,
    hash_password,
    verify_password,
)
from app.services.email_service import EmailNotConfiguredError, EmailSendError
from app.services.google_auth_service import (
    GoogleSignInNotConfiguredError,
    InvalidGoogleTokenError,
    verify_google_id_token,
)
from app.services.password_reset_service import (
    PasswordResetNotAllowedError,
    confirm_reset,
    request_reset,
)
from app.services.security_question_service import (
    SecurityQuestionsNotAllowedError,
    confirm_security_reset,
    list_active_questions,
    questions_for_reset,
    set_answers,
)

router = APIRouter(tags=["auth"])


@router.post("/register", response_model=TokenResponse, status_code=status.HTTP_201_CREATED)
def register(payload: RegisterRequest, db: Session = Depends(get_db)) -> TokenResponse:
    existing = db.scalar(select(User).where(User.email == payload.email))
    if existing is not None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email already registered")

    user = User(
        email=payload.email,
        full_name=payload.full_name,
        phone_number=payload.phone_number,
        role=payload.role,
        avatar_url=payload.avatar_url,
        hashed_password=hash_password(payload.password),
    )
    db.add(user)
    db.flush()
    db.add(CoinWallet(user_id=user.id, balance=0))

    # A provider registers the services they offer as part of signing up, so
    # their very first job feed is already ranked for their trade. Silently
    # ignored for a CLIENT, who has no services.
    if payload.category_ids:
        validate_category_ids(db, set(payload.category_ids))
        replace_provider_categories(db, user.id, set(payload.category_ids))

    db.commit()

    return TokenResponse(access_token=create_access_token(user.email, user.role))


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)) -> TokenResponse:
    user = db.scalar(select(User).where(User.email == payload.email))
    if user is None or not verify_password(payload.password, user.hashed_password):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Incorrect email or password")

    return TokenResponse(access_token=create_access_token(user.email, user.role))


@router.post("/auth/password-reset/request")
def request_password_reset(payload: PasswordResetRequest, db: Session = Depends(get_db)) -> dict[str, str]:
    """Always reports success, regardless of whether the email actually has
    an account — see password_reset_service.request_reset for why."""
    try:
        request_reset(db, payload.email)
    except EmailNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc)) from exc
    except EmailSendError as exc:
        raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc
    return {"detail": "If that email has an account, a reset code was sent."}


@router.post("/auth/password-reset/confirm", response_model=TokenResponse)
def confirm_password_reset(
    payload: PasswordResetConfirmRequest, db: Session = Depends(get_db)
) -> TokenResponse:
    """Sets the new password and logs the account in immediately — same
    shape as /login and /register, so the client doesn't need a separate
    round trip just to end up signed in after resetting."""
    try:
        user = confirm_reset(db, payload.email, payload.code, payload.new_password)
    except PasswordResetNotAllowedError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    return TokenResponse(access_token=create_access_token(user.email, user.role))


@router.get("/security-questions", response_model=list[SecurityQuestionRead])
def list_security_questions(db: Session = Depends(get_db)) -> list[SecurityQuestion]:
    """The catalog a user picks two from when setting up account recovery
    (PUT /users/me/security-questions). No auth required — this is public,
    non-identifying data (the possible questions, not anyone's answers)."""
    return list_active_questions(db)


@router.put("/users/me/security-questions", status_code=status.HTTP_204_NO_CONTENT)
def set_my_security_answers(
    payload: SetSecurityAnswersRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> None:
    """Sets, or replaces, the two security-question answers this account
    recovers with — entirely optional; an account that never calls this
    simply has no self-serve recovery via /auth/password-reset/security-questions/*."""
    try:
        set_answers(db, current_user, [(a.question_id, a.answer) for a in payload.answers])
    except SecurityQuestionsNotAllowedError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc


@router.post("/auth/password-reset/security-questions/start", response_model=list[SecurityQuestionRead])
def start_security_question_reset(
    payload: SecurityQuestionResetRequest, db: Session = Depends(get_db)
) -> list[SecurityQuestion]:
    """The two questions to prompt for. Unlike POST /auth/password-reset/
    request, this can't hide whether the email has an account with
    security questions set up — see questions_for_reset's docstring."""
    questions = questions_for_reset(db, payload.email)
    if questions is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No account found, or security questions aren't set up for it.",
        )
    return questions


@router.post("/auth/password-reset/security-questions/confirm", response_model=TokenResponse)
def confirm_security_question_reset(
    payload: SecurityQuestionResetConfirmRequest, db: Session = Depends(get_db)
) -> TokenResponse:
    """Same idea as /auth/password-reset/confirm: sets the new password and
    logs the account in immediately."""
    try:
        user = confirm_security_reset(
            db,
            payload.email,
            {a.question_id: a.answer for a in payload.answers},
            payload.new_password,
        )
    except SecurityQuestionsNotAllowedError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    return TokenResponse(access_token=create_access_token(user.email, user.role))


@router.post("/auth/google", response_model=GoogleSignInResponse)
def google_sign_in(payload: GoogleSignInRequest, db: Session = Depends(get_db)) -> GoogleSignInResponse:
    """Verifies the Google ID token and either logs an existing account in
    directly, or hands back a short-lived signup_token for
    /auth/google/complete-registration — role is picked at signup and never
    editable afterward (see UserProfileUpdate), so a brand-new user still
    needs that one extra step, same as email/password registration."""
    try:
        claims = verify_google_id_token(payload.id_token)
    except GoogleSignInNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc)) from exc
    except InvalidGoogleTokenError as exc:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail=str(exc)) from exc

    user = db.scalar(select(User).where(User.email == claims["email"]))
    if user is not None:
        # Google has already verified they own this email, so an existing
        # password account with the same address is safe to log straight
        # into — no separate "link your account" step needed.
        return GoogleSignInResponse(
            needs_registration=False, access_token=create_access_token(user.email, user.role)
        )

    return GoogleSignInResponse(
        needs_registration=True,
        signup_token=create_google_signup_token(claims["email"], claims["full_name"], claims["avatar_url"]),
        full_name=claims["full_name"],
        avatar_url=claims["avatar_url"],
    )


@router.post(
    "/auth/google/complete-registration", response_model=TokenResponse, status_code=status.HTTP_201_CREATED
)
def google_complete_registration(
    payload: GoogleCompleteRegistrationRequest, db: Session = Depends(get_db)
) -> TokenResponse:
    signup_claims = decode_google_signup_token(payload.signup_token)
    if signup_claims is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Google sign-up session expired. Please try again."
        )

    email = signup_claims["email"]
    existing = db.scalar(select(User).where(User.email == email))
    if existing is not None:
        # Someone else finished registering with this email in the window
        # between /auth/google and this call — treat exactly like the
        # password-registration race in register() above.
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email already registered")

    user = User(
        email=email,
        full_name=signup_claims["full_name"],
        phone_number=payload.phone_number,
        role=payload.role,
        avatar_url=signup_claims["avatar_url"],
        hashed_password=None,
    )
    db.add(user)
    db.flush()
    db.add(CoinWallet(user_id=user.id, balance=0))

    if payload.category_ids:
        validate_category_ids(db, set(payload.category_ids))
        replace_provider_categories(db, user.id, set(payload.category_ids))

    db.commit()

    return TokenResponse(access_token=create_access_token(user.email, user.role))
