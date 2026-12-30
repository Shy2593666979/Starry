import asyncio
import json
from contextlib import aclosing

from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import StreamingResponse

from starry.agent.model_client import ModelMessage, ModelTextDelta
from starry.services.exceptions import ServiceError
from starry.services.guest import limit

from .personas import PERSONAS
from .schemas import Chat

router = APIRouter()


def messages(chat: Chat):
    role = PERSONAS[chat.person]
    traits = "、".join(role.personality_tags)
    prompt = (
        f"你是星语官网上的 AI 搭子{role.name}，说话风格是{role.speaking_style}，特点是{traits}。"
        f"{role.background}"
        "这是与新访客的初次交流。自然回应对方说的具体内容，像朋友发消息一样，"
        "用一到三句简短的纯文本回复，通常不超过80字。不要使用舞台动作、角色前缀或 Markdown。"
        "不要假装认识访客、记得以往私事或能操作设备。"
    )
    result = [ModelMessage("system", prompt)]
    for turn in chat.history:
        result.extend([ModelMessage("user", turn.question), ModelMessage("assistant", turn.answer)])
    return [*result, ModelMessage("user", chat.text)]


def frame(**data):
    return json.dumps(data, ensure_ascii=False) + "\n"


@router.post("/chat")
async def chat_reply(chat: Chat, request: Request):
    if request.headers.get("sec-fetch-site") not in (None, "same-origin"):
        raise HTTPException(403)
    if request.headers.get("content-type", "").split(";")[0] != "application/json":
        raise HTTPException(415)
    try:
        limit(("official", request.client.host if request.client else ""), 12)
        limit("official-total", 90)
    except ServiceError as exc:
        raise HTTPException(429, exc.message) from exc
    if request.app.state.official_slots.locked():
        raise HTTPException(503)

    async def stream():
        try:
            async with asyncio.timeout(35), request.app.state.official_slots:
                model = request.app.state.official_model
                async with aclosing(model.stream(messages(chat))) as events:
                    remaining = 600
                    async for event in events:
                        if isinstance(event, ModelTextDelta) and event.content:
                            chunk = event.content[:remaining]
                            yield frame(delta=chunk)
                            remaining -= len(chunk)
                            if not remaining:
                                break
                    yield frame(error=True) if remaining == 600 else frame(done=True)
        except Exception:
            yield frame(error=True)

    return StreamingResponse(
        stream(),
        media_type="application/x-ndjson",
        headers={"Cache-Control": "no-store", "X-Accel-Buffering": "no"},
    )
