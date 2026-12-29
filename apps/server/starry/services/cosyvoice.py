"""CosyVoice PCM streaming for enrolled voices. Keep native voices on their own model."""

import asyncio
import json
from contextlib import suppress
from urllib.parse import urlsplit
from uuid import uuid4

from websockets.asyncio.client import connect

MODEL = "cosyvoice-v3.5-flash"


def uses_cosy(voice):
    return bool(voice and voice.startswith(MODEL + "-"))


async def pcm(url, key, voice, text):
    """Accept a complete string or an async iterator of realtime text deltas."""
    endpoint = f"wss://{urlsplit(url).netloc}/api-ws/v1/inference"
    task_id = uuid4().hex
    async with connect(
        endpoint,
        additional_headers={"Authorization": f"Bearer {key}"},
        open_timeout=10,
        close_timeout=1,
        proxy=None,
    ) as ws:

        async def send(action, **payload):
            header = {"action": action, "task_id": task_id, "streaming": "duplex"}
            await ws.send(json.dumps({"header": header, "payload": payload}, ensure_ascii=False))

        async def write():
            if isinstance(text, str):
                await send("continue-task", input={"text": text})
            else:
                async for piece in text:
                    if piece:
                        await send("continue-task", input={"text": piece})
            await send("finish-task", input={})

        await send(
            "run-task",
            task_group="audio",
            task="tts",
            function="SpeechSynthesizer",
            model=MODEL,
            parameters={"voice": voice, "format": "pcm", "sample_rate": 24000},
            input={},
        )
        writer = None
        received = False
        try:
            while True:
                frame = await asyncio.wait_for(ws.recv(), 25)
                if isinstance(frame, bytes):
                    if frame:
                        received = True
                        yield frame
                    continue
                event = json.loads(frame).get("header", {}).get("event")
                if event == "task-started" and writer is None:
                    writer = asyncio.create_task(write())
                elif event == "task-finished" and received:
                    return
                elif event != "result-generated":
                    raise ValueError("音色合成失败")
        finally:
            if writer:
                writer.cancel()
                await asyncio.gather(writer, return_exceptions=True)


class CallSpeech:
    """One interruptible synthesis stream per assistant turn, independent of microphone input."""

    def __init__(self, url, key, voice, client):
        self.args = url, key, voice
        self.client = client
        self.task = None
        self.queue = None
        self.response_id = None
        self.generating = False
        self.pending = set()

    def stop(self):
        self.queue = None
        if self.task and not self.task.done():
            self.task.cancel()

    def start(self, response_id):
        self.stop()
        self.queue = asyncio.Queue()
        self.response_id = response_id
        self.generating = True
        self.task = None

    def delta(self, response_id, text):
        if self.queue is None or (
            response_id and self.response_id and response_id != self.response_id
        ):
            return
        if not text:
            return
        if self.task is None:
            self.task = asyncio.create_task(self._play(self.queue))
            self.pending.add(self.task)
            self.task.add_done_callback(self.pending.discard)
        self.queue.put_nowait(text)

    def finish(self, status, response_id=None):
        if response_id and self.response_id and response_id != self.response_id:
            return True
        self.generating = False
        if status != "completed":
            self.stop()
        if (
            self.queue is not None
            and self.task
            and not self.task.done()
            and not self.task.cancelling()
        ):
            self.queue.put_nowait(None)
            self.queue = None
            return True
        self.queue = None
        return False

    async def _play(self, queue):
        async def chunks():
            while (piece := await queue.get()) is not None:
                yield piece

        try:
            async with asyncio.timeout(90):
                async for frame in pcm(*self.args, chunks()):
                    await self.client.send_bytes(frame)
            await self.client.send_json({"type": "response_done", "status": "completed"})
        except Exception:
            with suppress(Exception):
                await self.client.send_json({"type": "error", "message": "通话语音合成暂时不可用"})

    async def close(self):
        self.stop()
        await asyncio.gather(*self.pending, return_exceptions=True)
