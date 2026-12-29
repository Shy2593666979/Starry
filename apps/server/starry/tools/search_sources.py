"""Public search result pages. No article fetches, browser automation or logins."""

import asyncio
import json
import re
from datetime import datetime, timedelta
from html.parser import HTMLParser
from urllib.parse import urlsplit

import httpx

from starry.db.time import beijing_now

_ENDPOINTS = {
    "so_web": ("https://www.so.com/s", "q", {}),
    "so_news": ("https://news.so.com/ns", "q", {"rank": "pdate", "src": "sort_time", "j": "0"}),
    "toutiao": ("https://so.toutiao.com/search", "keyword", {"pd": "information"}),
}


def _link(url):
    try:
        p = urlsplit(url)
        if p.scheme in {"http", "https"} and p.hostname and not p.username:
            return url
    except ValueError:
        pass
    return ""


class _Results(HTMLParser):
    def __init__(self, source):
        super().__init__()
        self.source = source
        self.rows = []
        self.stack = []
        self.row = {}

    def handle_starttag(self, tag, attrs):
        if tag in {"img", "br", "input", "meta", "link", "hr", "source", "wbr", "path", "use"}:
            return
        a = dict(attrs)
        classes = (a.get("class") or "").split()
        tt = self.source == "toutiao"
        if tag == "li" and "res-list" in classes and not tt:
            self.stack.clear()
        if not self.stack:
            if not ("result-content" in classes if tt else tag == "li" and "res-list" in classes):
                return
            self.row = {"title": "", "snippet": "", "url": ""}
            if tt:
                try:
                    info = json.loads(a.get("cr-params") or "{}")
                    gid = str(info.get("gid", ""))
                    if re.fullmatch(r"\d{10,24}", gid):
                        self.row["url"] = f"https://toutiao.com/group/{gid}/"
                        self.row["title"] = str(info.get("title") or "")[:160]
                except (ValueError, AttributeError):
                    pass
            self.stack.append((tag, ""))
            return
        field = self.stack[-1][1]
        if tt:
            if "l-card-title" in classes and not self.row["title"]:
                field = "title"
            elif "l-paragraph" in classes:
                field = "snippet"
            elif "l-source" in classes:
                field = "byline"
        else:
            if tag == "h3":
                field = "title"
            elif "summary" in classes or "res-desc" in classes:
                field = "snippet"
            elif "sitename" in classes:
                field = "publisher"
            elif "time" in classes:
                field = "time"
            if (
                tag == "a"
                and (field == "title" or self.source == "so_news")
                and not self.row["url"]
            ):
                self.row["url"] = _link(a.get("data-mdurl") or a.get("href") or "")
        self.stack.append((tag, field))

    def handle_data(self, data):
        if self.stack and (field := self.stack[-1][1]):
            self.row[field] = (self.row.get(field, "") + data)[:600]

    def handle_endtag(self, tag):
        if not self.stack or self.stack[-1][0] != tag:
            return
        self.stack.pop()
        if self.stack:
            return
        row = {k: " ".join(v.split()) for k, v in self.row.items()}
        if not row["title"] or not row["url"]:
            return
        if self.source == "so_web" and (
            not row["snippet"] or urlsplit(row["url"]).hostname in {"news.so.com", "video.so.com"}
        ):
            return
        if byline := row.pop("byline", ""):
            stamp = re.search(
                r"(刚刚|\d+(?:小时|分钟|秒|天)前|(?:今天|昨天|前天)\s*\d\d?:\d\d|(?:\d{4}年)?\d+月\d+日)$",
                byline,
            )
            if stamp:
                row["time"] = stamp[0]
                byline = byline[: stamp.start()]
            row["publisher"] = byline.strip()
        row["snippet"] = (
            row["snippet"]
            .replace("[br]", " ")
            .replace('微信里点"发现",扫一下 二维码便可将本文分享至朋友圈。', "")
            .strip()[:420]
        )
        row["provider"] = self.source
        self.rows.append(row)


def parse_page(source, html):
    parser = _Results(source)
    parser.feed(html)
    return parser.rows[:15]


async def fetch_source(client, source, query, headers):
    url, key, params = _ENDPOINTS[source]
    try:
        async with asyncio.timeout(3.5 if source != "so_web" else 2):
            async with client.stream(
                "GET", url, params={key: query, **params}, headers=headers, follow_redirects=False
            ) as response:
                response.raise_for_status()
                data = bytearray()
                async for chunk in response.aiter_bytes():
                    data.extend(chunk)
                    if len(data) > 3000000:
                        break
            return await asyncio.to_thread(parse_page, source, data.decode("utf-8", "replace"))
    except (TimeoutError, httpx.HTTPError, ValueError, AssertionError):
        return []


