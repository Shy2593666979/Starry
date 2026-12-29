from starry.agent.model_client import ModelTextDelta
from starry.background.agreements import tick
from starry.db.time import beijing_now
from starry.tools.agreements import Agreement
from tests.api_support import api_payload
from tests.test_api import client as client


def test_agreements(client):
    cid = api_payload(client.post("/api/v1/chat", json={"content": "hello"}))["conversation_id"]
    base = "/api/v1/agreements/" + cid + "/"

    def send(action, **data):
        return api_payload(client.post(base + action, json=data))

    assert send("list") == []
    a = send("create", content="晚安", clock="23:00", repeat="每天")
    assert send("list") == [a]
    assert client.post("/api/v1/agreements/other/list", json={}).status_code == 400
    a = send("update", id=a["id"], version=a["version"], clock="22:00")
    assert a["clock"] == "22:00"
    assert client.post(base + "delete", json={"id": a["id"], "version": 1}).status_code == 400

    class Location:
        async def current(self, user_id):
            assert user_id
            return {"display": "北京市石景山区八角北路附近"}

    class Model:
        async def stream(self, history, tools):
            assert "北京市石景山区八角北路附近" in history[0].content
            assert all("agreement" not in t["function"]["name"] for t in tools)
            yield ModelTextDelta("早点睡呀！")

    async def due():
        factory = client.app.state.database.session_factory
        async with factory() as s:
            item = await s.get(Agreement, a["id"])
            item.due = int(beijing_now().timestamp()) - 1
            await s.commit()
        for _ in range(2):
            await tick(factory, Model(), client.app.state.tools, None, Location())

    client.portal.call(due)
    records = send("records")
    assert len(records) == 1 and records[0]["content"] == "早点睡呀！"

    async def race():
        from starry.background.agreements import deliver

        factory = client.app.state.database.session_factory
        async with factory() as session:
            stale = await session.get(Agreement, a["id"])
            await session.commit()

        class EditWhileGenerating:
            async def stream(self, history, tools):
                async with factory() as other:
                    row = await other.get(Agreement, a["id"])
                    row.version += 1
                    await other.commit()
                yield ModelTextDelta("过期回复")

        await deliver(factory, stale, EditWhileGenerating(), client.app.state.tools, None)

    client.portal.call(race)
    assert send("records") == records
    a = send("list")[0]
    send("delete", id=a["id"], version=a["version"])
    assert send("list") == []
