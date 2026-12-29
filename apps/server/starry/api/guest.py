from pathlib import Path

from fastapi import APIRouter, Header, HTTPException, Request
from fastapi.staticfiles import StaticFiles

from starry.api.dependencies import CurrentUserDependency, SessionDependency, get_service_context
from starry.api.response import EnvelopeRoute
from starry.schemas.guest import Turn
from starry.services import guest
from starry.services.file_asr import transcribe_audio_for_actor

router = APIRouter(route_class=EnvelopeRoute, tags=["guest"])

WEB = Path(__file__).resolve().parents[1] / "static" / "guest"
if not WEB.is_dir():
    WEB = Path(__file__).resolve().parents[3] / "web" / "guest"


class GuestFiles(StaticFiles):
    # Old pages can still request the original flat asset URLs.
    aliases = {
        "chat.mjs": "js/chat.mjs",
        "style.css": "css/style.css",
        "faces.json": "assets/emoji/faces.json",
    }

    async def get_response(self, path, scope):
        path = self.aliases.get(Path(path).as_posix(), Path(path).as_posix())
        if path.startswith("faces/"):
            path = "assets/emoji/" + path.removeprefix("faces/")
        elif "/" not in path and path.endswith(".webp"):
            path = "assets/avatars/" + path
        elif "/" not in path and path.endswith(".png"):
            path = "assets/icons/" + path
        response = await super().get_response(path, scope)
        if path.endswith(".mjs"):
            response.headers["Content-Type"] = "text/javascript"
        response.headers["Cache-Control"] = "no-cache"
        return response


ui = GuestFiles(directory=WEB, html=True)


@router.post("/roles/{identifier}/guest-link")
async def share(identifier: str, user: CurrentUserDependency, session: SessionDependency) -> dict:
    return await guest.share(identifier, user, session)


@router.delete("/roles/{identifier}/guest-link")
async def revoke(identifier: str, user: CurrentUserDependency, session: SessionDependency) -> dict:
    return await guest.revoke(identifier, user, session)


@router.get("/guest/profile")
async def profile(
    request: Request, session: SessionDependency, x_guest: str = Header(max_length=43)
) -> dict:
    role = await guest.resolve(session, x_guest, request.client.host if request.client else "")
    portrait = Path(role.avatar).stem + ".webp"
    if not (WEB / "assets" / "avatars" / portrait).is_file():
        portrait = "launch.webp"
    return {"name": role.nickname, "portrait": portrait, "avatar": role.avatar_data}


@router.post("/guest/reply")
async def reply(
    turn: Turn, request: Request, session: SessionDependency, x_guest: str = Header(max_length=43)
) -> dict:
    role = await guest.resolve(session, x_guest, request.client.host if request.client else "")
    return await guest.reply(turn, role, session, request.app.state.guest_model)


@router.post("/guest/voice")
async def voice(
    request: Request, session: SessionDependency, x_guest: str = Header(max_length=43)
) -> dict:
    await guest.resolve(session, x_guest, request.client.host if request.client else "")
    await session.rollback()
    audio = bytearray()
    async for chunk in request.stream():
        if len(audio) + len(chunk) > 2000000:
            raise HTTPException(413, "录音过长")
        audio.extend(chunk)
    if audio[:4] != b"RIFF" or audio[8:12] != b"WAVE":
        raise HTTPException(422, "无效录音")
    return await transcribe_audio_for_actor(
        get_service_context(request), "guest", bytes(audio), "audio/wav"
    )
