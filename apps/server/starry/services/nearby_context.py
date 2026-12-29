"""Scope device location to one chat task, including its child tool calls."""

from contextvars import Context, ContextVar, copy_context

from starry.schemas.maps import NearbyOrigin

_origin: ContextVar[tuple[str, NearbyOrigin | None] | None] = ContextVar(
    "nearby_origin", default=None
)


def nearby_context(user_id: str, origin: NearbyOrigin | None) -> Context:
    context = copy_context()
    context.run(_origin.set, (user_id, origin))
    return context


def device_origin(user_id: str) -> NearbyOrigin | None:
    entry = _origin.get()
    return entry[1] if entry and entry[0] == user_id else None
