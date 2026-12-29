from starry.tools.agreements import AgreementTool
from starry.tools.assistant_call import AssistantCallInviteTool
from starry.tools.device_alarm import DeviceAlarmCreateTool
from starry.tools.music import MusicSearchTool
from starry.tools.nearby_search import NearbySearchTool
from starry.tools.registry import ToolRegistry
from starry.tools.reports import ReportTool
from starry.tools.route_planning import RoutePlanningTool
from starry.tools.weather import WeatherTool
from starry.tools.web_search import WebSearchTool


def create_tool_registry(maps=None, location=None) -> ToolRegistry:
    return ToolRegistry(
        [
            WebSearchTool(),
            MusicSearchTool(),
            ReportTool(),
            *(AgreementTool(a) for a in ("create", "list", "update", "delete")),
            *(
                [RoutePlanningTool(maps, location), NearbySearchTool(maps, location)]
                if maps and maps.settings.api_key
                else []
            ),
            WeatherTool(),
            AssistantCallInviteTool(),
            DeviceAlarmCreateTool(),
        ]
    )


__all__ = ["ToolRegistry", "create_tool_registry"]
