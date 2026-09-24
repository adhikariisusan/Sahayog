from fastapi import (
    APIRouter,
    Depends,
    HTTPException,
    Query,
    WebSocket,
    WebSocketDisconnect,
    status,
)
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Conversation, Message, NotificationType, User
from app.routers.deps import get_job_or_404
from app.schemas import ConversationRead, MessageCreate, MessageRead
from app.security import decode_access_token, get_current_user
from app.serializers import conversation_read
from app.services.chat_service import can_access_conversation, mark_conversation_read
from app.services.notification_service import mark_read, notify
from app.ws_manager import conversation_connections

router = APIRouter(tags=["conversations"])


def _get_conversation_or_404(db: Session, conversation_id: int) -> Conversation:
    conversation = db.get(Conversation, conversation_id)
    if conversation is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Conversation not found")
    return conversation


def _authorize_conversation(conversation: Conversation, user_id: int) -> None:
    if not can_access_conversation(conversation, user_id):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized for this conversation"
        )


@router.get("/users/me/conversations", response_model=list[ConversationRead])
def list_my_conversations(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[ConversationRead]:
    """Backs the Messages tab — every conversation the current user is a
    legitimate participant in, each already carrying who the other person
    is, what the job is, the agreed price and the unread count.

    All of that is resolved server-side from the accepted bid, so an inbox
    row and a chat header can name a real person instead of a job id.
    """
    conversations = list(
        db.scalars(
            select(Conversation).where(
                (Conversation.client_id == current_user.id)
                | (Conversation.provider_id == current_user.id)
            )
        )
    )
    reads = [conversation_read(db, c, current_user) for c in conversations]
    reads.sort(key=lambda c: (c.last_message_at is not None, c.last_message_at), reverse=True)
    return reads


@router.get("/conversations/{conversation_id}", response_model=ConversationRead)
def get_conversation(
    conversation_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> ConversationRead:
    """One thread, with its participants resolved. What the chat header
    reads on open and on refresh, so the name and picture at the top always
    come from the server's view of who is actually on this job."""
    conversation = _get_conversation_or_404(db, conversation_id)
    _authorize_conversation(conversation, current_user.id)
    return conversation_read(db, conversation, current_user)


@router.get("/jobs/{job_id}/conversation", response_model=ConversationRead)
def get_job_conversation(
    job_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> ConversationRead:
    """Only exists once a bid has been accepted (see
    bid_service.accept_bid) — a job with no accepted bid has no
    conversation at all, not an empty one."""
    get_job_or_404(db, job_id)
    conversation = db.scalar(select(Conversation).where(Conversation.job_id == job_id))
    if conversation is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="No conversation for this job yet"
        )
    _authorize_conversation(conversation, current_user.id)
    return conversation_read(db, conversation, current_user)


@router.get("/conversations/{conversation_id}/messages", response_model=list[MessageRead])
def list_conversation_messages(
    conversation_id: int,
    mark_read_on_open: bool = Query(default=True),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Message]:
    """The thread's history. Reading it marks the other party's messages as
    read by default — the unread dot has to clear because the user actually
    looked, and "opened the thread and fetched its messages" is what looking
    means."""
    conversation = _get_conversation_or_404(db, conversation_id)
    _authorize_conversation(conversation, current_user.id)
    messages = list(
        db.scalars(
            select(Message).where(Message.conversation_id == conversation_id).order_by(Message.created_at)
        )
    )
    if mark_read_on_open:
        if mark_conversation_read(db, conversation_id, current_user.id):
            db.commit()
        # Also clear the message notifications for this job, so opening the
        # thread doesn't leave a stale dot on the bell.
        if mark_read(
            db,
            user_id=current_user.id,
            job_id=conversation.job_id,
            types=frozenset({NotificationType.MESSAGE_RECEIVED}),
        ):
            db.commit()
    return messages


@router.post(
    "/conversations/{conversation_id}/messages", response_model=MessageRead, status_code=status.HTTP_201_CREATED
)
async def create_conversation_message(
    conversation_id: int,
    payload: MessageCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Message:
    conversation = _get_conversation_or_404(db, conversation_id)
    _authorize_conversation(conversation, current_user.id)

    message = Message(conversation_id=conversation_id, sender_id=current_user.id, body=payload.body)
    db.add(message)
    other_id = (
        conversation.provider_id if current_user.id == conversation.client_id else conversation.client_id
    )
    notify(
        db,
        user_id=other_id,
        type=NotificationType.MESSAGE_RECEIVED,
        title="New message",
        body=payload.body[:120],
        reference_id=conversation.job_id,
    )
    db.commit()
    db.refresh(message)

    # Also pushed over the REST response — this just fans it out to anyone
    # already connected via the WebSocket for the same conversation.
    await conversation_connections.broadcast(
        conversation_id,
        {
            "id": message.id,
            "conversation_id": conversation_id,
            "sender_id": current_user.id,
            "body": message.body,
            "created_at": message.created_at.isoformat(),
        },
    )
    return message


@router.websocket("/ws/conversations/{conversation_id}")
async def websocket_conversation(
    websocket: WebSocket,
    conversation_id: int,
    token: str | None = Query(default=None),
    db: Session = Depends(get_db),
) -> None:
    """Real-time chat companion to the REST endpoints above — same
    authorization rule (client or provider on the conversation's job
    only). Auth is a `?token=` query param rather than a header, since
    browsers/Flutter's web_socket_channel can't attach custom headers to
    the WebSocket handshake. In-memory fan-out only (see app/ws_manager.py
    docstring) — fine for one dev/test process, not for multiple
    instances. Uses `Depends(get_db)` rather than constructing a session
    directly, so it honors the same test-database override HTTP routes
    get — a hand-rolled `SessionLocal()` here would silently talk to the
    real dev database even during tests."""
    if token is None:
        await websocket.close(code=4401)
        return
    user = decode_access_token(token, db)
    if user is None:
        await websocket.close(code=4401)
        return

    conversation = db.get(Conversation, conversation_id)
    if conversation is None or not can_access_conversation(conversation, user.id):
        await websocket.close(code=4403)
        return

    await conversation_connections.connect(conversation_id, websocket)
    try:
        while True:
            data = await websocket.receive_json()
            body = str(data.get("body") or "").strip()
            if not body:
                continue

            message = Message(conversation_id=conversation_id, sender_id=user.id, body=body)
            db.add(message)
            other_id = conversation.provider_id if user.id == conversation.client_id else conversation.client_id
            notify(
                db,
                user_id=other_id,
                type=NotificationType.MESSAGE_RECEIVED,
                title="New message",
                body=body[:120],
                reference_id=conversation.job_id,
            )
            db.commit()
            db.refresh(message)

            await conversation_connections.broadcast(
                conversation_id,
                {
                    "id": message.id,
                    "conversation_id": conversation_id,
                    "sender_id": user.id,
                    "body": body,
                    "created_at": message.created_at.isoformat(),
                },
            )
    except WebSocketDisconnect:
        pass
    finally:
        conversation_connections.disconnect(conversation_id, websocket)