def _published(label, now):
    label = label.strip()
    if label == "刚刚":
        return now
    if m := re.fullmatch(r"(\d+)\s*(小时|分钟|秒|天)前", label):
        scale = {"天": 86400, "小时": 3600, "分钟": 60, "秒": 1}
        return now - timedelta(seconds=min(int(m[1]), 365000) * scale[m[2]])
    if m := re.fullmatch(r"(今天|昨天|前天)\s*(\d{1,2}):(\d\d)", label):
        if int(m[2]) < 24 and int(m[3]) < 60:
            return now.replace(hour=int(m[2]), minute=int(m[3])) - timedelta(
                days=["今天", "昨天", "前天"].index(m[1])
            )
    no_year = re.fullmatch(r"\d+月\d+日", label)
    if no_year:
        label = f"{now.year}年{label}"
    for fmt in ("%Y-%m-%d %H:%M", "%Y年%m月%d日"):
        try:
            d = datetime.strptime(label, fmt).replace(tzinfo=now.tzinfo)
            if d > now:
                return d.replace(year=now.year - 1) if no_year else None
            return d
        except ValueError:
            continue
    return None


def combine(groups, request, deep):
    """Interleave providers for basic queries. Rank news before applying caller limits."""
    now = beijing_now()
    window = None
    if re.search("昨天|昨日|上周|上月|去年|历史|回顾|过去一个月", request):
        window = None
    elif re.search("周报|一周|本周|近7天", request):
        window = 7
    elif re.search("日报|早报|晚报|今日|今天|24小时", request):
        window = 1
    candidates = []
    for group in groups:
        for rank, item in enumerate(group):
            row = item.copy()
            title = row["title"]
            if deep and re.search("百度百科|维基百科|Wikipedia", title, re.I):
                continue
            score = -rank
            if deep:
                label = row.pop("time", "")
                if not label:
                    match = re.match(
                        r"(\d+\s*(?:小时|分钟|天)前|\d{4}年\d+月\d+日)", row.get("snippet", "")
                    )
                    label = match[0] if match else ""
                date = _published(label, now)
                if date:
                    age = now - date
                    if window and age >= timedelta(days=window):
                        continue
                    row["published"] = date.strftime("%Y-%m-%d %H:%M")
                    score += 12 if age < timedelta(days=1) else 4 if age < timedelta(days=7) else 0
                if label:
                    row["time_label"] = label
                if row.get("provider") and row.get("publisher"):
                    score += 3
                if re.search(
                    "ETF|涨停|龙虎榜|申购|资金流向|股价|大宗交易|新股定价|获逾.+认购", title, re.I
                ) and not re.search("ETF|财经|股|金融|投资|基金", request, re.I):
                    score -= 18
                if re.search(r"优惠券|到手价|限免|渲染图|爆料|开售|领券", title) and not re.search(
                    r"优惠|价格|限免|爆料|开售|促销", request
                ):
                    score -= 16
                if re.search(r"十大科技新闻|今日科技头条|今日重点关注|新闻汇总", title):
                    score -= 6
                if re.search("ETF|新股定价|龙虎榜", row.get("snippet", ""), re.I) and not re.search(
                    "财经|股|基金|投资|金融|ETF", request, re.I
                ):
                    score -= 12
                if re.search(
                    "科技大学|科技学院|集团.*新品发布会|课题研讨会|走进.*感受|品牌盛典", title
                ) and not re.search("大学|学院|新品发布会|研讨会|教育", request):
                    score -= 10
                if re.search(
                    "首次|突破|新规|开源|发布报告|新发现|研究发现|最新成果|重大进展|正式发布", title
                ):
                    score += 3
                if len(row.get("snippet", "")) < 15:
                    score -= 3
            if deep:
                row["_rank"] = score + rank
            candidates.append((score, row))
    return [row for _, row in sorted(candidates, key=lambda pair: -pair[0])]


def similar_title(a, b):
    """Conservative bigram overlap; keep stories about distinct numbered releases."""
    if min(len(a), len(b)) < 14:
        return False

    def grams(s):
        return set(zip(s, s[1:], strict=False))

    left, right = grams(a), grams(b)
    overlap = len(left & right)
    if overlap >= 0.78 * max(len(left), len(right)):
        return re.findall(r"\d+", a) == re.findall(r"\d+", b)
    amounts = r"\d+(?:亿|万亿|万|千)(?:美元|元|人|辆|台)"
    return overlap >= 0.48 * min(len(left), len(right)) and bool(
        set(re.findall(amounts, a)) & set(re.findall(amounts, b))
    )
