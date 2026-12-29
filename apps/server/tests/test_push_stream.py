import asyncio
import json
import socket
from unittest.mock import AsyncMock

import pytest
import uvicorn
import websockets
from fastapi import FastAPI

from starry.api.engagement import router
from starry.db.models import Conversation, PushDevice, Role, User
from starry.db.repositories import AuthSessionRepository, ProactiveMessageRepository
from starry.db.session import Database
from starry.push.service import PushService


@pytest.mark.asyncio
async def test_isolated_push_streams(tmp_path, monkeypatch):
    monkeypatch.setenv("STARRY_PUSH_WS", "1")
    database = Database(f"sqlite+aiosqlite:///{tmp_path / 'streams.db'}")
    await database.initialize()
    app = FastAPI()
    app.include_router(router)
    app.state.database = database
    provider = AsyncMock()
    provider.enabled = True
    provider.send.return_value = "accepted"
    push = app.state.push = PushService(database.session_factory, provider, poll_seconds=1)
    listener = socket.socket()
    listener.bind(("127.0.0.1", 0))
    url = f"ws://127.0.0.1:{listener.getsockname()[1]}/proactive/stream"
    server = uvicorn.Server(uvicorn.Config(app, lifespan="off", log_level="error"))
    task = asyncio.create_task(server.serve(sockets=[listener]))
    clients = []
    tokens = []

    def connect(i, device):
        return websockets.connect(url, proxy=None, additional_headers={
            "Authorization": f"Bearer {tokens[i]}", "X-Installation-Id": str(device),
        })

    try:
        async with database.session_factory() as session:
            role = Role(name="Test", code="test_stream", avatar="test")
            session.add(role)
            for i in range(100):
                user = User(phone=str(13800000000 + i), password_hash="test")
                session.add(user)
                await session.flush()
                session.add(PushDevice(user_id=user.id, installation_id=str(i),
                                       client_id=str(i), provider="getui",
                                       app_version="1+portrait1"))
                tokens.append(await AuthSessionRepository(session).create(user.id))
            chat = Conversation(user_id=user.id, role_id=role.id, title="test")
            session.add(chat)
            await session.commit()
            message = await ProactiveMessageRepository(session, user.id).create(chat.id, "hi", 1)

        with pytest.raises(websockets.exceptions.InvalidStatus):
            await connect(0, 99)
        for start in range(0, 100, 10):
            clients.extend(await asyncio.gather(*(connect(i, i) for i in range(start, start + 10))))
        assert len(push.streams) == 100
        assert await push.enqueue(message, "test", "hi") == 1
        assert await push._deliver_one()
        provider.send.assert_awaited_once()
        frame = json.loads(await asyncio.wait_for(clients[99].recv(), 3))
        assert frame["event_id"] == message.id and frame["target"] == chat.id
        assert frame["kind"] == "role" and frame["body"] == "hi"
        for key in list(push.streams):
            push.streams[key].put_nowait(key[1])
        assert await asyncio.gather(*(asyncio.wait_for(c.recv(), 5) for c in clients)) == [
            str(i) for i in range(100)
        ]
        replacement = await connect(99, 99)
        clients.append(replacement)
        await asyncio.wait_for(clients[99].wait_closed(), 3)
        assert len(push.streams) == 100
        async with database.session_factory() as session:
            await AuthSessionRepository(session).delete(tokens[99])
        push.streams[user.id, "99"].put_nowait("revoked")
        await asyncio.wait_for(replacement.wait_closed(), 3)
        with pytest.raises(websockets.exceptions.ConnectionClosed):
            await replacement.recv()
    finally:
        await asyncio.gather(*(c.close() for c in clients))
        server.should_exit = True
        await task
        listener.close()
        await database.dispose()
    assert not push.streams
