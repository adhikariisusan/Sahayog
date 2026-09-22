"""Password reset via a user's two chosen security-question answers — an
optional path with no SMTP dependency, alongside the emailed-code flow in
password_reset_service.py. Weaker than the emailed code by nature: the
client has to be told which questions to prompt for, so this path can't be
made fully anti-enumeration-safe the way the email flow is — see
questions_for_reset's docstring for exactly where that shows up.
"""

import datetime

from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app.models import SecurityQuestion, User, UserSecurityAnswer
from app.security import hash_password, verify_password

_REQUIRED_ANSWER_COUNT = 2
_MAX_FAILED_ATTEMPTS = 5
_LOCKOUT_MINUTES = 30


class SecurityQuestionsNotAllowedError(Exception):
    """Setting up, or resetting via, security questions isn't legal right
    now (HTTP 400, or 404 for "nothing to reset with" at the route)."""


def normalize_answer(answer: str) -> str:
    # "Kathmandu" and "kathmandu " have to match — capitalization and
    # trailing whitespace drift is the single most common real-world
    # failure of security-question systems, not a meaningful security
    # signal worth being strict about.
    return answer.strip().lower()


def _now() -> datetime.datetime:
    # Naive UTC, matching every other datetime column in this schema.
    return datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)


def list_active_questions(db: Session) -> list[SecurityQuestion]:
    return list(
        db.scalars(
            select(SecurityQuestion)
            .where(SecurityQuestion.is_active.is_(True))
            .order_by(SecurityQuestion.sort_order)
        )
    )


def set_answers(db: Session, user: User, answers: list[tuple[int, str]]) -> None:
    """Replaces the user's whole set of security-question answers.
    `answers` must be exactly `_REQUIRED_ANSWER_COUNT` (question_id,
    answer) pairs, over distinct, currently-active questions."""
    if len(answers) != _REQUIRED_ANSWER_COUNT:
        raise SecurityQuestionsNotAllowedError(f"Choose exactly {_REQUIRED_ANSWER_COUNT} questions")

    question_ids = [question_id for question_id, _ in answers]
    if len(set(question_ids)) != len(question_ids):
        raise SecurityQuestionsNotAllowedError("Choose two different questions")

    valid_ids = set(
        db.scalars(
            select(SecurityQuestion.id).where(
                SecurityQuestion.id.in_(question_ids), SecurityQuestion.is_active.is_(True)
            )
        )
    )
    if valid_ids != set(question_ids):
        raise SecurityQuestionsNotAllowedError("One of those questions isn't available")

    db.execute(delete(UserSecurityAnswer).where(UserSecurityAnswer.user_id == user.id))
    for question_id, answer in answers:
        db.add(
            UserSecurityAnswer(
                user_id=user.id,
                question_id=question_id,
                answer_hash=hash_password(normalize_answer(answer)),
            )
        )
    db.commit()


def questions_for_reset(db: Session, email: str) -> list[SecurityQuestion] | None:
    """The questions a client should prompt for, or None if there's
    nothing to reset with — no such account, or that account never set
    security questions up. Unlike the emailed-code flow, this can't be
    made to look identical either way: the caller has to be told which
    questions to actually render, and that alone reveals whether this
    path is available for the given email. An accepted, inherent
    limitation of a security-question system, not a shortcut taken here.
    """
    user = db.scalar(select(User).where(User.email == email))
    if user is None:
        return None
    questions = list(
        db.scalars(
            select(SecurityQuestion)
            .join(UserSecurityAnswer, UserSecurityAnswer.question_id == SecurityQuestion.id)
            .where(UserSecurityAnswer.user_id == user.id)
            .order_by(SecurityQuestion.id)
        )
    )
    return questions if len(questions) == _REQUIRED_ANSWER_COUNT else None


def confirm_security_reset(
    db: Session, email: str, answers: dict[int, str], new_password: str
) -> User:
    """Verifies both answers and, if correct, sets the new password.
    `answers` maps question_id -> the answer typed back.

    Raises the same generic message for a wrong answer, a missing
    account, or questions never having been set up — see
    questions_for_reset's docstring for why the *first* step of this flow
    already can't hide account existence the way the email flow does; this
    step doesn't make that any worse.

    Failed attempts accumulate into a time-windowed lockout
    (`User.security_reset_locked_until`), not a hard permanent cap: a
    wrong answer doesn't come with a fresh code to retry with the way an
    emailed one does, so permanently locking the path would brick a
    legitimate account with no way back in.
    """
    generic_error = SecurityQuestionsNotAllowedError("Those answers don't match our records.")

    user = db.scalar(select(User).where(User.email == email))
    if user is None:
        raise generic_error

    if user.security_reset_locked_until is not None and user.security_reset_locked_until > _now():
        raise SecurityQuestionsNotAllowedError("Too many wrong attempts. Please try again later.")

    stored = list(db.scalars(select(UserSecurityAnswer).where(UserSecurityAnswer.user_id == user.id)))
    if len(stored) != _REQUIRED_ANSWER_COUNT or set(answers.keys()) != {a.question_id for a in stored}:
        raise generic_error

    all_correct = all(
        verify_password(normalize_answer(answers[a.question_id]), a.answer_hash) for a in stored
    )
    if not all_correct:
        user.security_reset_failed_attempts += 1
        if user.security_reset_failed_attempts >= _MAX_FAILED_ATTEMPTS:
            user.security_reset_locked_until = _now() + datetime.timedelta(minutes=_LOCKOUT_MINUTES)
            user.security_reset_failed_attempts = 0
        db.commit()
        raise generic_error

    user.hashed_password = hash_password(new_password)
    user.security_reset_failed_attempts = 0
    user.security_reset_locked_until = None
    db.commit()
    db.refresh(user)
    return user
