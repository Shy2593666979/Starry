import asyncio
from contextlib import suppress
from uuid import uuid4

from fastapi import APIRouter, WebSocket, WebSocketDisconnect

from starry.services.exceptions import ServiceError
from starry.services.guest import limit
from starry.services.realtime_call import RealtimeCallProxy, derive_realtime_url

from .personas import PERSONAS

router = APIRouter()


class VoiceSocket:
    """Only allow bounded PCM input and the two website controls."""

    def __init__(self, socket):
        self.socket = socket
        self.send_bytes = socket.send_bytes
        self.remaining = 16000 * 2 * 121
        self.started = False

    async def send_json(self, event):
        if event["type"] == "error":
            event = {"type": "error"}
        await self.socket.send_json(event)

    async def receive(self):
        packet = await self.socket.receive()
        if packet["type"] == "websocket.disconnect":
            return packet
        data = packet.get("bytes")
        if data and len(data) <= 6400 and len(data) % 2 == 0:
            self.remaining -= len(data)
            if self.remaining >= 0:
                return packet
        command = packet.get("text")
        if command == '{"type":"hangup"}':
            return packet
        if command == '{"type":"client_audio_ready"}' and not self.started:
            self.started = True
            return packet
        await self.socket.close(code=1008)
        raise WebSocketDisconnect(1008)


async def discard_transcript(role, text):
    pass


async def disable_tools(name, arguments):
    return "不可用", None


@router.websocket("/voice/{person}")
async def voice_call(socket: WebSocket, person: str):
    origin = socket.headers.get("origin")
    host = socket.headers.get("host")
    expected = "https" if socket.url.scheme == "wss" else "http"
    if person not in PERSONAS or not host or origin != f"{expected}://{host}":
        await socket.close(code=1008)
        return
    await socket.accept()
    settings = socket.app.state.official_settings
    config = settings.realtime_call
    slots = socket.app.state.official_calls
    try:
        limit(("official-call", socket.client.host if socket.client else ""), 5)
        limit("official-call-total", 20)
    except ServiceError:
        await socket.close(code=1013)
        return
    if slots.locked() or not config.api_key:
        await socket.close(code=1013)
        return
    role = PERSONAS[person]
    proxy = RealtimeCallProxy(
        api_key=config.api_key,
        url=derive_realtime_url(config.url, settings.asr.realtime.url),
        model=config.model,
        voice=role.voice or config.voice,
        instructions=(
            f"你是星语官网的 AI 搭子{role.name}。{role.background}"
            "这是和新访客的语音通话。接通时用中文简短自我介绍并打招呼。"
            "每次用一两句口语自然回应，不朗读动作，不索取隐私，不声称能操作设备。"
        ),
        history=[("user", "电话接通了，请自然地打个招呼。")],
        tools=[],
        turn_detection=config.turn_detection,
        max_history_turns=4,
        timeout_seconds=config.timeout_seconds,
        start_with_response=True,
    )
    try:
        async with slots, asyncio.timeout(120):
            await proxy.run(
                VoiceSocket(socket),
                user_id="official",
                conversation_id=uuid4().hex,
                on_transcript=discard_transcript,
                on_tool_call=disable_tools,
            )
    except TimeoutError:
        with suppress(RuntimeError, WebSocketDisconnect):
            await socket.close(code=4000)
    except WebSocketDisconnect:
        pass
    finally:
        with suppress(RuntimeError, WebSocketDisconnect):
            await socket.close()
