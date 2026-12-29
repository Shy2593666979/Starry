"""AI tool for keyword-based song recommendations."""

import json
from dataclasses import asdict

import httpx

from starry.services.music import MusicSearchUnavailable, search_songs
from starry.tools.base import BaseTool, ToolContext, ToolResult

DEFAULT_LIMIT = 3
MAX_LIMIT = 100
MAX_QUERY_LENGTH = 500


class MusicSearchTool(BaseTool):
    name = "music_search"
    description = "按关键词搜索或推荐歌曲。每首歌用返回的 card 标记展示，默认推荐三首。"
    parameters = {
        "type": "object",
        "properties": {
            "query": {
                "type": "string",
                "description": "歌曲搜索关键词，例如歌名、歌手或两者的组合",
                "minLength": 1,
                "maxLength": MAX_QUERY_LENGTH,
            },
            "limit": {
                "type": "integer",
                "description": "需要的歌曲总数",
                "minimum": 1,
                "maximum": MAX_LIMIT,
                "default": DEFAULT_LIMIT,
            },
        },
        "required": ["query"],
        "additionalProperties": False,
    }

    async def run(
        self, context: ToolContext, *, query: str, limit: int = DEFAULT_LIMIT
    ) -> ToolResult:
        if not isinstance(query, str) or not 1 <= len(query.strip()) <= MAX_QUERY_LENGTH:
            raise ValueError(f"搜索关键词长度应为 1 到 {MAX_QUERY_LENGTH} 个字符")
        if isinstance(limit, bool) or not isinstance(limit, int) or not 1 <= limit <= MAX_LIMIT:
            raise ValueError(f"歌曲数量应为 1 到 {MAX_LIMIT} 的整数")

        try:
            async with httpx.AsyncClient(
                trust_env=False, timeout=5, headers={"User-Agent": "Mozilla/5.0"}
            ) as client:
                songs = await search_songs(client, query.strip(), limit)
        except MusicSearchUnavailable:
            return ToolResult("音乐搜索暂时不可用，请稍后再试。")

        return ToolResult(
            json.dumps({"songs": [asdict(song) for song in songs]}, ensure_ascii=False)
        )
