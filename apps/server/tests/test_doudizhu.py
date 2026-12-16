import json

from tests.api_support import api_payload
from tests.test_api import client as _base_client

client = _base_client
URL = "/api/v1/games/doudizhu/decision"
SPEECH_URL = "/api/v1/games/doudizhu/speech"


def position(client):
    return {
        "role_id": api_payload(client.get("/api/v1/roles"))[0]["id"],
        "seat": 1,
        "landlord": 0,
        "hand": [5, 6, 6],
        "counts": [2, 3, 4],
        "bottom": [3, 4, 5],
        "multiplier": 2,
        "history": [],
        "bids": [],
        "target": {"seat": 0, "cards": [4]},
        "moves": [[5], [6], []],
    }


def test_decide_with_private_hand_only(client):
    class Decision:
        async def decide(self, state, candidates, instructions):
            assert state["persona"]["name"]
            assert "role_id" not in state
            assert state["hand"] == [5, 6, 6]
            assert candidates == {"m0": "5", "m1": "6", "m2": "不出"}
            return "m1"

    client.app.state.party_games.ai.decision = Decision()
    data = position(client)
    assert api_payload(client.post(URL, json=data))["choice"] == 1
    for bad in [{"hands": [[3]]}, {"moves": [[6, 6, 6]]}, {"landlord": -1}]:
        assert client.post(URL, json=data | bad).status_code == 422
    assert client.post(URL, json=data | {"role_id": "unavailable"}).status_code == 422


def test_bidding_and_timeout(client):
    class Decision:
        async def decide(self, state, candidates, instructions):
            assert not state["bottom"]
            assert candidates["m1"] == "抢地主"
            raise TimeoutError

    client.app.state.party_games.ai.decision = Decision()
    data = position(client)
    data.update(bottom=[], landlord=-1, target=None, moves=[], bids=[True])
    assert api_payload(client.post(URL, json=data))["choice"] is None


def test_doudizhu_speech(client):
    role_id = api_payload(client.get("/api/v1/roles"))[0]["id"]
    calls = []

    class FakeSpeech:
        async def message_events(self, text: str, voice: str):
            calls.append((text, voice))
            yield {"type": "audio", "data": "AAAA"}
            yield {"type": "audio_done"}

    client.app.state.services.chat_speech = FakeSpeech()
    res = client.post(SPEECH_URL, json={"role_id": role_id, "text": "  炸弹来咯！  "})
    assert res.status_code == 200
    events = [json.loads(line) for line in res.text.splitlines() if line.strip()]
    assert events == [{"type": "audio", "data": "AAAA"}, {"type": "audio_done"}]
    assert calls and calls[0][0] == "炸弹来咯！" and calls[0][1]
    assert client.post(SPEECH_URL, json={"role_id": "missing", "text": "测试"}).status_code == 422
    assert client.post(SPEECH_URL, json={"role_id": role_id, "text": "   "}).status_code == 422
    assert (
        client.post(SPEECH_URL, json={"role_id": role_id, "text": "超" * 61}).status_code == 422
    )
