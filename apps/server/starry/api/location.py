from fastapi import APIRouter, Request, Response

from starry.api.dependencies import CurrentUserDependency
from starry.api.response import EnvelopeRoute
from starry.schemas.location import DeviceFix, RegionLocation

router = APIRouter(tags=["location"], route_class=EnvelopeRoute)


@router.get("/me/location")
async def current_location(request: Request, user: CurrentUserDependency) -> dict | None:
    return await request.app.state.location.current(user.id)


@router.put("/me/location")
async def update_location(
    payload: RegionLocation | DeviceFix, request: Request, user: CurrentUserDependency
) -> dict:
    if isinstance(payload, DeviceFix):
        return await request.app.state.location.update_fix(
            user.id, payload, request.app.state.services.maps
        )
    return await request.app.state.location.update(user.id, payload)


@router.delete("/me/location", status_code=204)
async def clear_location(request: Request, user: CurrentUserDependency) -> Response:
    await request.app.state.location.clear(user.id)
    return Response(status_code=204)
