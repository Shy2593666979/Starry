import asyncio
import json
from datetime import timedelta
from unittest.mock import AsyncMock

import pytest
from sqlmodel import select

from starry.background import memory_changes
from starry.background.service import EngagementService
from starry.db.models import Conversation, Memory, User
from starry.db.models.engagement import CompanionEvent
from starry.db.session import Database
from starry.db.time import beijing_now
from starry.roles import role_id

pytestmark = pytest.mark.asyncio


async def test_bounded_parallel_accounts_and_order():
    service = EngagementService(
        None,
        AsyncMock(),
        redis_url=None,
        worker_concurrency=4,
        poll_seconds=0.001,
        recommendation_delay=10,
    )
    active = set()
    order = []
    peak = 0
    release = asyncio.Event()
    full = asyncio.Event()
    complete = asyncio.Event()

    async def execute(job):
        nonlocal peak
        uid = job.payload["user_id"]
        assert uid not in active
        active.add(uid)
        peak = max(peak, len(active))
        order.append((uid, job.payload["turn"]))
        if len(active) == 4:
            full.set()
        try:
            await release.wait()
            await asyncio.sleep(0.01)
        finally:
            active.remove(uid)
            if len(order) == 12 and not active:
                complete.set()

    service._execute = execute
    for uid, turn in [(0, 1), (0, 2), (0, 3)] + [(i, 1) for i in range(1, 10)]:
        await service._broker.schedule(
            "turn_extract", dict(user_id=str(uid), conversation_id=str(uid), turn=turn), 0
        )
    service._worker = asyncio.create_task(service._run_worker())
    try:
        await asyncio.wait_for(full.wait(), 2)
        assert len(order) == 4
        release.set()
        await asyncio.wait_for(complete.wait(), 2)
        assert peak == 4
        assert [turn for uid, turn in order if uid == "0"] == [1, 2, 3]
    finally:
        await service.close()
    assert not service._active_jobs and not service._user_locks


async def test_cancel_all_user_jobs_and_requeue_others_on_close():
    service = EngagementService(
        None, AsyncMock(), redis_url=None, poll_seconds=0.001, recommendation_delay=10
    )
    ready = asyncio.Event()

    async def execute(job):
        if job.payload["user_id"] == "b":
            ready.set()
        await asyncio.Event().wait()

    service._execute = execute
    for uid in ("a", "a", "b"):
        await service._broker.schedule("turn_extract", dict(user_id=uid), 0)
    service._worker = asyncio.create_task(service._run_worker())
    try:
        await asyncio.wait_for(ready.wait(), 2)
        await service.forget_user("a", [])
    finally:
        await service.close()
    assert (await service._broker.pop_due()).payload["user_id"] == "b"
    assert not await service._broker.pop_due()


@pytest.fixture
async def setup(tmp_path):
    db = Database(f"sqlite+aiosqlite:///{tmp_path / 'upgrades.db'}")
    await db.initialize()
    async with db.session_factory() as session:
        u = User(phone="13800000000", password_hash="hash", role_id=role_id("girlfriend"))
        session.add(u)
        await session.flush()
        c = Conversation(user_id=u.id, role_id=u.role_id)
        session.add(c)
        await session.commit()
    service = EngagementService(
        db.session_factory, AsyncMock(), redis_url=None, poll_seconds=0.01, recommendation_delay=10
    )
    yield db.session_factory, service, dict(user_id=u.id, conversation_id=c.id, role_id=u.role_id)
    await service.close()
    await db.dispose()


