import base64
import json

import httpx
import pytest

from starry.db.models.conversations import ReplyClip
from starry.services.reply_tts import ReplyTTS
from tests.api_support import api_payload
from tests.test_api import client as client
from tests.test_group_chat import create, wait
from tests.test_group_chat import group_app as group_app


async def fake_clip(self, owner_id, text, voice, segment=0):
    return ReplyClip(owner_id=owner_id, segment=segment, duration_ms=1720, audio=text.encode())


def test_voice_segments_survive_reload_without_auto_read(client, monkeypatch):
    monkeypatch.setattr(ReplyTTS, "render", fake_clip)
    content = "一起散步吧。你说“今天有点累。”那先休息一会儿？好呀！"

    def reply(voice):
        result = client.post(
            "/api/v1/chat/stream",
            json={"content": content, "voice_reply": voice, "read_aloud": voice},
        )
        return [json.loads(line) for line in result.text.splitlines()]

    text = [e["content"] for e in reply(False) if e["type"] == "segment"]
    events = reply(True)
    assert [e["content"] for e in events if e["type"] == "segment"] == text
    assert not any(e["type"].startswith("audio") for e in events)
    clips = [e["voice_clip"] for e in events if e["type"] == "segment"]
    assert len(text) >= 3
    assert [c["segment"] for c in clips] == list(range(len(text)))
    cid = events[0]["conversation_id"]
    history = api_payload(client.get(f"/api/v1/conversations/{cid}/messages"))
    assert sorted(history[-1]["voice_clips"], key=lambda c: c["segment"]) == clips
    for e in events:
        if e["type"] == "segment":
            file = api_payload(client.get("/api/v1/chat/voice-clips/" + e["voice_clip"]["id"]))
            assert base64.b64decode(file["audio"]).decode() == e["content"]


def test_group_voice_clip_private_and_persistent(group_app, monkeypatch):
    monkeypatch.setattr(ReplyTTS, "render", fake_clip)
    api, ((alice, _), (bob, _)), roles, _ = group_app
    group = create(api, alice, roles[:2])
    url = "/api/v1/groups/" + group["id"]
    api_payload(
        api.post(
            url + "/chat",
            headers=alice,
            json={
                "client_message_id": "voice-message-001",
                "content": "大家好",
                "voice_reply": True,
                "mentions": [roles[0]["id"]],
            },
        )
    )
    wait(api)
    rows = api_payload(api.get(url + "/messages", headers=alice))
    ai = next(r for r in rows if r["sender_type"] == "assistant")
    assert ai["voice_clip"]["type"] == "voice"
    path = "/api/v1/chat/voice-clips/" + ai["voice_clip"]["id"]
    assert api.get(path, headers=bob).status_code == 404
    assert (
        base64.b64decode(api_payload(api.get(path, headers=alice))["audio"]).decode()
        == ai["content"]
    )
    assert api.delete(url + "/messages", headers=alice).status_code == 204
    assert api.get(path, headers=alice).status_code == 404


def test_tts_failure_keeps_text_and_skips_urls(client, monkeypatch):
    calls = []
    tts = client.app.state.chat_runs._reply_tts

    async def fail(url, **kwargs):
        calls.append(kwargs["json"])
        raise TimeoutError()

    monkeypatch.setattr(tts.client, "post", fail)
    response = client.post(
        "/api/v1/chat/stream", json={"content": "一起散步吧。", "voice_reply": True}
    )
    events = [json.loads(line) for line in response.text.splitlines()]
    assert events[-1]["type"] == "done"
    assert any(e["type"] == "segment" and "voice_clip" not in e for e in events)
    assert calls and calls[0]["model"] == "qwen-audio-3.1-tts-flash"
    calls.clear()
    assert client.portal.call(tts.render, "owner", "https://img.example/photo.jpg", "voice") is None
    client.post("/api/v1/chat/stream", json={"content": "用户发送的语音转文字后：手动输入的文本"})
    assert not calls


@pytest.mark.parametrize("stage", ["synthesis", "download"])
def test_transient_http_error_retries_only_failed_stage(client, monkeypatch, stage):
    tts = client.app.state.chat_runs._reply_tts
    calls = []

    def respond(request):
        step = "synthesis" if request.method == "POST" else "download"
        calls.append(step)
        if step == stage and calls.count(step) == 1:
            return httpx.Response(429)
        if step == "synthesis":
            return httpx.Response(
                200, json={"output": {"audio": {"url": "https://cdn.example/test.mp3"}}}
            )
        return httpx.Response(200, content=b"ID3test")

    async def render():
        async with httpx.AsyncClient(transport=httpx.MockTransport(respond)) as transport:
            monkeypatch.setattr(tts, "client", transport)
            return await tts.render("owner", "要是睡不着，我陪你聊会儿天～", "voice", 3)

    from types import SimpleNamespace

    monkeypatch.setattr(
        "starry.services.reply_tts.TinyTag.get", lambda **_: SimpleNamespace(duration=2)
    )
    clip = client.portal.call(render)
    assert clip.segment == 3
    assert clip.duration_ms == 2000
    assert calls.count(stage) == 2
    assert len(calls) == 3
