import json
import re
from datetime import timedelta

from starry.agent.model_client import ModelMessage, ModelTextDelta, ModelToolCall, ModelToolCalls
from starry.agent.runtime import AgentRuntime
from starry.db.models import User
from starry.db.models.conversations import Message
from starry.db.time import beijing_now
from starry.services.chat_runs import ChatRunService
from starry.tools.base import ToolContext
from starry.tools.nearby_search import NearbySearchTool, PlaceSnapshot, card
from starry.tools.registry import ToolRegistry
from starry.utils.speech_text import spoken_text
from starry.utils.stickers.content import preview_content
from tests.api_support import api_payload
from tests.test_api import client as base_client

client = base_client


class Model:
    landmark = "北京站"

    async def stream(self, messages, tools=None):
        if messages[-1].role != "tool":
            yield ModelToolCalls(
                (
                    ModelToolCall(
                        "x",
                        "nearby_search",
                        json.dumps(dict(keyword="餐厅", landmark=self.landmark)),
                    ),
                )
            )
            return
        result = json.loads(messages[-1].content)
        assert len(result["places"]) == 1
        assert result["places"][0]["card"] == "[[place:poi_1]]"
        yield ModelTextDelta("试试这家。[[pl")
        yield ModelTextDelta("ace:poi_1]][[place:poi_1]][[place:unknown]]")


def test_nearby(client, monkeypatch):
    state = client.app.state
    maps = state.services.maps
    monkeypatch.setattr(maps, "_limit", lambda uid: None)

    async def provider(path, params, version="v3"):
        if path == "assistant/coordinate/convert":
            assert params == {"locations": "115.98,39.98", "coordsys": "gps"}
            return {"locations": "116,40"}
        if path == "geocode/geo":
            return {"geocodes": [dict(location="116,40", level="兴趣点")]}
        assert path == "place/around" and version == "v5"
        assert params["location"] == "116,40"
        item = dict(
            name="小馆",
            address="大街1号",
            location="116.001,40",
            distance="100",
            type="餐饮服务;中餐厅",
            business=dict(rating="4.6", cost="42.00", tel="010-12345678"),
            photos=[
                dict(url="http://store.is.autonavi.com/a"),
                dict(url="https://wrong.example/a"),
            ],
        )
        return {"pois": [{}, item, item]}

    monkeypatch.setattr(maps, "_json", provider)
    tool = NearbySearchTool(maps)
    registry = ToolRegistry([tool])
    runtime = AgentRuntime(
        Model(), registry, assistant_name="Starry", persona="温柔", timezone="Asia/Shanghai"
    )
    state.runtime = runtime
    state.chat_runs = ChatRunService(state.database.session_factory, runtime)
    events = [
        json.loads(line)
        for line in client.post(
            "/api/v1/chat/stream", json={"content": "北京站附近的餐厅"}
        ).text.splitlines()
    ]
    conv = events[0]["conversation_id"]
    msgs = api_payload(client.get(f"/api/v1/conversations/{conv}/messages"))
    text = "".join(m["content"] for m in msgs if m["role"] == "assistant")
    assert spoken_text(text) == "试试这家。"
    assert text.count("[[place:") == 1 and "[地点]" in preview_content(text)
    uid = re.search(r"\[\[place:([\w-]+)\]\]", text)[1]
    url = "/api/v1/locations/places/" + uid
    d = api_payload(client.get(url))
    assert d["price"] == "42" and d["photos"] == ["https://store.is.autonavi.com/a"]

    async def check():
        async with state.database.session_factory() as session:
            owner = (await session.get(PlaceSnapshot, uid)).user_id
            user = await session.get(User, owner)
            ctx = ToolContext(session, user, "Asia/Shanghai", conv)
            assert "发送具体位置" in (await tool.run(ctx, "餐厅")).content
            msg = Message(
                conversation_id=conv,
                role="user",
                message_type="location",
                content="位置",
                location_json=json.dumps(
                    dict(name="测试", longitude=116, latitude=40, precision="point")
                ),
            )
            session.add(msg)
            await session.flush()
            result = json.loads((await tool.run(ctx, "餐厅")).content)
            assert result["center"] == "测试"
            msg.created_at = beijing_now() - timedelta(hours=1)
            await session.flush()
            assert "发送具体位置" in (await tool.run(ctx, "餐厅")).content
            await session.rollback()
        service = state.services.group_chat
        monkeypatch.setattr(service, "model", Model())
        service.route_tools = registry
        reply = "".join(
            [
                e.content
                async for e in service.speaking.route_stream(
                    [ModelMessage(role="user", content="餐厅")], owner
                )
            ]
        )
        assert reply.count("[[place:") == 1 and spoken_text(reply) == "试试这家。"

    client.portal.call(check)
    monkeypatch.setattr(Model, "landmark", "")
    fix = dict(status="ok", longitude=115.98, latitude=39.98)
    response = client.post(
        "/api/v1/chat/stream",
        json={"content": "附近餐厅", "nearby_origin": fix, "conversation_id": conv},
    )
    assert response.status_code == 200
    history = api_payload(client.get(f"/api/v1/conversations/{conv}/messages"))
    sent = next(m for m in history if m["content"] == "附近餐厅")
    assert not sent.get("location") and sent["message_type"] == "chat"
    other = next(
        match
        for m in history
        for match in re.findall(r"\[\[place:([\w-]+)\]\]", m["content"])
        if match != uid
    )
    saved = api_payload(client.get(f"/api/v1/locations/places/{other}"))
    assert saved["origin"] == {"source": "device", "name": "当前位置"}
    assert saved["distance"] == 100
    assert "115.98" not in response.text
    token = api_payload(
        client.post(
            "/api/v1/auth/register", json={"phone": "13800138001", "password": "password123"}
        )
    )["access_token"]
    assert client.get(url, headers={"Authorization": "Bearer " + token}).status_code == 404


def test_no_housing_cost():
    d = card(
        dict(
            name="小区",
            location="116,40",
            distance=22,
            type="商务住宅;住宅区",
            business=dict(cost="83285.00", opentime_today="全天"),
        ),
        {},
    )
    assert d["price"] is None and not d["hours"] and not d["photos"]


def test_device_origin_is_transient_and_scoped():
    import asyncio
    from types import SimpleNamespace

    from starry.schemas.group_chat import GroupSend
    from starry.services.nearby_context import device_origin, nearby_context
    from starry.tools.nearby_search import center

    payload = GroupSend(
        client_message_id="group-fix-01", content="附近餐厅", nearby_origin={"status": "denied"}
    )
    assert "nearby_origin" not in payload.model_dump()

    async def check():
        ctx = SimpleNamespace(user=SimpleNamespace(id="a"), group_id="g")
        assert device_origin("b") is None
        result = await NearbySearchTool(SimpleNamespace(_limit=lambda _: None)).run(ctx, "餐厅")
        assert "精确定位" in result.content

        async def geo(path, params):
            assert path == "geocode/geo"
            return {"geocodes": [{"location": "116,40", "level": "兴趣点"}]}

        assert (await center(SimpleNamespace(_json=geo, _limit=lambda _: None), ctx, "北京站"))[
            "name"
        ] == "北京站"

    nearby_context("a", payload.nearby_origin).run(asyncio.run, check())
    assert device_origin("a") is None
