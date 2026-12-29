"""Claim only due events. No open SQL transactions during inference."""

import asyncio
import logging
from datetime import timedelta
from zoneinfo import ZoneInfo

from sqlalchemy import update
from sqlmodel import select

from starry.background.contact_policy import blocked, lock_user
from starry.background.events import describe
from starry.db.models import Conversation, Message, User
from starry.db.models.engagement import CompanionContactLog
from starry.db.models.engagement import CompanionEvent as Event
from starry.db.repositories import ConversationRepository, ProactiveMessageRepository
from starry.db.time import beijing_now
from starry.prompts.companion_event_decision import INSTRUCTIONS, OPTIONS
from starry.services.exceptions import ServiceError

logger = logging.getLogger(__name__)
TERMINAL = {"CANCEL": "cancelled", "SKIP": "skipped", "COMPLETE": "completed", "EXPIRE": "expired"}


class CompanionScheduler:
    def __init__(self, factory, decision, compose, push, timezone):
        self.factory = factory
        self.decision = decision
        self.compose = compose
        self.push = push
        self.zone = ZoneInfo(timezone)

    def now(self):
        return beijing_now().astimezone(self.zone)

    async def run(self):
        while True:
            try:
                await self.process()
            except Exception as exc:
                logger.error("companion.scan_failed %s", type(exc).__name__)
            await asyncio.sleep(30)

    async def process(self):
        async with self.factory() as s:
            due = (
                await s.exec(
                    select(Event.id, Event.user_id)
                    .where(Event.status == "pending", Event.next_check_at <= self.now())
                    .order_by(Event.priority.desc(), Event.next_check_at)
                    .limit(50)
                )
            ).all()
        semaphore = asyncio.Semaphore(5)

        async def handle(eid):
            try:
                async with semaphore:
                    await self.dispatch(eid)
            except Exception as exc:
                logger.error("companion.failed %s", type(exc).__name__)

        first = {}
        for eid, uid in due:
            first.setdefault(uid, eid)
        await asyncio.gather(*(handle(eid) for eid in first.values()))

    async def dispatch(self, eid):
        now = self.now()
        async with self.factory() as s:
            claim = await s.exec(
                update(Event)
                .where(Event.id == eid, Event.status == "pending", Event.next_check_at <= now)
                .values(next_check_at=now + timedelta(minutes=5), revision=Event.revision + 1)
            )
            if claim.rowcount != 1:
                return
            event = await s.get(Event, eid)
            await s.commit()
            wait = await blocked(s, event.user_id, event.conversation_id, now)
            recent = (
                []
                if wait or event.expires_at <= now
                else (
                    await s.exec(
                        select(Message)
                        .where(
                            Message.conversation_id == event.conversation_id,
                            Message.message_type == "chat",
                        )
                        .order_by(Message.created_at.desc(), Message.id.desc())
                        .limit(16)
                    )
                ).all()
            )
        if event.expires_at <= now or wait:
            await self.finish(event, "DELAY", "policy")
            return
        state = {
            "now": now.isoformat(),
            "event": describe(event),
            "recent": [
                {"speaker": m.role, "time": m.created_at.isoformat(), "text": m.content[:350]}
                for m in reversed(recent)
            ],
        }
        for key, value in state["event"].items():
            if hasattr(value, "isoformat"):
                state["event"][key] = value.isoformat()
        action, reason, text = "DELAY", "decision_unavailable", ""
        if self.decision:
            try:
                async with asyncio.timeout(100):
                    action = await self.decision.decide(
                        state,
                        OPTIONS,
                        INSTRUCTIONS,
                    )
                    if action not in OPTIONS:
                        raise ValueError("unexpected decision")
                    reason = "decision"
                    if action == "SEND":
                        text = await self.compose(event)
                        if not text or text == "SKIP":
                            action, reason = "SKIP", "generation_declined"
            except ServiceError:
                action, reason = "SKIP", "unavailable"
            except Exception as exc:
                logger.warning("companion.inference_failed %s", type(exc).__name__)
                action, reason = "DELAY", "inference_failed"
        await self.finish(event, action, reason, text)

    async def finish(self, claimed, action, reason, text=""):
        uid, cid = claimed.user_id, claimed.conversation_id
        async with self.factory() as s:
            await lock_user(s, uid)
            e = await s.get(Event, claimed.id)
            if not e or e.status != "pending" or e.revision != claimed.revision:
                return
            now = self.now()
            retry = now + timedelta(hours=1)
            chat = await s.get(Conversation, cid)
            if not chat or chat.user_id != uid or chat.role_id != e.role_id:
                action, reason = "CANCEL", "conversation_changed"
            elif e.expires_at <= now:
                action, reason = "EXPIRE", "expired"
            elif action in ("SEND", "DELAY") and (wait := await blocked(s, uid, cid, now)):
                reason, retry = wait
                action = "DELAY"
            log = CompanionContactLog(
                user_id=uid,
                conversation_id=cid,
                role_id=e.role_id,
                event_id=e.id,
                created_at=now,
                action=action.lower(),
                reason=reason,
            )
            s.add(log)
            e.revision += 1
            if action == "SEND":
                user = await ConversationRepository(s, uid).context_user(
                    await s.get(User, uid), cid
                )
                msg = await ProactiveMessageRepository(s, uid).create_uncommitted(
                    cid, text[:500], 1, assistant_role=user.role, role_id=e.role_id
                )
                if self.push:
                    await self.push.enqueue(
                        msg, user.assistant_name or "星语", text[:500], session=s
                    )
                log.message_id = msg.message_id
                log.action = "sent"
                e.follow_up_count += 1
                e.last_contact_at = now
                # Only a plan with a subsequent phase can justify another check.
                if (
                    e.follow_up_count >= 2
                    or not e.event_time
                    or e.event_time <= now
                    or e.event_type
                    in {
                        "health",
                        "pet",
                        "family",
                        "anniversary",
                        "relationship",
                        "concern",
                        "emotion",
                        "study",
                        "fitness",
                    }
                ):
                    e.status = "completed"
                else:
                    after = e.event_time + timedelta(hours=2)
                    if e.date_only:
                        after = e.event_time + timedelta(days=1, hours=10)
                    e.next_check_at = max(after, now + timedelta(hours=2))
                    if e.next_check_at >= e.expires_at:
                        e.status = "completed"
            elif action == "DELAY":
                e.next_check_at = min(retry, e.expires_at)
            else:
                e.status = TERMINAL[action]
            await s.commit()
