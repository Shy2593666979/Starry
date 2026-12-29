import asyncio
import json
from datetime import timedelta
from unittest.mock import AsyncMock

import pytest
from sqlmodel import select

from starry.background.contact_policy import active_call, blocked
from starry.background.service import EngagementService
from starry.db.models import Conversation, Message, ProactiveMessage, User
from starry.db.models.engagement import CompanionContactLog as Contact
from starry.db.models.engagement import CompanionEvent as Event
from starry.db.models.games import PartyGame
from starry.db.session import Database
from starry.db.time import beijing_now
from starry.roles import role_id

pytestmark = pytest.mark.asyncio


@pytest.fixture
async def setup(tmp_path):
    db = Database(f"sqlite+aiosqlite:///{tmp_path / 'events.db'}")
    await db.initialize()
    async with db.session_factory() as s:
        user = User(phone="13800000000", password_hash="hash", role_id=role_id("girlfriend"))
        s.add(user)
        await s.flush()
        chat = Conversation(user_id=user.id, role_id=user.role_id)
        s.add(chat)
        await s.commit()
    model = AsyncMock()
    decision = AsyncMock()
    decision.decide.return_value = "SEND"
    service = EngagementService(
        db.session_factory,
        model,
        redis_url=None,
        recommendation_delay=100,
        poll_seconds=1,
        decision=decision,
    )
    now = (beijing_now() + timedelta(days=1)).replace(hour=16, minute=0, second=0, microsecond=0)
    service._companions.now = lambda: now
    yield db.session_factory, service, chat, now
    await service.close()
    await db.dispose()


async def extract(setup, quote="下周六准备去洛阳", action="CREATE", **updates):
    factory, service, chat, now = setup
    data = dict(
        action=action,
        evidence=quote,
        confirmed=True,
        event_type="travel",
        topic="洛阳旅行",
        content="去洛阳三天",
        event_time=now + timedelta(hours=1),
        next_check_at=now,
        expires_at=now + timedelta(days=3),
    )
    data.update(updates)
    service._llm.complete.return_value = json.dumps([data], default=str)
    await service._extract_events(
        dict(user_id=chat.user_id, role_id=chat.role_id, conversation_id=chat.id, user_text=quote)
    )
    service._llm.complete.return_value = "行李都准备好了吗？"
    async with factory() as s:
        return (await s.exec(select(Event).where(Event.event_type == "travel"))).one_or_none()


async def test_wish_cancel_update_and_silence(setup):
    factory, service, chat, now = setup
    assert await extract(setup, "以后有机会想去洛阳", confirmed=False) is None
    assert await extract(setup, confirmed=False) is None
    event = await extract(setup, "终于有机会去洛阳了，明天的车票都买好了")
    assert event is not None
    assert (await extract(setup)).id == event.id
    event = await extract(
        setup, "改到下周日", "UPDATE", id=event.id, event_time=now + timedelta(days=2)
    )
    assert event.event_time == now + timedelta(days=2)
    event = await extract(setup, "算了，洛阳不去了", "CANCEL", id=event.id)
    assert event.status == "cancelled"
    await service._companions.process()
    service._companions.decision.decide.assert_not_called()
    await extract(setup, "以后不要主动联系", "SILENCE")
    async with factory() as s:
        assert (await blocked(s, chat.user_id, chat.id, now, morning=True))[0] == "silenced"
    await extract(setup, "可以主动联系了", "ALLOW")
    async with factory() as s:
        assert not await blocked(s, chat.user_id, chat.id, now, morning=True)


async def test_claim_once_and_cap(setup):
    factory, service, chat, now = setup
    event = await extract(setup)
    worker = service._companions
    worker.push = AsyncMock()
    await asyncio.gather(worker.dispatch(event.id), worker.dispatch(event.id))
    worker.decision.decide.assert_awaited_once()
    worker.push.enqueue.assert_awaited_once()
    async with factory() as s:
        assert (await s.exec(select(Contact))).one().action == "sent"
        assert (await s.exec(select(ProactiveMessage))).one().conversation_id == chat.id
        assert (await s.get(Event, event.id)).follow_up_count == 1
        assert (await blocked(s, chat.user_id, chat.id, now + timedelta(minutes=119)))[
            0
        ] == "interval"
    worker.now = lambda: now + timedelta(hours=3)
    await worker.process()
    async with factory() as s:
        assert (await s.get(Event, event.id)).status == "completed"
        assert (await blocked(s, chat.user_id, chat.id, now + timedelta(hours=5)))[
            0
        ] == "partner_limit"
        assert (await blocked(s, chat.user_id, chat.id, now + timedelta(hours=17)))[
            0
        ] == "unanswered"
        s.add(
            Contact(
                user_id=chat.user_id,
                conversation_id="other",
                role_id="other",
                created_at=now - timedelta(hours=3),
                action="sent",
                reason="morning",
            )
        )
        await s.flush()
        assert (await blocked(s, chat.user_id, chat.id, now + timedelta(hours=5)))[
            0
        ] == "daily_limit"


