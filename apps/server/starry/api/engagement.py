import asyncio
import logging
import os

from fastapi import APIRouter, Request, Response, WebSocket, WebSocketDisconnect, status
from sqlmodel import select

from starry.api.dependencies import CurrentUserDependency, SessionDependency, get_service_context
from starry.api.response import EnvelopeRoute
from starry.db.models import PushDevice
from starry.schemas.engagement import ProactiveMessageResponse, RecommendationsResponse
from starry.services import auth
from starry.services import engagement as engagement_service

router = APIRouter(tags=["engagement"], route_class=EnvelopeRoute)


@router.get("/proactive/messages", response_model=list[ProactiveMessageResponse])
async def list_proactive_messages(
    session: SessionDependency, user: CurrentUserDependency
) -> list[ProactiveMessageResponse]:
    return await engagement_service.list_proactive_messages(session=session, user=user)


@router.post("/proactive/messages/{message_id}/ack", status_code=status.HTTP_204_NO_CONTENT)
async def acknowledge_proactive_message(
    message_id: str, session: SessionDependency, user: CurrentUserDependency
) -> Response:
    await engagement_service.acknowledge_proactive_message(
        message_id=message_id, session=session, user=user
    )
    return Response(status_code=204)


@router.get("/recommendations", response_model=RecommendationsResponse)
async def get_recommendations(
    request: Request, user: CurrentUserDependency, conversation_id: str | None = None
) -> RecommendationsResponse:
    return await engagement_service.get_recommendations(
        context=get_service_context(request), user=user, conversation_id=conversation_id
    )


@router.delete("/recommendations", status_code=status.HTTP_204_NO_CONTENT)
async def clear_recommendations(
    request: Request, user: CurrentUserDependency, conversation_id: str | None = None
) -> Response:
    await engagement_service.clear_recommendations(
        context=get_service_context(request), user=user, conversation_id=conversation_id
    )
    return Response(status_code=204)


@router.websocket("/proactive/stream")
async def proactive_stream(socket: WebSocket) -> None:
    if os.getenv("STARRY_PUSH_WS") != "1":
        await socket.close(code=4404)
        return
    scheme, _, token = socket.headers.get("authorization", "").partition(" ")
    installation = socket.headers.get("x-installation-id", "")
    database = socket.app.state.database
    if scheme.lower() != "bearer" or not token or not 0 < len(installation) <= 128:
        await socket.close(code=4401)
        return

    async def owner():
        user = await auth.authenticated_user(database, token)
        if not user:
            return None
        async with database.session_factory() as session:
            return (await session.exec(select(PushDevice.user_id).where(
                PushDevice.user_id == user.id, PushDevice.active.is_(True),
                PushDevice.installation_id == installation,
                PushDevice.app_version.endswith("+portrait1"),
            ))).first()

    user_id = await owner()
    if not user_id:
        await socket.close(code=4403)
        return
    streams = socket.app.state.push.streams
    key = (user_id, installation)
    queue = asyncio.Queue(maxsize=16)
    await socket.accept()
    previous = streams.get(key)
    streams[key] = queue
    logger = logging.getLogger(__name__)
    logger.info("push.stream.open")
    if previous is not None and previous.empty():
        previous.put_nowait("")

    async def send():
        while True:
            frame = await queue.get()
            if not frame or streams.get(key) is not queue:
                return
            if await owner() != user_id or streams.get(key) is not queue:
                return
            await asyncio.wait_for(socket.send_text(frame), timeout=5)
            logger.info("push.stream.sent")

    sender = asyncio.create_task(send())
    receiver = asyncio.create_task(socket.receive())
    try:
        # One-way stream. Protocol ping/pong is handled below the ASGI layer.
        await asyncio.wait((sender, receiver), return_when=asyncio.FIRST_COMPLETED)
    finally:
        if streams.get(key) is queue:
            del streams[key]
        logger.info("push.stream.closed")
        sender.cancel()
        receiver.cancel()
        await asyncio.gather(sender, receiver, return_exceptions=True)
        try:
            await socket.close()
        except (WebSocketDisconnect, RuntimeError, OSError):
            pass
