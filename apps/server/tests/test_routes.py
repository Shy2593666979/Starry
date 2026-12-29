import json
import re

from starry.agent.model_client import ModelMessage, ModelTextDelta, ModelToolCall, ModelToolCalls
from starry.agent.runtime import AgentRuntime
from starry.services.chat_runs import ChatRunService
from starry.services.routes import RouteSnapshot
from starry.tools.registry import ToolRegistry
from starry.tools.route_planning import RoutePlanningTool
from starry.utils.speech_text import spoken_text
from tests.api_support import api_payload
from tests.test_api import client as base_client

client = base_client


class Model:
    async def stream(self, messages, tools=None):
        if messages[-1].role != "tool":
            yield ModelToolCalls(
                (
                    ModelToolCall(
                        "x", "route_planning", json.dumps(dict(origin="北京", destination="洛阳"))
                    ),
                )
            )
            return
        assert "route_001" in messages[-1].content
        yield ModelTextDelta("自驾路线。[[ro")
        yield ModelTextDelta("ute:route_001]][[route:unknown]]")


def test_route(client, monkeypatch):
    state = client.app.state
    maps = state.services.maps
    monkeypatch.setattr(maps, "_limit", lambda uid: None)

    async def provider(path, params, version="v3"):
        if path == "geocode/geo":
            return {
                "geocodes": [dict(location="116,40" if params["address"] == "北京" else "112,35")]
            }
        assert version == "v5"
        return {
            "route": {
                "paths": [
                    dict(
                        distance=800000,
                        cost={"duration": 30801, "tolls": 335},
                        steps=[dict(instruction="出发", polyline="116,40;112,35")],
                    )
                ]
            }
        }

    monkeypatch.setattr(maps, "_json", provider)
    runtime = AgentRuntime(
        Model(),
        ToolRegistry([RoutePlanningTool(maps)]),
        assistant_name="Starry",
        persona="温柔",
        timezone="Asia/Shanghai",
    )
    state.runtime = runtime
    state.chat_runs = ChatRunService(state.database.session_factory, runtime)
    events = [
        json.loads(line)
        for line in client.post(
            "/api/v1/chat/stream", json={"content": "北京到洛阳"}
        ).text.splitlines()
    ]
    msgs = api_payload(
        client.get("/api/v1/conversations/" + events[0]["conversation_id"] + "/messages")
    )
    text = "".join(m["content"] for m in msgs if m["role"] == "assistant")
    assert spoken_text(text) == "自驾路线。"
    uid = re.search(r"\[\[route:([\w-]+)\]\]", text)[1]
    endpoint = "/api/v1/locations/routes/" + uid
    assert api_payload(client.get(endpoint))["tolls"] == 335
    assert api_payload(client.get(endpoint + "?mode=walking"))["tolls"] is None
    assert api_payload(client.get(endpoint))["mode"] == "driving"

    async def group_reply():
        service = state.services.group_chat
        monkeypatch.setattr(service, "model", Model())
        service.route_tools = ToolRegistry([RoutePlanningTool(maps)])
        async with state.database.session_factory() as session:
            owner = (await session.get(RouteSnapshot, uid)).user_id
        return "".join(
            [
                event.content
                async for event in service.speaking.route_stream(
                    [ModelMessage(role="user", content="北京到洛阳")], owner
                )
            ]
        )

    reply = client.portal.call(group_reply)
    assert spoken_text(reply) == "自驾路线。"
    assert reply.count("[[route:") == 1
    group_uid = re.search(r"\[\[route:([\w-]+)\]\]", reply)[1]
    assert group_uid != uid
    assert api_payload(client.get("/api/v1/locations/routes/" + group_uid))["duration"] == 30801
    token = api_payload(
        client.post(
            "/api/v1/auth/register", json={"phone": "13800138001", "password": "password123"}
        )
    )["access_token"]
    assert client.get(endpoint, headers={"Authorization": "Bearer " + token}).status_code == 404
