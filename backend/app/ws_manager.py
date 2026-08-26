from collections import defaultdict

from fastapi import WebSocket


class ConversationConnectionManager:
    """In-memory, single-process registry of live WebSocket connections per
    conversation. A new message (from either the WebSocket itself or the
    plain POST endpoint) is broadcast to every other socket watching that
    conversation. This is intentionally simple — it does not survive a
    process restart and does not fan out across multiple backend
    instances; a production deployment would back this with Redis pub/sub
    or similar, but that's infrastructure this project doesn't have."""

    def __init__(self) -> None:
        self._connections: dict[int, set[WebSocket]] = defaultdict(set)

    async def connect(self, conversation_id: int, websocket: WebSocket) -> None:
        await websocket.accept()
        self._connections[conversation_id].add(websocket)

    def disconnect(self, conversation_id: int, websocket: WebSocket) -> None:
        self._connections[conversation_id].discard(websocket)

    async def broadcast(self, conversation_id: int, payload: dict) -> None:
        dead: list[WebSocket] = []
        for ws in self._connections.get(conversation_id, ()):
            try:
                await ws.send_json(payload)
            except Exception:
                dead.append(ws)
        for ws in dead:
            self._connections[conversation_id].discard(ws)


conversation_connections = ConversationConnectionManager()
