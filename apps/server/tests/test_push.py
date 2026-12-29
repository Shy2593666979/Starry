import json
from pathlib import Path

import pytest
from sqlmodel import select

from starry.db.models import Conversation, PushOutbox, User
from starry.db.repositories import ProactiveMessageRepository, PushDeviceRepository
from starry.db.session import Database
from starry.push.provider import PushDelivery
from starry.push.service import PushService


class RecordingPushProvider:
    def __init__(self) -> None:
        self.deliveries: list[PushDelivery] = []

    @property
    def enabled(self) -> bool:
        return True

    async def send(self, delivery: PushDelivery) -> str:
        self.deliveries.append(delivery)
        return "provider-task-1"

    async def close(self) -> None:
        return None


@pytest.mark.asyncio
async def test_proactive_message_is_delivered_through_outbox(tmp_path: Path) -> None:
    database = Database(f"sqlite+aiosqlite:///{tmp_path / 'push.db'}")
    await database.initialize()
    provider = RecordingPushProvider()
    service = PushService(database.session_factory, provider, poll_seconds=0.01)
    try:
        async with database.session_factory() as session:
            user = User(phone="13800138003", password_hash="hash", assistant_name="Starry")
            session.add(user)
            await session.flush()
            conversation = Conversation(user_id=user.id, title="问候")
            session.add(conversation)
            await session.commit()
            await PushDeviceRepository(session).upsert(
                user_id=user.id,
                installation_id="installation-001",
                provider="getui",
                client_id="getui-client-001",
                manufacturer="Xiaomi",
                model="test-device",
                app_version="0.1.0",
            )
            proactive = await ProactiveMessageRepository(session, user.id).create(
                conversation.id,
                "早上好，今天想先做什么？",
                1,
            )

        assert await service.enqueue(proactive, "Starry", "早上好，今天想先做什么？") == 1
        # A pending notification must never follow an installation to another account.
        async with database.session_factory() as session:
            other = User(phone="13800138004", password_hash="hash")
            session.add(other)
            await session.flush()
            await PushDeviceRepository(session).upsert(
                user_id=other.id, installation_id="installation-001", provider="getui",
                client_id="getui-client-001", manufacturer=None, model=None, app_version=None,
            )
            assert not await service._deliver_one()
            await PushDeviceRepository(session).upsert(
                user_id=user.id, installation_id="installation-001", provider="getui",
                client_id="getui-client-001", manufacturer=None, model=None, app_version=None,
            )
        assert await service._deliver_one()

        assert len(provider.deliveries) == 1
        assert provider.deliveries[0].title == "星语"
        assert provider.deliveries[0].payload["conversation_id"] == conversation.id
        assert provider.deliveries[0].client_id == "getui-client-001"
        assert provider.deliveries[0].payload["message_id"] == proactive.message_id

        async with database.session_factory() as session:
            outbox = (await session.exec(select(PushOutbox))).one()
            assert outbox.status == "sent"
            assert outbox.provider_message_id == "provider-task-1"
            assert json.loads(outbox.payload_json)["type"] == "proactive_message"
    finally:
        await service.close()
        await database.dispose()


@pytest.mark.asyncio
async def test_group_notifications_respect_muting_and_read_state(tmp_path: Path) -> None:
    from starry.db.models.groups import ChatGroup, GroupMessage
    database = Database(f"sqlite+aiosqlite:///{tmp_path / 'group.db'}")
    await database.initialize()
    provider = RecordingPushProvider()
    service = PushService(database.session_factory, provider, poll_seconds=0.01)
    try:
        async with database.session_factory() as session:
            user = User(phone="13800138005", password_hash="hash")
            session.add(user)
            group = ChatGroup(owner_id=user.id, name="周末", muted=True)
            session.add(group)
            session.add(GroupMessage(group_id=group.id, run_id="run", seq=2,
                sender_type="assistant", sender_name="小晴", content="看晚霞"))
            await session.commit()
            await PushDeviceRepository(session).upsert(
                user_id=user.id, installation_id="phone-001", provider="getui",
                client_id="cid", manufacturer=None, model=None, app_version="1.0+portrait1",
            )
            await service.notify_group_topic(group.id, "run")
            assert not provider.deliveries
            group.muted = False
            await session.commit()
            await service.notify_group_topic(group.id, "run")
            group.last_read_seq = 2
            await session.commit()
            await service.notify_group_topic(group.id, "run")
            assert len(provider.deliveries) == 1
            assert provider.deliveries[0].payload == {"group_id": group.id}
    finally:
        await database.dispose()
