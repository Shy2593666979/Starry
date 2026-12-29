import asyncio
import json
from contextlib import aclosing

import httpx
import pytest
from fastapi import Request

from starry.api.dependencies import select_music_provider
from starry.services.music import MusicSearchUnavailable, search_songs
from starry.tools.music import MusicSearchTool
from starry.utils.reply_images import ReplyImageReferences
from starry.utils.segments import split_complete_segments
from starry.utils.speech_text import spoken_text
from starry.utils.stickers.content import model_sticker_text, preview_content


def test_music_delivery():
    refs = ReplyImageReferences()
    song = dict(platform="qq", id="0039MnYb0qxYhV", name="晴天", artist="周杰伦", cover=None)
    result = refs.register_music(json.dumps({"songs": [song, song]}))
    card = json.loads(model_sticker_text(result))["songs"][0]["card"]
    assert not refs.feed(card[:5])
    text = refs.feed(card[5:] + card + "[[music:missing]]", final=True)
    parts, tail = split_complete_segments(text, final=True)
    assert len(parts) == 1 and not tail
    assert preview_content(parts[0]) == model_sticker_text(parts[0]) == "[音乐] 晴天 · 周杰伦"
    assert not spoken_text(text)


def test_streamed_music_summary_resolves_only_a_known_song():
    refs = ReplyImageReferences()
    song = dict(platform="netease", id="123", name="淡淡的歌", artist="许飞")
    refs.register_music(json.dumps({"songs": [song]}))
    summary = "[音乐] 淡淡的歌 · 许飞"
    text = "".join(refs.feed(c) for c in summary + "\n")
    assert "[[music:" in text and preview_content(text).strip() == summary
    assert not refs.feed("[[music:song_1]]", final=True)
    unknown = "[音乐] 淡淡的歌 · 其他人"
    assert refs.feed(unknown, final=True) == unknown


def test_tool_contract():
    schema = MusicSearchTool.parameters
    assert set(schema["properties"]) == {"query", "limit"}
    assert schema["required"] == ["query"]
    assert schema["properties"]["limit"]["default"] == 3
    assert not schema["additionalProperties"]


@pytest.mark.parametrize("limit", [True, 0, 101, "3", 1.2])
async def test_invalid_limit(limit):
    with pytest.raises(ValueError):
        await MusicSearchTool().run(None, query="歌", limit=limit)


async def test_keywords_only():
    with pytest.raises(ValueError):
        await MusicSearchTool().run(None, query="  ")
    for argument in ({"platform": "qq"}, {"mode": "playlist"}):
        with pytest.raises(TypeError):
            await MusicSearchTool().run(None, query="歌曲", **argument)


def _response(request: httpx.Request) -> httpx.Response:
    params = request.url.params
    if request.url.host == "c.y.qq.com":
        assert params["w"] == "周杰伦" and params["n"] == "3"
        rows = [
            {"songmid": f"1234567{i}", "songname": name, "singer": [{"name": "周杰伦"}]}
            for i, name in enumerate(["晴天", "七里香", "稻香"])
        ]
        return httpx.Response(200, json={"data": {"song": {"list": rows}}})
    if request.url.path == "/api/song/detail":
        return httpx.Response(503)
    assert request.url.path == "/api/search/get/web"
    assert params["s"] == "周杰伦" and params["type"] == "1" and params["limit"] == "3"
    rows = [
        {"id": 1, "name": "晴天", "artists": [{"name": "周杰伦"}]},
        {"id": 2, "name": "夜曲", "ar": [{"name": "周杰伦"}]},
    ]
    return httpx.Response(200, json={"code": 200, "result": {"songs": rows}})


async def test_default_limit_and_card_metadata(monkeypatch):
    client = httpx.AsyncClient(transport=httpx.MockTransport(_response))
    monkeypatch.setattr(httpx, "AsyncClient", lambda **kwargs: client)
    result = await MusicSearchTool().run(None, query=" 周杰伦 ")
    songs = json.loads(result.content)["songs"]
    assert [song["name"] for song in songs] == ["晴天", "夜曲"]
    assert songs[-1]["cover"] is None
    refs = ReplyImageReferences()
    cards = json.loads(refs.register_music(result.content))["songs"]
    assert all(set(card) == {"name", "artist", "card"} for card in cards)
    assert len({card["card"] for card in cards}) == 2


async def _preferred(provider, operation):
    request = Request({"type": "http", "headers": [(b"x-music-provider", provider)]})
    async with aclosing(select_music_provider(request)) as dependency:
        await anext(dependency)
        task = asyncio.create_task(operation)
    return await task


@pytest.mark.parametrize("provider", [b"qq", b"netease", b"unknown"])
async def test_only_selected_provider(provider):
    expected = "qq" if provider == b"qq" else "netease"

    def fetch(request):
        assert request.url.host == ("c.y.qq.com" if expected == "qq" else "music.163.com")
        return _response(request)

    async with httpx.AsyncClient(transport=httpx.MockTransport(fetch)) as client:
        songs = await _preferred(provider, search_songs(client, "周杰伦", 3))
        assert songs[0].name == "晴天"
        assert all(song.platform == expected for song in songs)


async def test_default_failure_does_not_query_qq():
    def fetch(request):
        assert request.url.host == "music.163.com"
        return httpx.Response(503)

    transport = httpx.MockTransport(fetch)
    async with httpx.AsyncClient(transport=transport) as client:
        with pytest.raises(MusicSearchUnavailable):
            await search_songs(client, "歌", 3)


async def test_explicit_limit_uses_default_platform():
    def fetch(request):
        params = request.url.params
        if request.url.host == "c.y.qq.com":
            assert params["n"] == "2"
            rows = [
                {"songmid": "12345678", "songname": "A"},
                {"songmid": "12345679", "songname": "B"},
            ]
            return httpx.Response(200, json={"data": {"song": {"list": rows}}})
        assert params["limit"] == "2"
        row = {"id": 1, "name": "C", "album": {"picUrl": "http://p1.music.126.net/a.jpg"}}
        return httpx.Response(200, json={"code": 200, "result": {"songs": [row]}})

    async with httpx.AsyncClient(transport=httpx.MockTransport(fetch)) as client:
        songs = await search_songs(client, "关键词", 2)
    assert [song.name for song in songs] == ["C"]
    assert songs[0].cover == "https://p1.music.126.net/a.jpg"


async def test_qq_search_falls_back_to_suggestions_with_album_cover():
    def fetch(request):
        if request.url.path.endswith("smartbox_new.fcg"):
            row = {"mid": "0039MnYb0qxYhV", "name": "晴天", "singer": "周杰伦"}
            return httpx.Response(200, json={"data": {"song": {"itemlist": [row]}}})
        if request.url.host == "u.y.qq.com":
            mid = "0039MnYb0qxYhV"
            assert json.loads(request.url.params["data"])[mid]["param"]["song_mid"] == mid
            track = {"mid": mid, "album": {"mid": "000MkMni19ClKG"}}
            return httpx.Response(200, json={mid: {"data": {"track_info": track}}})
        return httpx.Response(500)

    async with httpx.AsyncClient(transport=httpx.MockTransport(fetch)) as client:
        (song,) = await _preferred(b"qq", search_songs(client, "晴天", 3))
    assert (song.name, song.artist) == ("晴天", "周杰伦")
    assert song.cover == "https://y.gtimg.cn/music/photo_new/T002R300x300M000000MkMni19ClKG.jpg"
