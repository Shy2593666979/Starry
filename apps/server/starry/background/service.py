import asyncio
import json
import logging
import time
from contextlib import suppress
from datetime import datetime
from typing import Any
from zoneinfo import ZoneInfo

from sqlalchemy.ext.asyncio import async_sessionmaker
from sqlmodel.ext.asyncio.session import AsyncSession

from starry.agent.context import build_context
from starry.agent.model_client import ModelClient, ModelMessage
from starry.background import memory_changes
from starry.background.broker import (
    BackgroundJob,
    InMemoryTaskBroker,
    RedisTaskBroker,
    TaskBroker,
)
from starry.background.companionship import CompanionScheduler
from starry.background.contact_policy import lock_user
from starry.background.events import apply_events, describe, snapshot
from starry.background.morning import MorningGreetingService
from starry.db.models import Message
from starry.db.repositories import (
    ConversationRepository,
    MemoryCheckpointRepository,
    MemoryRepository,
    RoleRepository,
    UserRepository,
)
from starry.db.repositories.memories import EventCheckpointRepository
from starry.db.time import beijing_now
from starry.prompts import (
    FOLLOW_UP_PROMPT,
    MEMORY_EXTRACTION_PROMPT,
    RECOMMENDATIONS_PROMPT,
)
from starry.prompts.companion_event_extraction import COMPANION_EVENT_EXTRACTION_PROMPT
from starry.push import PushService
from starry.services.location import LocationService
from starry.services.logging import log_event
from starry.services.weather import WeatherService
from starry.utils.assistant_text import clean_assistant_text
from starry.utils.time import format_current_time, format_message_time

logger = logging.getLogger(__name__)


