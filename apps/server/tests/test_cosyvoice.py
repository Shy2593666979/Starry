import asyncio
import base64

import pytest

from starry.config import get_settings
from starry.services import cosyvoice
from starry.services.chat_speech import ChatSpeechService
from starry.services.voice_cloning import VoiceCloningService


@pytest.mark.asyncio
async def test_stream_routes_by_voice_and_preserves_bubbles(monkeypatch):
    async def pcm(url, key, voice, text):
        assert voice.startswith(cosyvoice.MODEL)
        assert text == "你好。"
        yield bytes(9000)

    monkeypatch.setattr(cosyvoice, "pcm", pcm)
    service = ChatSpeechService(VoiceCloningService(None, get_settings()))
    queue, result = asyncio.Queue(), asyncio.Queue()
    queue.put_nowait({"segment_index": 2, "text": "你好。"})
    queue.put_nowait(None)
    await service._synthesize(queue, result, cosyvoice.MODEL + "-test")
    parts = [result.get_nowait() for _ in range(4)]
    assert [len(base64.b64decode(p["data"])) for p in parts[:2]] == [8000, 1000]
    assert all(p["segment_index"] == 2 for p in parts[:3])
    assert [p["type"] for p in parts[2:]] == ["audio_segment_done", "audio_done"]


@pytest.mark.asyncio
async def test_call_interrupt_discards_late_audio_and_next_turn_completes(monkeypatch):
    output = []
    started = asyncio.Event()

    async def pcm(url, key, voice, chunks):
        async for text in chunks:
            if text == "first":
                started.set()
                await asyncio.sleep(5)
            yield text.encode()

    monkeypatch.setattr(cosyvoice, "pcm", pcm)

    class Client:
        async def send_bytes(self, chunk):
            output.append(chunk)

        async def send_json(self, event):
            output.append(event["type"])

    s = cosyvoice.CallSpeech("", "", "", Client())
    s.start("1")
    s.delta("1", "first")
    await asyncio.wait_for(started.wait(), 1)
    s.stop()
    s.start("2")
    s.delta("1", "late")
    s.delta("2", "second")
    assert s.finish("completed")
    await asyncio.wait_for(s.task, 1)
    await s.close()
    assert output == [b"second", "response_done"]
