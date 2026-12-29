import asyncio
import json
import logging
import time
from contextlib import suppress
from datetime import timedelta
from uuid import uuid4

from sqlalchemy.ext.asyncio import async_sessionmaker
from sqlmodel import select
from sqlmodel.ext.asyncio.session import AsyncSession

from starry.db.models import Conversation, ProactiveMessage, PushDevice, Role
from starry.db.models.groups import ChatGroup, GroupMessage
from starry.db.repositories import PushOutboxRepository
from starry.db.time import beijing_now
from starry.push.provider import PushDelivery, PushProvider, notification_frame
from starry.services.logging import log_event

logger = logging.getLogger(__name__)

RETRY_DELAYS_SECONDS = (30, 300, 1800, 7200, 21600)


class PushService:
    def __init__(
        self,
        session_factory: async_sessionmaker[AsyncSession],
        provider: PushProvider,
        *,
        poll_seconds: float,
    ) -> None:
        self._session_factory = session_factory
        self._provider = provider
        self.streams: dict[tuple[str, str], asyncio.Queue[str]] = {}
        self._poll_seconds = poll_seconds
        self._worker: asyncio.Task[None] | None = None

    @property
    def enabled(self) -> bool:
        return self._provider.enabled

    async def start(self) -> None:
        if self.enabled:
            self._worker = asyncio.create_task(self._run_worker(), name="starry-push-worker")

    async def close(self) -> None:
        if self._worker is not None:
            self._worker.cancel()
            with suppress(asyncio.CancelledError):
                await self._worker
        await self._provider.close()

    async def notify_group_topic(self, group_id: str, run_id: str) -> None:
        """One preview per completed proactive topic, never for regular replies."""
        if not self.enabled:
            return
        async with self._session_factory() as session:
            group = await session.get(ChatGroup, group_id)
            if not group or group.archived or group.muted or not group.proactive_enabled:
                return
            message = (await session.exec(
                select(GroupMessage).where(
                    GroupMessage.group_id == group_id,
                    GroupMessage.run_id == run_id,
                    GroupMessage.sender_type == "assistant",
                    GroupMessage.status == "completed",
                    GroupMessage.seq > group.last_read_seq,
                ).order_by(GroupMessage.seq.desc()).limit(1)
            )).first()
            if not message:
                return
            devices = (await session.exec(select(PushDevice).where(
                PushDevice.user_id == group.owner_id, PushDevice.active.is_(True),
                PushDevice.app_version.endswith("+portrait1"),
            ))).all()
            body = f"{message.sender_name}：{message.content[:180] or '发来一条消息'}"
            for device in devices:
                try:
                    await self._provider.send(PushDelivery(
                        request_id=uuid4().hex, client_id=device.client_id,
                        title=group.name, body=body, payload={"group_id": group.id},
                        portraits=True,
                    ))
                except Exception:
                    logger.warning("group push failed for run %s", run_id)

    async def enqueue(
        self,
        proactive: ProactiveMessage,
        title: str,
        body: str,
        *,
        session: AsyncSession | None = None,
    ) -> int:
        if not self.enabled:
            return 0
        payload = {
            "type": "proactive_message",
            "proactive_id": proactive.id,
            "message_id": proactive.message_id,
            "conversation_id": proactive.conversation_id,
            "sent_at": proactive.created_at.isoformat(),
        }

        async def enqueue_in_session(target: AsyncSession) -> int:
            conversation = await target.get(Conversation, proactive.conversation_id)
            if conversation and conversation.muted:
                return 0
            role = (
                await target.get(Role, conversation.role_id)
                if conversation and conversation.role_id
                else None
            )
            sender = title
            if role and not role.deleted:
                sender = role.nickname
                payload["role_id"] = role.id
            return await PushOutboxRepository(target).enqueue_for_user(
                user_id=proactive.user_id,
                proactive_message_id=proactive.id,
                title="星语" if sender == "Starry" else sender,
                body=body,
                payload_json=json.dumps(payload, ensure_ascii=False),
            )

        if session is None:
            async with self._session_factory() as owned_session:
                count = await enqueue_in_session(owned_session)
        else:
            count = await enqueue_in_session(session)
        log_event(
            logger,
            logging.INFO,
            "push.enqueued",
            user_id=proactive.user_id,
            message_id=proactive.message_id,
            count=count,
        )
        return count

    async def _run_worker(self) -> None:
        while True:
            try:
                processed = await self._deliver_one()
                if not processed:
                    await asyncio.sleep(self._poll_seconds)
            except asyncio.CancelledError:
                raise
            except Exception as error:
                log_event(
                    logger,
                    logging.ERROR,
                    "push.failed",
                    error_type=type(error).__name__,
                )
                await asyncio.sleep(self._poll_seconds)

    async def _deliver_one(self) -> bool:
        async with self._session_factory() as session:
            repository = PushOutboxRepository(session)
            row = await repository.next_due()
            if row is None:
                return False
            outbox, device = row
            proactive = await session.get(ProactiveMessage, outbox.proactive_message_id)
            conversation = (
                await session.get(Conversation, proactive.conversation_id) if proactive else None
            )
            if conversation and conversation.muted:
                await repository.mark_failed(outbox, outbox.attempts, "chat_muted")
                return True
            started_at = time.perf_counter()
            try:
                delivery = PushDelivery(
                    request_id=outbox.id,
                    client_id=device.client_id,
                    title=outbox.title,
                    body=outbox.body,
                    payload=json.loads(outbox.payload_json),
                    portraits=(device.app_version or "").endswith("+portrait1"),
                )
                queue = self.streams.get((outbox.user_id, device.installation_id))
                if (queue is not None and delivery.portraits and delivery.payload.get("role_id")
                        and delivery.payload.get("proactive_id") and not queue.full()):
                    queue.put_nowait(notification_frame(delivery))
                provider_id = await self._provider.send(delivery)
            except Exception as error:
                attempts = outbox.attempts + 1
                if attempts >= len(RETRY_DELAYS_SECONDS):
                    await repository.mark_failed(outbox, attempts, str(error))
                else:
                    await repository.reschedule(
                        outbox,
                        attempts,
                        beijing_now() + timedelta(seconds=RETRY_DELAYS_SECONDS[attempts - 1]),
                        str(error),
                    )
                log_event(
                    logger,
                    logging.ERROR,
                    "push.failed",
                    user_id=outbox.user_id,
                    message_id=outbox.proactive_message_id,
                    provider=device.provider,
                    attempt=attempts,
                    duration_ms=round((time.perf_counter() - started_at) * 1000),
                    error_type=type(error).__name__,
                )
                return True
            await repository.mark_sent(outbox, provider_id)
            log_event(
                logger,
                logging.INFO,
                "push.sent",
                user_id=outbox.user_id,
                message_id=outbox.proactive_message_id,
                provider=device.provider,
                attempt=outbox.attempts + 1,
                duration_ms=round((time.perf_counter() - started_at) * 1000),
            )
            return True
