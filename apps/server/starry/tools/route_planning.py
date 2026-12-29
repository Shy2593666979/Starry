import json

from starry.services.exceptions import ServiceError
from starry.services.routes import PATHS, create_route
from starry.tools.base import BaseTool, ToolResult


class RoutePlanningTool(BaseTool):
    name = "route_planning"
    description = (
        "用户问如何从一地到另一地、导航、行程路线、里程或耗时时调用高德。"
        "仅使用已知起终点，从用户所在地出发时起点填“当前位置”，返回上次定位时须说明。缺地点先询问，不猜当前位置。默认驾车，按用户要求选择出行方式。失败时说明原因，不编造路线。"
    )
    parameters = {
        "type": "object",
        "properties": {
            "origin": {"type": "string", "description": "起点，包含已知城市"},
            "destination": {"type": "string", "description": "终点，包含已知城市"},
            "mode": {"type": "string", "enum": list(PATHS)},
        },
        "required": ["origin", "destination"],
        "additionalProperties": False,
    }

    def __init__(self, maps, location=None):
        self.location = location
        self.maps = maps

    async def run(self, context, origin, destination, mode="driving"):
        try:
            uid, data = await create_route(
                self.maps,
                context.session,
                context.user.id,
                origin,
                destination,
                mode,
                location=self.location,
            )
        except ServiceError as exc:
            return ToolResult(content=exc.message)
        return ToolResult(
            content=json.dumps(
                dict(
                    route_id=uid,
                    origin=data["origin"]["address"],
                    destination=data["destination"]["address"],
                    mode=mode,
                    distance_m=data["distance"],
                    duration_seconds=data["duration"],
                    tolls_yuan=data["tolls"],
                ),
                ensure_ascii=False,
            )
        )
