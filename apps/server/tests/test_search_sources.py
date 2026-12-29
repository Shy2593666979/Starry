import json
from types import SimpleNamespace

import httpx
import pytest

from starry.tools.search_sources import combine, similar_title
from starry.tools.web_search import WebSearchTool


@pytest.mark.parametrize("depth", ["basic", "deep", None])
async def test_channels(depth):
    urls = []

    async def respond(request):
        host = request.url.host
        urls.append(host)
        if host == "cn.bing.com":
            raise httpx.ReadTimeout("timeout")
        if host == "www.so.com":
            return httpx.Response(
                200,
                text='<li class="res-list"><h3><a data-mdurl="https://news.test/web">普通网页</a>'
                '</h3><p class="res-desc">相关网页</p></li>',
            )
        if host == "news.so.com":
            assert request.url.params["rank"] == "pdate"
            return httpx.Response(
                200,
                text='<li class="res-list"><a href="https://news.test/story">'
                '<h3>新发布的<em>研究</em></h3><p class="summary">具体研究结果摘要内容</p>'
                '<span class="time">1小时前</span></a></li>',
            )
        assert host == "so.toutiao.com"
        assert request.url.params["pd"] == "information"
        return httpx.Response(
            200,
            text="""<div class="result-content"
             cr-params='{"gid":"1234567890123","title":"不同主题的新闻"}'>
        <div class="l-paragraph">这是一篇新闻摘要</div>
        <div class="l-source">日报<a>12分钟前</a></div></div>""",
        )

    tool = WebSearchTool()
    async with httpx.AsyncClient(transport=httpx.MockTransport(respond)) as client:
        tool._client = client
        ctx = SimpleNamespace(
            report_request="科技早报" if depth is None else "", report_searches=[]
        )
        result = await tool.run(ctx, query=["科技"], **({"depth": depth} if depth else {}))
        rows = json.loads(result.content)["results"]
        if depth == "basic":
            assert sorted(urls) == ["cn.bing.com", "www.so.com"]
            assert rows[0]["url"] == "https://news.test/web"
        else:
            assert sorted(urls) == ["cn.bing.com", "news.so.com", "so.toutiao.com"]
            assert {r["title"] for r in rows} == {"新发布的研究", "不同主题的新闻"}
            assert all(r["published"] for r in rows)
            assert next(r for r in rows if r["provider"] == "toutiao")["publisher"] == "日报"


async def test_invalid_depth():
    with pytest.raises(ValueError, match="depth"):
        await WebSearchTool().run(None, query=["人工智能"], depth="other")


def test_daily_and_weekly():
    rows = [
        dict(title="芯片发布", time="2天前"),
        dict(title="人工_百度百科"),
        dict(title="科研进展", time="5分钟前"),
    ]
    assert [r["title"] for r in combine([rows], "日报", True)] == ["科研进展"]
    assert [r["title"] for r in combine([rows], "周报", True)] == ["科研进展", "芯片发布"]
    assert similar_title(
        "2026年全球存储半导体市场预计首破1万亿美元三星电子预计重夺DRAM营收份额首位".lower(),
        "机构预计全球存储半导体市场将首次突破1万亿美元三星电子DRAM市场份额超SK海力士".lower(),
    )
    assert not similar_title(
        "某公司正式发布智能设备最新产品型号11", "某公司正式发布智能设备最新产品型号12"
    )
