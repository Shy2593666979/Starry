import json

from starry.agent.model_client import ModelToolCall, ModelToolCalls
from starry.tools.base import ToolResult
from starry.tools.reports import ReportTool
from tests.api_support import api_payload
from tests.test_api import AgentRuntime, ChatRunService, ToolRegistry, _NoopTool
from tests.test_api import client as client


class Search(_NoopTool):
    name = "web_search"

    async def run(self, context, **arguments):
        return ToolResult(
            json.dumps(
                {
                    "results": [{"url": "https://example.org/a"}, {"url": "https://example.org/b"}],
                    "images": [{"image_url": "https://images.test/a.jpg"}],
                }
            )
        )


class Model:
    async def stream(self, messages, tools=None):
        if messages[-1].role != "tool":
            yield ModelToolCalls((ModelToolCall("a", "web_search", "{}"),))
            return
        data = json.loads(messages[-1].content)
        items = [
            dict(title="标题", body="正文", source=row["report_ref"]) for row in data["results"]
        ]
        items[0]["photo"] = data["images"][0]["report_ref"]
        items[1]["photo"] = "p999"
        yield ModelToolCalls(
            (ModelToolCall("b", "create_report", json.dumps(dict(title="科技早报", items=items))),)
        )


def test_report(client):
    state = client.app.state
    state.runtime = AgentRuntime(
        Model(),
        ToolRegistry([Search(), ReportTool()]),
        assistant_name="Starry",
        persona="可靠",
        timezone="Asia/Shanghai",
    )
    state.chat_runs = ChatRunService(state.database.session_factory, state.runtime)
    events = [
        json.loads(line)
        for line in client.post(
            "/api/v1/chat/stream", json={"content": "给我发早报"}
        ).text.splitlines()
    ]
    parts = [e["content"] for e in events if e["type"] == "segment"]
    assert len(parts) == 2, events
    assert parts[1].startswith("[[report:")
    url = "/api/v1/reports/" + parts[1][9:-2]
    report = api_payload(client.get(url))
    assert report["items"][0]["photo"] == "https://images.test/a.jpg"
    assert "photo" not in report["items"][1]
    assert report["items"][1]["source"] == "https://example.org/b"
    assert api_payload(client.put(url + "/bookmark?value=true"))["bookmarked"]
    assert api_payload(client.get(url))["bookmarked"]

    class Speech:
        async def message_events(self, text, voice):
            assert "正文" in text and "https" not in text
            yield {"type": "audio", "data": "AQI="}
            yield {"type": "audio_done"}

    state.services.chat_speech = Speech()
    response = client.post(url + "/speech")
    assert [json.loads(line)["type"] for line in response.text.splitlines()] == [
        "audio",
        "audio",
        "audio_done",
    ]


def test_scheduled_report(client):
    from sqlmodel import select

    from starry.agent.model_client import ModelMessage
    from starry.background.agreements import tick
    from starry.db.models import Message
    from starry.db.time import beijing_now
    from starry.tools.agreements import Agreement
    from starry.tools.reports import expand_report_history, recent_sources

    cid = api_payload(client.post("/api/v1/chat", json={"content": "hello"}))["conversation_id"]
    item = api_payload(
        client.post(
            f"/api/v1/agreements/{cid}/create",
            json={"content": "科技早报", "clock": "09:00", "repeat": "每天"},
        )
    )

    async def due():
        factory = client.app.state.database.session_factory
        async with factory() as s:
            row = await s.get(Agreement, item["id"])
            row.due = int(beijing_now().timestamp()) - 1
            await s.commit()
        await tick(factory, Model(), ToolRegistry([Search(), ReportTool()]), None)
        async with factory() as s:
            message = (
                await s.exec(
                    select(Message).where(
                        Message.conversation_id == cid, Message.content.contains("[[report:")
                    )
                )
            ).one()
            history = await expand_report_history(
                s, cid, [ModelMessage(role="assistant", content=message.content)]
            )
            assert "正文" in history[0].content
            assert await recent_sources(s, cid) == {
                "https://example.org/a",
                "https://example.org/b",
            }
            assert not await recent_sources(s, "different")
            return message.content.split("[[report:")[1][:-2]

    key = client.portal.call(due)
    assert api_payload(client.get("/api/v1/reports/" + key))["title"] == "科技早报"


async def test_report_search_budget(monkeypatch):
    from types import SimpleNamespace

    from starry.tools.web_search import WebSearchTool

    tool = WebSearchTool()
    requests = []

    async def fetch(ctx, query, **kwargs):
        assert kwargs["depth"] == "deep"
        requests.append(query)
        return ToolResult('{"results":[]}')

    monkeypatch.setattr(tool, "_run_one", fetch)
    ctx = SimpleNamespace(
        report_request="今日早报", report_searches=[], user=SimpleNamespace(id="test")
    )
    for query in ["one", "one", "two", "three"]:
        await tool.run(ctx, query=[query])
    assert requests == ["one", "two"]


async def test_report_size_and_second_search(monkeypatch):
    from types import SimpleNamespace
    from unittest.mock import Mock

    from starry.tools.reports import index_search
    from starry.tools.web_search import WebSearchTool

    tool = WebSearchTool()

    async def fetch(context, **args):
        rows = [
            dict(title=f"标题{i}", url=f"https://example.org/{i}")
            for i in range(args["max_results"])
        ]
        return ToolResult(json.dumps({"results": rows}))

    monkeypatch.setattr(tool, "_run_one", fetch)
    for request, count in [("浅度早报", 5), ("深度日报", 10), ("科技周报", 10), ("三条资讯", 3)]:
        ctx = SimpleNamespace(
            report_request=request,
            report_refs={},
            report_searches=[],
            conversation_id="c",
            group_id=None,
            session=Mock(),
            user=SimpleNamespace(id="test", assistant_name="甜甜"),
        )
        first = await tool.run(ctx, query=["科技"], max_results=3)
        data = json.loads(index_search(ctx, first.content))
        assert len(data["results"]) == count + 2
        assert f"目标为{count}条" in data["report_delivery"]
        again = await tool.run(ctx, query=["AI"], depth="basic")
        assert json.loads(again.content)["depth"] == data["depth"]
        items = [
            dict(title=row["title"], body="正文", source=row["report_ref"])
            for row in data["results"]
        ]
        await ReportTool().run(ctx, title="早报", items=items)
        assert len(json.loads(ctx.session.add.call_args.args[0].payload)["items"]) == count
