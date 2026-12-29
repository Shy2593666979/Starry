"""Search song metadata on the requesting device's preferred provider."""

import asyncio
import json
import re
from collections.abc import Awaitable
from contextvars import ContextVar
from dataclasses import dataclass
from html import unescape
from typing import Any, Literal
from urllib.parse import urlsplit

import httpx


class MusicSearchUnavailable(Exception):
    """The selected provider did not return a valid search response."""


@dataclass(frozen=True, slots=True)
class Song:
    platform: Literal["qq", "netease"]
    id: str
    name: str
    artist: str
    cover: str | None


def _text(value: object) -> str:
    return unescape(value).strip()[:150] if isinstance(value, str) else ""


def _artists(rows: Any) -> str:
    if not isinstance(rows, list):
        return "未知歌手"
    names = [_text(row.get("name")) for row in rows if isinstance(row, dict)]
    return " / ".join(filter(None, names))[:150] or "未知歌手"


def _qq_cover(album: object) -> str | None:
    if isinstance(album, str) and re.fullmatch("[a-zA-Z0-9]+", album):
        return f"https://y.gtimg.cn/music/photo_new/T002R300x300M000{album}.jpg"
    return None


async def _qq_suggestions(client: httpx.AsyncClient, query: str, limit: int) -> list[Song]:
    """Smartbox returns song IDs but no artwork. Request album metadata in one batch."""
    response = await client.get(
        "https://c.y.qq.com/splcloud/fcgi-bin/smartbox_new.fcg",
        params={"key": query, "format": "json"},
    )
    response.raise_for_status()
    rows = response.json()["data"]["song"]["itemlist"]
    songs = {}
    for row in rows[:limit]:
        if not isinstance(row, dict):
            continue
        mid = _text(row.get("mid"))
        name = _text(row.get("name"))
        if name and re.fullmatch("[a-zA-Z0-9]{8,24}", mid):
            songs[mid] = (name, _text(row.get("singer")) or "未知歌手")
    if not songs:
        return []

    requests = {
        mid: {
            "module": "music.pf_song_detail_svr",
            "method": "get_song_detail_yqq",
            "param": {"song_mid": mid},
        }
        for mid in songs
    }
    covers = {}
    try:
        details = await client.get(
            "https://u.y.qq.com/cgi-bin/musicu.fcg",
            params={"data": json.dumps(requests)},
            timeout=2,
        )
        details.raise_for_status()
        for item in details.json().values():
            if isinstance(item, dict) and isinstance(item.get("data"), dict):
                track = item["data"].get("track_info") or {}
                if isinstance(track, dict) and isinstance(track.get("album"), dict):
                    covers[track.get("mid")] = _qq_cover(track["album"].get("mid"))
    except (httpx.HTTPError, ValueError, TypeError):
        pass
    return [Song("qq", mid, name, artist, covers.get(mid)) for mid, (name, artist) in songs.items()]


async def _qq(client: httpx.AsyncClient, query: str, limit: int) -> list[Song]:
    try:
        return await _qq_search(client, query, limit)
    except (httpx.HTTPError, ValueError, KeyError, TypeError):
        return await _qq_suggestions(client, query, limit)


async def _qq_search(client: httpx.AsyncClient, query: str, limit: int) -> list[Song]:
    response = await client.get(
        "https://c.y.qq.com/soso/fcgi-bin/client_search_cp",
        timeout=2,
        params={"w": query, "format": "json", "p": 1, "n": limit},
    )
    response.raise_for_status()
    rows = response.json()["data"]["song"]["list"]
    if not isinstance(rows, list):
        raise ValueError("Invalid QQ Music response")

    songs = []
    for row in rows:
        if not isinstance(row, dict):
            continue
        mid = _text(row.get("songmid"))
        name = _text(row.get("songname"))
        if not name or not re.fullmatch("[a-zA-Z0-9]{8,24}", mid):
            continue
        cover = _qq_cover(row.get("albummid"))
        songs.append(Song("qq", mid, name, _artists(row.get("singer")), cover))
    return songs


def _netease_cover(row: dict[str, Any]) -> str | None:
    album = row.get("album") or row.get("al")
    url = album.get("picUrl") if isinstance(album, dict) else None
    if not isinstance(url, str) or len(url) > 1024:
        return None
    try:
        link = urlsplit(url)
    except ValueError:
        return None
    if link.scheme in ("http", "https") and link.netloc.endswith(".music.126.net"):
        return link._replace(scheme="https").geturl()
    return None


async def _netease_get(client: httpx.AsyncClient, path: str, **params: str | int) -> dict:
    response = await client.get(
        "https://music.163.com/api/" + path,
        params=params,
        headers={"Referer": "https://music.163.com/"},
    )
    response.raise_for_status()
    data = response.json()
    if not isinstance(data, dict) or data.get("code") != 200:
        raise ValueError("Invalid NetEase response")
    return data


async def _netease(client: httpx.AsyncClient, query: str, limit: int) -> list[Song]:
    data = await _netease_get(client, "search/get/web", s=query, type=1, limit=limit, offset=0)
    result = data["result"]
    if not isinstance(result, dict):
        raise ValueError("Invalid NetEase search result")
    rows = result.get("songs") or []
    if not isinstance(rows, list):
        raise ValueError("Invalid NetEase songs")
    tracks = {}
    for row in rows[:limit]:
        if not isinstance(row, dict):
            continue
        sid = row.get("id")
        if (
            isinstance(sid, int)
            and not isinstance(sid, bool)
            and sid > 0
            and _text(row.get("name"))
        ):
            tracks[sid] = row

    missing = [sid for sid, row in tracks.items() if not _netease_cover(row)]
    covers = {}
    if missing:
        # Missing artwork must not invalidate an otherwise usable song.
        try:
            details = await _netease_get(client, "song/detail", ids=json.dumps(missing))
            covers = {
                row["id"]: _netease_cover(row)
                for row in details["songs"]
                if isinstance(row, dict) and isinstance(row.get("id"), int)
            }
        except (httpx.HTTPError, ValueError, KeyError, TypeError):
            pass

    return [
        Song(
            "netease",
            str(sid),
            _text(row["name"]),
            _artists(row.get("artists") or row.get("ar")),
            _netease_cover(row) or covers.get(sid),
        )
        for sid, row in tracks.items()
    ]


async def _try_search(request: Awaitable[list[Song]]) -> list[Song] | None:
    """Distinguish a failed search from a successful search with no matches."""
    try:
        async with asyncio.timeout(8):
            return await request
    except (httpx.HTTPError, TimeoutError, KeyError, ValueError, TypeError):
        return None


# Chat tasks inherit this value at creation, including group replies.
music_provider = ContextVar("music_provider", default="netease")


async def search_songs(client: httpx.AsyncClient, query: str, limit: int) -> list[Song]:
    search = _qq if music_provider.get() == "qq" else _netease
    songs = await _try_search(search(client, query, limit))
    if songs is None:
        raise MusicSearchUnavailable
    unique: dict[tuple[str, str], Song] = {}
    for song in songs:
        unique.setdefault((song.name.casefold(), song.artist.casefold()), song)
        if len(unique) == limit:
            break
    return list(unique.values())
