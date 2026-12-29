from fastapi import APIRouter, Request
from fastapi.responses import StreamingResponse

from starry.api.dependencies import CurrentUserDependency, SessionDependency, get_service_context
from starry.api.response import EnvelopeRoute
from starry.services import reports

router = APIRouter(tags=["reports"], route_class=EnvelopeRoute)


@router.get("/reports/{identifier}")
async def read_report(identifier: str, session: SessionDependency, user: CurrentUserDependency):
    return await reports.read_report(identifier, session, user)


@router.put("/reports/{identifier}/bookmark")
async def bookmark_report(
    identifier: str, value: bool, session: SessionDependency, user: CurrentUserDependency
):
    return await reports.bookmark_report(identifier, value, session, user)


@router.post("/reports/{identifier}/speech")
async def report_speech(
    identifier: str, request: Request, session: SessionDependency, user: CurrentUserDependency
):
    events = await reports.report_speech(identifier, get_service_context(request), session, user)
    return StreamingResponse(
        events,
        media_type="application/x-ndjson",
        headers={"X-Accel-Buffering": "no", "Cache-Control": "no-store"},
    )