class EngagementService:
    def __init__(
        self,
        session_factory: async_sessionmaker[AsyncSession],
        llm: ModelClient,
        *,
        redis_url: str | None,
        decision=None,
        recommendation_delay: int,
        poll_seconds: float,
        worker_concurrency: int = 4,
        push_service: PushService | None = None,
        timezone: str = "Asia/Shanghai",
        location: LocationService | None = None,
    ) -> None:
        self._session_factory = session_factory
        self._llm = llm
        self._broker: TaskBroker = RedisTaskBroker(redis_url) if redis_url else InMemoryTaskBroker()
        self._companions = CompanionScheduler(
            session_factory, decision, self._compose_contact, push_service, timezone
        )
        self._event_worker = None
        self._recommendation_delay = recommendation_delay
        self._poll_seconds = poll_seconds
        self._push_service = push_service
        self._timezone = timezone
        self._location = location
        self._worker: asyncio.Task[None] | None = None
        self._slots = asyncio.Semaphore(worker_concurrency)
        self._prefetch = worker_concurrency * 4
        self._active_jobs: dict[asyncio.Task, BackgroundJob] = {}
        self._user_locks: dict[str, asyncio.Lock] = {}
        self._morning = MorningGreetingService(
            session_factory, llm, location=location, push_service=push_service, timezone=timezone
        )
        self._morning_worker: asyncio.Task[None] | None = None

    async def start(self) -> None:
        if isinstance(self._broker, RedisTaskBroker):
            await self._broker.start()
        self._worker = asyncio.create_task(self._run_worker(), name="starry-background-worker")
        self._event_worker = asyncio.create_task(
            self._companions.run(), name="starry-companion-worker"
        )
        self._morning_worker = asyncio.create_task(
            self._run_morning_worker(), name="starry-morning-worker"
        )

    async def close(self) -> None:
        if self._event_worker is not None:
            self._event_worker.cancel()
            with suppress(asyncio.CancelledError):
                await self._event_worker
        if self._morning_worker is not None:
            self._morning_worker.cancel()
            with suppress(asyncio.CancelledError):
                await self._morning_worker
        if self._worker is not None:
            self._worker.cancel()
            with suppress(asyncio.CancelledError):
                await self._worker
        await self._broker.close()

    async def record_user_activity(self, user_id: str, conversation_id: str | None = None) -> str:
        key, target = await self._recommendation_target(user_id, conversation_id)
        return await self._broker.record_activity(
            key,
            recommendation_payload=(
                {"user_id": user_id, "conversation_id": target} if target else None
            ),
            recommendation_delay=self._recommendation_delay,
        )

    async def schedule_after_turn(
        self,
        *,
        user_id: str,
        conversation_id: str,
        activity_version: str,
        completed_message_id: str,
        role_id: str | None = None,
        role_name: str = "朋友",
    ) -> None:
        common = {
            "user_id": user_id,
            "conversation_id": conversation_id,
            "activity_version": activity_version,
            "role_id": role_id,
            "role_name": role_name,
        }
        await self._broker.schedule(
            "turn_extract",
            {**common, "completed_message_id": completed_message_id},
            0,
        )
        log_event(
            logger,
            logging.INFO,
            "background.scheduled",
            user_id=user_id,
            conversation_id=conversation_id,
            count=1,
        )

    async def _recommendation_target(
        self, user_id: str, conversation_id: str | None = None
    ) -> tuple[str, str | None]:
        async with self._session_factory() as session:
            repository = ConversationRepository(session, user_id)
            if conversation_id:
                conversation = await repository.get_or_create(conversation_id)
            else:
                user = await UserRepository(session).get(user_id)
                conversations = await repository.list_conversations(200)
                conversation = next(
                    (item for item in conversations if user and item.role_id == user.role_id), None
                )
        target = conversation.id if conversation else None
        return (f"{user_id}:{target}" if target else user_id), target

    async def get_recommendations(
        self, user_id: str, conversation_id: str | None = None
    ) -> list[str]:
        key, _ = await self._recommendation_target(user_id, conversation_id)
        return await self._broker.get_recommendations(key)

    async def clear_recommendations(self, user_id: str, conversation_id: str | None = None) -> None:
        key, _ = await self._recommendation_target(user_id, conversation_id)
        await self._broker.clear_recommendations(key)

    async def reset_conversation(self, user_id: str, conversation_id: str) -> None:
        await self._broker.record_activity(f"{user_id}:{conversation_id}")

    async def forget_user(self, user_id: str, conversation_ids: list[str]) -> None:
        await self._broker.forget_user(user_id, conversation_ids)
        tasks = [
            task for task, job in self._active_jobs.items() if job.payload.get("user_id") == user_id
        ]
        for task in tasks:
            task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)

    async def _run_job(self, job, lock):
        try:
            # Serialize per account: different roles also update shared user memories.
            # A waiting turn must not occupy a worker slot.
            async with lock, self._slots:
                await self._execute(job)
        except Exception as error:
            log_event(
                logger,
                logging.ERROR,
                "background.failed",
                job=job.kind,
                error_type=type(error).__name__,
            )

    def _job_finished(self, task):
        job = self._active_jobs.pop(task)
        uid = job.payload.get("user_id", "")
        if not any(item.payload.get("user_id", "") == uid for item in self._active_jobs.values()):
            self._user_locks.pop(uid, None)

    async def _run_worker(self) -> None:
        try:
            while True:
                try:
                    if len(self._active_jobs) >= self._prefetch:
                        await asyncio.wait(
                            list(self._active_jobs), return_when=asyncio.FIRST_COMPLETED
                        )
                        continue
                    job = await self._broker.pop_due()
                    if job is None:
                        await asyncio.sleep(self._poll_seconds)
                        continue
                    uid = job.payload.get("user_id", "")
                    lock = self._user_locks.setdefault(uid, asyncio.Lock())
                    task = asyncio.create_task(self._run_job(job, lock), name=f"starry-{job.kind}")
                    self._active_jobs[task] = job
                    task.add_done_callback(self._job_finished)
                except Exception as error:
                    log_event(
                        logger,
                        logging.ERROR,
                        "background.poll_failed",
                        error_type=type(error).__name__,
                    )
                    await asyncio.sleep(self._poll_seconds)
        finally:
            pending = [
                (t, j) for t, j in self._active_jobs.items() if not t.done() and not t.cancelling()
            ]
            for task, _ in pending:
                task.cancel()
            await asyncio.gather(*list(self._active_jobs), return_exceptions=True)
            # On graceful restart put interrupted work back before closing Redis.
            for task, job in pending:
                if task.cancelled():
                    await self._broker.schedule(job.kind, job.payload, 0)

    async def _run_morning_worker(self) -> None:
        while True:
            try:
                await self._morning.process()
            except asyncio.CancelledError:
                raise
            except Exception as error:
                log_event(
                    logger, logging.ERROR, "morning.scan_failed", error_type=type(error).__name__
                )
            await asyncio.sleep(30)

    async def _execute(self, job: BackgroundJob) -> None:
        started_at = time.perf_counter()
        if job.kind == "follow_up":  # Discard legacy timers already queued in Redis.
            return
        if job.kind in ("turn_extract", "memory_extract"):
            # Old Redis jobs also represent the entire completed turn.
            results = await asyncio.gather(
                self._run_extraction("memory", job.payload),
                self._run_extraction("event", job.payload),
                return_exceptions=True,
            )
            for result in results:
                if isinstance(result, BaseException):
                    raise result
        elif job.kind in ("memory_retry", "event_retry"):
            await self._run_extraction(job.kind.removesuffix("_retry"), job.payload)
        elif job.kind == "recommendations":
            if not await self._is_current(job.payload):
                return
            try:
                await self._create_recommendations(job.payload)
            except Exception:
                attempts = job.payload.get("attempts", 0)
                if attempts < 3 and await self._is_current(job.payload):
                    await self._broker.schedule(
                        "recommendations",
                        {**job.payload, "attempts": attempts + 1},
                        60 * (attempts + 1),
                    )
                raise
        log_event(
            logger,
            logging.INFO,
            "background.completed",
            job=job.kind,
            user_id=job.payload.get("user_id"),
            duration_ms=round((time.perf_counter() - started_at) * 1000),
        )

    async def _is_current(self, payload: dict[str, Any]) -> bool:
        key = f"{payload['user_id']}:{payload['conversation_id']}"
        return await self._broker.current_version(key) == payload["activity_version"]

    async def _run_extraction(self, kind, payload):
        try:
            if kind == "memory":
                await self._extract_memories(payload)
            else:
                await self._extract_events(payload)
        except Exception as error:
            attempts = payload.get("attempts", 0)
            log_event(
                logger,
                logging.WARNING,
                "background.extraction_failed",
                job=kind,
                user_id=payload["user_id"],
                attempt=attempts + 1,
                error_type=type(error).__name__,
            )
            if attempts < 3:
                await self._broker.schedule(
                    f"{kind}_retry", {**payload, "attempts": attempts + 1}, 60 * (attempts + 1)
                )
            else:
                raise

    async def _read_turn(self, payload, repository):
        now = beijing_now()
        mid = payload.get("completed_message_id")
        if mid:
            async with self._session_factory() as session:
                messages = await repository(session, payload["user_id"]).pending_messages(
                    payload["conversation_id"], mid, payload.get("role_id")
                )
            if not messages:
                return None
            transcript = "\n".join(_transcript_line(m, self._timezone, now) for m in messages)
            lines = [m.content for m in messages if m.role == "user"]
        else:
            # Older queued jobs include one completed turn inline.
            lines = [payload.get("user_text", "")]
            transcript = f"用户：{lines[0]}\n助手：{payload.get('assistant_text', '')}"
        return dict(
            transcript=transcript,
            role_name=payload.get("role_name") or "朋友",
            current_time=format_current_time(self._timezone, now),
            timezone=self._timezone,
        ), lines

    async def _still_pending(self, session, payload, repository):
        # Recheck under the user lock after inference, including clears and late retries.
        await lock_user(session, payload["user_id"])
        if not (mid := payload.get("completed_message_id")):
            return True
        return bool(
            await repository(session, payload["user_id"]).pending_messages(
                payload["conversation_id"], mid, payload.get("role_id")
            )
        )

    async def _commit_extraction(self, session, payload, repository):
        if mid := payload.get("completed_message_id"):
            await repository(session, payload["user_id"]).advance(
                payload["conversation_id"], payload.get("role_id"), mid
            )
        else:
            await session.commit()

    async def _extract_memories(self, payload: dict[str, Any]) -> None:
        turn = await self._read_turn(payload, MemoryCheckpointRepository)
        if not turn:
            return
        fields, lines = turn
        async with self._session_factory() as session:
            rows = await memory_changes.candidates(
                session, payload["user_id"], payload.get("role_id"), lines
            )
        prompt = MEMORY_EXTRACTION_PROMPT.format(**fields, memories=memory_changes.render(rows))
        raw = await self._llm.complete([ModelMessage(role="user", content=prompt)])
        items = _parse_json_list(raw, strict=True)
        saved_count = 0
        async with self._session_factory() as session:
            if not await self._still_pending(session, payload, MemoryCheckpointRepository):
                return
            saved_count = await memory_changes.apply_changes(
                session, payload["user_id"], payload.get("role_id"), lines, rows, items
            )
            await self._commit_extraction(session, payload, MemoryCheckpointRepository)
        log_event(
            logger, logging.INFO, "memory.extracted", user_id=payload["user_id"], count=saved_count
        )

    async def _extract_events(self, payload: dict[str, Any]) -> None:
        turn = await self._read_turn(payload, EventCheckpointRepository)
        if not turn:
            return
        fields, lines = turn
        async with self._session_factory() as session:
            events = await snapshot(session, payload["user_id"], payload["conversation_id"])
        prompt = COMPANION_EVENT_EXTRACTION_PROMPT.format(**fields, events=events)
        raw = await self._llm.complete([ModelMessage(role="user", content=prompt)])
        items = _parse_json_list(raw, strict=True)
        async with self._session_factory() as session:
            if not await self._still_pending(session, payload, EventCheckpointRepository):
                return
            await apply_events(
                session, payload, items, lines, beijing_now().astimezone(ZoneInfo(self._timezone))
            )
            await self._commit_extraction(session, payload, EventCheckpointRepository)

    async def _compose_contact(self, event) -> str:
        async with self._session_factory() as session:
            user = await UserRepository(session).get(event.user_id)
            if user is None:
                return ""
            user = await ConversationRepository(session, user.id).context_user(
                user, event.conversation_id
            )
            messages = await ConversationRepository(session, user.id).list_messages(
                event.conversation_id, 30
            )
            role = await RoleRepository(session).get(user.role_id)
            memories = await MemoryRepository(session, user.id).list(30, role_id=user.role_id)
        region = await self._location.current(user.id) if self._location else None
        details = describe(event)
        if region and event.event_type == "travel":
            details["用户所在地今日天气"] = await WeatherService().forecast(
                region, self._companions.now().date(), self._timezone
            )
        now = beijing_now()
        context = build_context(
            [],
            memories,
            username=user.username or "用户",
            assistant_name=user.assistant_name or "星语",
            personality=user.personality or "温柔体贴",
            role=user.role or "朋友",
            timezone=self._timezone,
            role_prompt=role.context_prompt if role else "",
            current_location=region["display"] if region else "",
            now=now,
        )
        chat_messages = [item for item in messages if item.message_type == "chat"]
        transcript = "\n".join(_transcript_line(m, self._timezone, now) for m in chat_messages)
        prompt = FOLLOW_UP_PROMPT.format(
            assistant_name=user.assistant_name or "星语",
            role_name=user.role or "朋友",
            event=json.dumps(details, ensure_ascii=False, default=str),
            transcript=transcript,
        )
        content = clean_assistant_text(
            await self._llm.complete([*context, ModelMessage(role="user", content=prompt)])
        ).strip()
        return content

    async def _create_recommendations(self, payload: dict[str, Any]) -> None:
        if not await self._is_current(payload):
            return
        async with self._session_factory() as session:
            user = await UserRepository(session).get(payload["user_id"])
            if user is None:
                return
            user = await ConversationRepository(session, user.id).context_user(
                user, payload["conversation_id"]
            )
            messages = await ConversationRepository(session, user.id).list_messages(
                payload["conversation_id"], 40
            )
            memories = await MemoryRepository(session, user.id).list(30, role_id=user.role_id)
            chat_messages = [item for item in messages if item.message_type == "chat"]
            transcript = "\n".join(f"{item.role}: {item.content}" for item in chat_messages)
            memory_text = "\n".join(item.content for item in memories)
            prompt = RECOMMENDATIONS_PROMPT.format(
                memory_text=memory_text,
                transcript=transcript,
            )
            raw = await self._llm.complete([ModelMessage(role="user", content=prompt)])
            parsed = _parse_json_list(raw)
            items = [str(item).strip()[:120] for item in parsed if isinstance(item, str)]
            if len(items) < 3:
                topic = next(
                    (item.content for item in reversed(chat_messages) if item.role == "user"),
                    "最近的话题",
                )
                items = [
                    f"帮我从「{topic[:20]}」继续挖掘一个有意思的方向",
                    "结合我的长期偏好，陪我聊聊最近最值得投入的兴趣",
                    "帮我回看最近的目标，找出最值得继续深入的线索",
                ]
            await self._broker.save_recommendations(
                f"{user.id}:{payload['conversation_id']}",
                items[:3],
                activity_version=payload["activity_version"],
            )


def _parse_json_list(raw: str, *, strict: bool = False) -> list[Any]:
    text = raw.strip()
    if text.startswith("```"):
        text = text.removeprefix("```json").removeprefix("```")
        text = text.removesuffix("```").strip()
    try:
        value = json.loads(text)
    except json.JSONDecodeError:
        if strict:
            raise
        return []
    if strict and not isinstance(value, list):
        raise ValueError("Expected an extraction array")
    return value if isinstance(value, list) else []


def _transcript_line(message: Message, timezone: str, now: datetime) -> str:
    prefix = ""
    speaker = "助手"
    if message.role == "user":
        prefix = format_message_time(message.created_at, timezone, now) + " "
        speaker = "用户"
    interrupted = "（回答被中断）" if message.status == "interrupted" else ""
    return f"{prefix}{speaker}{interrupted}：{message.content}"