async def test_correct_and_merge_only_own_memories(setup):
    factory, service, payload = setup
    uid = payload["user_id"]
    async with factory() as session:
        for text in ("在北京工作", "喜欢浅烘", "喜欢果香咖啡"):
            session.add(Memory(user_id=uid, content=text, category="preference"))
        session.add(
            Memory(
                user_id=uid, role_id=role_id("boyfriend"), scope="role", content="另一个搭子的秘密"
            )
        )
        session.add(
            Memory(user_id=uid, role_id=payload["role_id"], scope="role", content="叫我小明")
        )
        await session.commit()

    async def complete(messages):
        prompt = messages[-1].content
        assert "另一个搭子的秘密" not in prompt
        data = json.loads(prompt.split("本次请求中有效）：")[1].splitlines()[0])
        keys = {row["content"]: row["id"] for row in data}
        return json.dumps(
            [
                dict(
                    action="UPDATE",
                    id=keys["在北京工作"],
                    evidence="换到郑州工作了",
                    content="在郑州工作",
                    category="identity",
                ),
                dict(
                    action="MERGE",
                    ids=[keys["喜欢浅烘"], keys["喜欢果香咖啡"]],
                    content="喜欢果香浅烘咖啡",
                    category="preference",
                    evidence="喜欢果香浅烘咖啡",
                ),
                dict(
                    action="DELETE", id=keys["叫我小明"], explicit_forget=True, evidence="删掉昵称"
                ),
            ]
        )

    service._llm.complete = complete
    await service._extract_memories(dict(**payload, user_text="换到郑州工作了，喜欢果香浅烘咖啡"))
    async with factory() as session:
        assert set((await session.exec(select(Memory.content))).all()) == {
            "叫我小明",
            "另一个搭子的秘密",
            "在郑州工作",
            "喜欢果香浅烘咖啡",
        }


async def test_no_cross_scope_or_stale_rewrites(setup):
    factory, service, payload = setup
    uid, rid = payload["user_id"], payload["role_id"]
    async with factory() as s:
        first = Memory(user_id=uid, content="喜欢咖啡", category="preference")
        second = Memory(
            user_id=uid, role_id=rid, scope="role", content="喜欢说笑", category="preference"
        )
        s.add_all([first, second])
        await s.commit()
    async with factory() as s:
        quote = "喜欢喝茶"
        rows = {"1": first, "2": second}
        changes = [
            dict(action="MERGE", ids=["1", "2"], content=quote, evidence=quote),
            dict(action="UPDATE", id="3", content=quote, evidence=quote),
            dict(action="DELETE", id="1", explicit_forget=False, evidence=quote),
            dict(action="DELETE", id="1", explicit_forget=True, evidence="并非用户原话"),
            dict(action="DELETE", id="3", explicit_forget=True, evidence=quote),
        ]
        assert not await memory_changes.apply_changes(s, uid, rid, [quote], rows, changes)
        (await s.get(Memory, first.id)).content = "刚刚人工改过"
        await s.commit()
        assert not await memory_changes.apply_changes(
            s,
            uid,
            rid,
            [quote],
            rows,
            [dict(action="UPDATE", id="1", content=quote, evidence=quote)],
        )


async def test_forget_uses_model_intent_and_original_quote(setup):
    factory, service, payload = setup
    async with factory() as s:
        memory = Memory(user_id=payload["user_id"], content="喜欢咖啡", category="preference")
        s.add(memory)
        await s.commit()
    quote = "关于我喜欢咖啡这件事，就当我没说过吧"
    service._llm.complete.return_value = json.dumps(
        [dict(action="DELETE", id="1", explicit_forget=True, evidence=quote)]
    )
    await service._extract_memories(dict(**payload, user_text=quote))
    async with factory() as s:
        assert await s.get(Memory, memory.id) is None


async def test_life_events_and_anniversary_window(setup):
    factory, service, payload = setup
    now = beijing_now()
    day = now + timedelta(days=3)
    kinds = [
        "anniversary",
        "pet",
        "family",
        "relationship",
        "health",
        "exam",
        "concern",
        "fitness",
        "study",
        "holiday",
        "interview",
        "travel",
    ]
    items = [
        dict(
            action="CREATE",
            topic=k,
            content=k,
            event_type=k,
            evidence=k,
            confirmed=True,
            next_check_at=(now + timedelta(hours=2)).isoformat(),
            event_time=day.date().isoformat() if k != "concern" else None,
            expires_at=(day + timedelta(days=2)).isoformat(),
        )
        for k in kinds
    ]
    service._llm.complete.return_value = json.dumps(items)
    await service._extract_events(dict(**payload, user_text=" ".join(kinds)))
    async with factory() as s:
        rows = {e.event_type: e for e in (await s.exec(select(CompanionEvent))).all()}
        assert set(rows) == set(kinds)
        anniversary = rows["anniversary"]
        assert (
            anniversary.next_check_at.date() == day.date() and anniversary.next_check_at.hour == 8
        )
        assert anniversary.expires_at.date() == day.date() + timedelta(days=1)
        assert rows["concern"].expires_at <= beijing_now() + timedelta(hours=36)
