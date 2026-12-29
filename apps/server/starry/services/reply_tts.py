"""On-demand playback of completed, private TTS files (independent of call audio)."""

import asyncio
import io
import logging
from urllib.parse import urlsplit

import httpx
from tinytag import TinyTag

from starry.db.models.conversations import ReplyClip
from starry.services import cosyvoice
from starry.utils.http_client import shared_tls_context
from starry.utils.speech_text import URL

logger = logging.getLogger(__name__)


class ReplyTTS:
    model = "qwen-audio-3.1-tts-flash"

    def __init__(self, provider):
        self.provider = provider
        self.client = httpx.AsyncClient(
            timeout=10, trust_env=False, verify=shared_tls_context(trust_env=False)
        )
        self.slots = asyncio.Semaphore(6)

    async def close(self):
        await self.client.aclose()

    async def _retry(self, stage, segment, operation, *args):
        for attempt in range(2):
            try:
                return await operation(*args)
            except (httpx.HTTPStatusError, httpx.TransportError, TimeoutError) as exc:
                status = (
                    exc.response.status_code if isinstance(exc, httpx.HTTPStatusError) else None
                )
                retry = attempt == 0 and (
                    status in {408, 429, 500, 502, 503, 504}
                    or isinstance(exc, (httpx.ConnectError, httpx.ConnectTimeout))
                    or (stage == "download" and status is None)
                )
                logger.warning(
                    "Voice reply stage=%s segment=%s status=%s error=%s retry=%s",
                    stage,
                    segment,
                    status,
                    type(exc).__name__,
                    retry,
                )
                if not retry:
                    raise
                await asyncio.sleep(0.25)

    async def _synthesize(self, host, settings, voice, text):
        response = await self.client.post(
            f"https://{host}/api/v1/services/audio/tts/SpeechSynthesizer",
            headers={"Authorization": f"Bearer {settings.api_key}"},
            json={
                "model": cosyvoice.MODEL if cosyvoice.uses_cosy(voice) else self.model,
                "input": {"voice": voice or settings.voice, "text": text, "format": "mp3"},
            },
        )
        response.raise_for_status()
        return response

    async def _download(self, link):
        data = bytearray()
        async with self.client.stream("GET", link) as stream:
            stream.raise_for_status()
            async for chunk in stream.aiter_bytes():
                if len(data) + len(chunk) > 5 * 1024 * 1024:
                    raise ValueError("Audio too large")
                data.extend(chunk)
        return data

    async def render(self, owner_id, text, voice, segment=0):
        from starry.utils.speech_text import PLACE, ROUTE

        text = PLACE.sub(" ", ROUTE.sub(" ", text)).strip()
        if (
            not text
            or len(text) > 1000
            or URL.search(text)
            or text.startswith("[[starry.")
            or not any(c.isalnum() for c in text)
        ):
            return None
        try:
            async with asyncio.timeout(12), self.slots:
                settings = self.provider.settings.realtime_call
                host = urlsplit(self.provider.realtime_url).netloc
                response = await self._retry(
                    "synthesis", segment, self._synthesize, host, settings, voice, text
                )
                link = response.json()["output"]["audio"]["url"]
                url = urlsplit(link)
                if url.scheme not in {"http", "https"} or not url.hostname:
                    raise ValueError("Invalid audio URL")
                link = url._replace(scheme="https").geturl()
                # Never forward the model API key to the temporary file host.
                data = await self._retry("download", segment, self._download, link)
                if not data.startswith((b"ID3", b"\xff")):
                    raise ValueError("Invalid MP3")
                tag = TinyTag.get(filename="reply.mp3", file_obj=io.BytesIO(data), tags=False)
                duration = round((tag.duration or 0) * 1000)
                if duration <= 0:
                    raise ValueError("Empty audio")
                return ReplyClip(
                    owner_id=owner_id, segment=segment, duration_ms=duration, audio=bytes(data)
                )
        except Exception as exc:
            logger.warning(
                "Voice reply fell back to text: segment=%s error=%s", segment, type(exc).__name__
            )
            return None

    async def segments(self, events, session, owner_id, voice):
        # Start synthesis as text arrives, without blocking the next model delta.
        # The parent assistant message ID becomes available at the done event.
        pending = []
        try:
            async for event in events:
                if event["type"] == "segment":
                    job = asyncio.create_task(
                        self.render(owner_id, event["content"], voice, len(pending))
                    )
                    pending.append((event, job))
                    continue
                if event["type"] in ("done", "error", "interrupted"):
                    for item, job in pending:
                        if event["type"] == "done" and (clip := await job):
                            clip.message_id = event["message_id"]
                            try:
                                session.add(clip)
                                await session.commit()
                                item = {**item, "voice_clip": clip.descriptor()}
                            except Exception:
                                await session.rollback()
                                logger.warning("Could not persist voice reply")
                        yield item
                yield event
        finally:
            for _, job in pending:
                job.cancel()
            await asyncio.gather(*(job for _, job in pending), return_exceptions=True)
