from bingo.tools.agreements import AgreementTool
from bingo.tools.assistant_call import AssistantCallInviteTool
from bingo.tools.device_alarm import DeviceAlarmCreateTool
from bingo.tools.nearby_search import NearbySearchTool
from bingo.tools.registry import ToolRegistry
from bingo.tools.reports import ReportTool
from bingo.tools.route_planning import RoutePlanningTool
from bingo.tools.weather import WeatherTool
from bingo.tools.web_search import WebSearchTool


def create_tool_registry(maps=None, location=None) -> ToolRegistry:
    return ToolRegistry(
        [
            WebSearchTool(),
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
