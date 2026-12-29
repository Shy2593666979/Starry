import json
from contextlib import aclosing

from starry.db.repositories import ConversationRepository, RoleRepository
from starry.services.exceptions import ServiceError
from starry.services.voices import effective_role
from starry.tools.reports import Report


async def _owned_report(identifier, session, user):
    report = await session.get(Report, identifier)
    if not report or report.user_id != user.id:
        raise ServiceError(404, "简报不存在")
    return report


async def read_report(identifier, session, user):
    report = await _owned_report(identifier, session, user)
    return {**json.loads(report.payload), "bookmarked": report.bookmarked}


async def bookmark_report(identifier, value, session, user):
    report = await _owned_report(identifier, session, user)
    report.bookmarked = value
    await session.commit()
    return {"bookmarked": value}


async def report_speech(identifier, app, session, user):
    report = await _owned_report(identifier, session, user)
    data = json.loads(report.payload)
    owner = await ConversationRepository(session, user.id).context_user(
        user, report.conversation_id
    )
    role = await RoleRepository(session).get(owner.role_id) if owner.role_id else None
    voice = (await effective_role(session, user.id, role)).voice if role else None
    voice = voice or app.settings.realtime_call.voice

    async def stream():
        for i, entry in enumerate(data["items"]):
            text = (data["title"] + "。" if not i else "") + entry["title"] + "。" + entry["body"]
            async with aclosing(app.chat_speech.message_events(text, voice)) as events:
                async for event in events:
                    if event.get("type") != "audio_done":
                        yield json.dumps(event) + "\n"
                    if event.get("type") in {"error", "audio_error"}:
                        return
        yield '{"type":"audio_done"}\n'

    return stream()