async def test_gate_and_cancellation_during_generation(setup):
    factory, service, chat, now = setup
    event = await extract(setup)
    worker = service._companions
    async with factory() as s:
        for h in (23, 0, 7):
            assert (await blocked(s, chat.user_id, chat.id, now.replace(hour=h)))[0] == "quiet"
        s.add(PartyGame(user_id=chat.user_id, active_user_id=chat.user_id, state_json="{}"))
        await s.flush()
        assert (await blocked(s, chat.user_id, chat.id, now))[0] == "busy"
    with active_call(chat.user_id):
        await worker.dispatch(event.id)
    worker.decision.decide.assert_not_called()
    worker.now = lambda: now + timedelta(minutes=16)

    async def cancel(e):
        await extract(setup, "不用再问我了", "DISMISS", id=e.id)
        return "不能发送"

    worker.compose = cancel
    await worker.dispatch(event.id)
    async with factory() as s:
        assert (await s.get(Event, event.id)).status == "dismissed"
        assert not (await s.exec(select(ProactiveMessage))).all()


async def test_chat_during_generation_and_decision_outcomes(setup):
    factory, service, chat, now = setup
    event = await extract(setup)
    worker = service._companions

    async def reply(e):
        async with factory() as s:
            s.add(Message(role="user", content="刚回来", conversation_id=chat.id, created_at=now))
            await s.commit()
        return "不能发送"

    worker.compose = reply
    await worker.dispatch(event.id)
    async with factory() as s:
        assert (await s.exec(select(Contact))).one().reason == "recent_chat"
        assert not (await s.exec(select(ProactiveMessage))).all()
    worker.now = lambda: now + timedelta(hours=1)
    worker.decision.decide.return_value = "DELAY"
    await worker.dispatch(event.id)
    worker.now = lambda: now + timedelta(hours=2)
    worker.decision.decide.return_value = "SKIP"
    await worker.dispatch(event.id)
    async with factory() as s:
        assert (await s.get(Event, event.id)).status == "skipped"


async def test_dates_expiry_and_failed_decision(setup):
    factory, service, chat, now = setup
    worker = service._companions
    assert await extract(setup, event_time="invalid") is None
    assert await extract(setup, evidence="用户没说过的事情") is None
    date = (now + timedelta(days=1)).date().isoformat()
    event = await extract(setup, event_time=date)
    assert event.date_only
    worker.decision.decide.side_effect = TimeoutError()
    await worker.dispatch(event.id)
    assert worker.decision.decide.await_args.args[0]["event"]["event_time"] == date
    worker.now = lambda: now + timedelta(days=4)
    await worker.dispatch(event.id)
    worker.decision.decide.assert_awaited_once()
    async with factory() as s:
        assert (await s.get(Event, event.id)).status == "expired"
        assert not (await s.exec(select(ProactiveMessage))).all()


async def test_same_topic_keeps_original_chat_and_other_chat_cannot_cancel(setup):
    factory, service, chat, now = setup
    event = await extract(setup)
    async with factory() as s:
        other = Conversation(user_id=chat.user_id, role_id=role_id("boyfriend"))
        s.add(other)
        await s.commit()
    alternate = (factory, service, other, now)
    assert (await extract(alternate)).conversation_id == chat.id
    assert (await extract(alternate, "不去了", "CANCEL", id=event.id)).status == "pending"
    async with factory() as s:
        assert (await blocked(s, chat.user_id, other.id, now, morning=True))[0] == "event_first"
        s.add(
            PartyGame(
                user_id=chat.user_id, active_user_id=chat.user_id, state_json='{"paused":true}'
            )
        )
        await s.flush()
        assert not await blocked(s, chat.user_id, chat.id, now)
        (await s.get(Conversation, chat.id)).muted = True
        assert (await blocked(s, chat.user_id, chat.id, now))[0] == "unavailable"
