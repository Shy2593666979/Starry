import json

import httpx
import pytest

from starry.config import Settings
from starry.push.provider import GetuiPushProvider, PushDelivery


@pytest.mark.asyncio
async def test_getui_notification_opens_app_and_reuses_auth_token() -> None:
    settings = Settings()
    settings.push.getui.app_id = "test-app"
    settings.push.getui.app_key = "test-key"
    settings.push.getui.master_secret = "test-secret"
    requests: list[httpx.Request] = []

    def respond(request: httpx.Request) -> httpx.Response:
        requests.append(request)
        if request.url.path.endswith("/auth"):
            return httpx.Response(200, json={
                "code": 0,
                "data": {"token": "test-token", "expire_time": 9999999999999},
            })
        assert request.headers["token"] == "test-token"
        body = json.loads(request.content)
        assert "push_channel" not in body
        assert body["audience"]["cid"] == ["test-client"]
        assert body["push_message"]["notification"] == {
            "title": "甜甜",
            "body": "今天过得怎么样？",
            "channel_id": "starry_companion",
            "channel_name": "星语陪伴消息",
            "channel_level": 4,
            "click_type": "startapp",
        }
        return httpx.Response(200, json={"code": 0, "data": {"task-1": {}}})

    provider = GetuiPushProvider(settings)
    await provider._client.aclose()
    provider._client = httpx.AsyncClient(transport=httpx.MockTransport(respond))
    delivery = PushDelivery(
        request_id="request-1",
        client_id="test-client",
        title="甜甜",
        body="今天过得怎么样？",
        payload={"type": "proactive_message"},
    )
    try:
        delivery.payload["conversation_id"] = "chat-123"
        message = provider._online_notification(delivery)
        assert message["click_type"] == "intent"
        assert "S.xingyu_conversation=chat-123;end" in str(message["intent"])
        assert message["notify_id"] == provider._online_notification(delivery)["notify_id"]
        delivery.payload["conversation_id"] = "chat;S.other=invalid"
        assert "intent" not in provider._online_notification(delivery)
        assert await provider.send(delivery) == "task-1"
        assert await provider.send(delivery) == "task-1"
        assert sum(request.url.path.endswith("/auth") for request in requests) == 1
    finally:
        await provider.close()


@pytest.mark.parametrize(("payload", "kind", "portrait"), [
    ({"role_id": "partner", "conversation_id": "chat"}, "role", "partner"),
    ({"group_id": "lounge"}, "group", "lounge"),
    ({}, "system", ""),
])
@pytest.mark.asyncio
async def test_portraits_are_local_references_only(payload, kind, portrait):
    settings = Settings()
    settings.push.getui.app_id = "demo"
    settings.push.getui.app_key = "key"
    settings.push.getui.master_secret = "secret"
    provider = GetuiPushProvider(settings)
    try:
        push = provider._push_message(PushDelivery(
            "task", "cid", "暖暖", "消息" * 500, payload, portraits=True,
        ))
        assert list(push) == ["transmission"]
        data = json.loads(push["transmission"])
        assert data["kind"] == kind and data["portrait"] == portrait
        assert data["target"] == payload.get("group_id", payload.get("conversation_id", "task"))
        assert len(push["transmission"].encode()) < 3072
    finally:
        await provider.close()
