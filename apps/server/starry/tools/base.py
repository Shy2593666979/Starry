from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from typing import Any

from sqlmodel.ext.asyncio.session import AsyncSession

from starry.db.models import User


@dataclass(frozen=True, slots=True)
class ToolContext:
    session: AsyncSession
    user: User
    timezone: str
    conversation_id: str | None = None
    group_id: str | None = None
    report_request: str = ""
    recent_sources: frozenset[str] = frozenset()
    # Each search records (depth, *queries) so a follow-up keeps the original edition size.
    report_searches: list[tuple[str, ...]] = field(default_factory=list, compare=False)
    report_refs: dict[str, str] = field(default_factory=dict, compare=False)


@dataclass(frozen=True, slots=True)
class ToolResult:
    content: str
    client_event: dict[str, Any] | None = None
    report_marker: str | None = None


class BaseTool(ABC):
    name: str
    description: str
    parameters: dict[str, Any]

    @abstractmethod
    async def run(self, context: ToolContext, **arguments: Any) -> ToolResult:
        """Execute the tool and return model-readable output."""

    def definition(self) -> dict[str, Any]:
        return {
            "type": "function",
            "function": {
                "name": self.name,
                "description": self.description,
                "parameters": self.parameters,
            },
        }
