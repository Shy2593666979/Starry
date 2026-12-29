import json

from tests.api_support import api_payload
from tests.test_api import client as _base_client

client = _base_client
URL = "/api/v1/games/gomoku/comment"


def test_comment_context_and_fallback(client):
    class Model:
        line = "你这一步可真让我想了好久。"
        data = None

        async def complete(self, messages):
            self.data = json.loads(messages[-1].content)
            if self.line is None:
                raise TimeoutError
            return self.line

    model = Model()
    client.app.state.party_games.ai.model = model
    role = api_payload(client.get("/api/v1/roles"))[0]
    payload = dict(role_id=role["id"], human=2, moves=[112, 113], previous=["我先来啦。"])
    assert api_payload(client.post(URL, json=payload))["line"] == model.line
    assert model.data["名字"] and model.data["人设"]
    assert model.data["你执"] == "黑"
    assert model.data["棋盘从上到下，点为空位"][7][7:9] == "黑白"
    assert model.data["你本局说过"] == payload["previous"]
    for model.line in (None, "我先来啦。", "无" * 33, "You said: test"):
        assert api_payload(client.post(URL, json=payload))["line"] is None
    for invalid in (dict(role_id="unknown"), dict(moves=[0, 0]), dict(moves=[225])):
        assert client.post(URL, json=payload | invalid).status_code == 422
