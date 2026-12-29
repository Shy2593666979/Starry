from fastapi import APIRouter, Request

from starry.api.dependencies import CurrentUserDependency, SessionDependency, get_service_context
from starry.api.response import EnvelopeRoute
from starry.services import agreements

router = APIRouter(route_class=EnvelopeRoute)


@router.post("/agreements/{conversation_id}/{action}", tags=["agreements"])
async def manage_agreement(
    conversation_id: str,
    action: str,
    request: Request,
    payload: dict,
    session: SessionDependency,
    user: CurrentUserDependency,
):
    return await agreements.apply_agreement(
        conversation_id, action, get_service_context(request).runtime, payload, session, user
    )
