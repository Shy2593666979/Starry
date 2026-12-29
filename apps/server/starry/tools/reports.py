import json
import re
from dataclasses import replace
from datetime import timedelta
from urllib.parse import urlsplit
from uuid import uuid4

from sqlalchemy import Column, ForeignKey, String, Text
from sqlmodel import Field, SQLModel, select

from starry.db.models import Message
from starry.db.time import beijing_now
from starry.tools.base import BaseTool, ToolResult


class Report(SQLModel, table=True):
    id: str = Field(default_factory=lambda: str(uuid4()), primary_key=True, max_length=36)
    user_id: str = Field(index=True, max_length=36)
    conversation_id: str = Field(
        sa_column=Column(
            String(36), ForeignKey("conversations.id", ondelete="CASCADE"), nullable=False
        )
    )
    payload: str = Field(sa_column=Column(Text, nullable=False))
    bookmarked: bool = False


_MARKER = re.compile(r"\[\[report:([a-f0-9-]{36})\]\]")


async def expand_report_history(session, conversation_id, history):
    """Keep follow-up questions about an article grounded in the delivered edition."""
    ids = [
        key for msg in history if msg.role == "assistant" for key in _MARKER.findall(msg.content)
    ]
    if not ids:
        return history
    rows = await session.exec(
        select(Report).where(Report.conversation_id == conversation_id, Report.id.in_(ids[-2:]))
    )
    summaries = {}
    for row in rows:
        data = json.loads(row.payload)
        summaries[row.id] = (
            data["date"]
            + " "
            + data["title"]
            + "\n"
            + "\n".join(entry["title"] + "：" + entry["body"][:200] for entry in data["items"])
        )
    return [
        replace(msg, content=_MARKER.sub(lambda m: summaries.get(m[1], "[简报]"), msg.content))
        if msg.role == "assistant"
        else msg
        for msg in history
    ]


async def recent_sources(session, cid):
    messages = await session.exec(
        select(Message.content)
        .where(
            Message.conversation_id == cid,
            Message.role == "assistant",
            Message.created_at >= beijing_now() - timedelta(hours=24),
            Message.content.contains("[[report:"),
        )
        .order_by(Message.created_at.desc())
        .limit(10)
    )
    ids = [key for text in messages for key in _MARKER.findall(text)]
    if not ids:
        return frozenset()
    payloads = await session.exec(
        select(Report.payload).where(Report.conversation_id == cid, Report.id.in_(ids))
    )
    return frozenset(
        item["source"]
        for payload in payloads
        for item in json.loads(payload)["items"]
        if item.get("source")
    )


def report_request(text):
    return text if re.search(r"早报|晚报|周报|日报|简报|新闻|资讯|快讯", text) else ""


def report_target(request, depth):
    number = re.search(
        r"(?<!\d)(1[0-2]|[1-9]|十二|十一|[一二两三四五六七八九十])\s*(?:条|则|篇)", request
    )
    if number:
        token = number[1].replace("两", "二")
        if token.isdecimal():
            return int(token)
        return ("一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二").index(
            token
        ) + 1
    return 10 if depth == "deep" else 5


def index_search(ctx, content):
    """Give the model short references scoped to this turn, never accept invented URLs."""
    try:
        data = json.loads(content)
    except ValueError:
        return content
    if not isinstance(data, dict):
        return content
    for key, field, prefix in (("results", "url", "s"), ("images", "image_url", "p")):
        for row in data.get(key) or []:
            if not isinstance(row, dict) or not isinstance(url := row.get(field), str):
                continue
            try:
                parsed = urlsplit(url)
                if (
                    not parsed.hostname
                    or parsed.scheme not in ("http", "https")
                    or parsed.username is not None
                ):
                    continue
            except ValueError:
                continue
            ref = prefix + str(len(ctx.report_refs) + 1)
            ctx.report_refs[ref] = url
            row["report_ref"] = ref
    if ctx.report_request:
        data.pop("image_delivery", None)
        target = report_target(ctx.report_request, data.get("depth", "deep"))
        data["report_delivery"] = (
            f"本期目标为{target}条不同资讯，有足够可靠来源时请一次写满{target}条。"
            "如果结果不够，可换关键词补搜一次。每条正文简洁，不能拆分同一事件凑数。"
            "选题先看用户指定领域和发布时间，再看影响范围与实际变化，不能因有配图优先。"
            "同一事件多家报道合并，尽量覆盖不同领域和来源；除非用户指定，跳过营销、传闻、限免、常规开售和小版本更新。"
            "只报道有可靠依据且在用户要求时间内的事实。标题说清变化，正文说明影响谁、影响什么、有哪些限制。不要罗列配色、价格或参数。厂商宣称的性能需注明出处，摘要未提及的细节不能推测。"
            "不要照搬标题、堆参数或虚构个人关联。没有依据时少发或直接说明。"
            "按用户要求用create_report交付简报，网页用s编号，照片用p编号。补搜后仍不足时按实际可信条数生成，没图就省略，切勿编造。"
        )
    if not ctx.report_refs:
        return content
    return json.dumps(data, ensure_ascii=False)


class ReportTool(BaseTool):
    name = "create_report"
    description = (
        "用户要现在读早报、日报、周报、新闻简报时，用此工具一次生成可点开的成品，勿重复输出正文。"
        "预约以后发送请用create_agreement。新闻须先用web_search(include_images=true)核对时效和来源。"
        "每条用对应网页的report_ref作为source，只有图片确实匹配该条才填图片的report_ref作为photo，没图就省略。"
        "浅度简报5条，深度简报10条，用户指定数量优先。个人总结可不填来源。intro写一句搭子口吻的引言。"
    )
    parameters = {
        "type": "object",
        "required": ["title", "items"],
        "properties": {
            "title": {"type": "string", "description": "简短刊名，如科技早报、每周资讯"},
            "intro": {"type": "string"},
            "items": {
                "type": "array",
                "minItems": 1,
                "maxItems": 12,
                "items": {
                    "type": "object",
                    "required": ["title", "body"],
                    "properties": {
                        "title": {"type": "string", "description": "一句简洁标题，建议14字以内"},
                        "body": {"type": "string", "description": "正文纯文字，不加链接或图片标记"},
                        "source": {"type": "string", "description": "网页编号，例如s1"},
                        "photo": {"type": "string", "description": "可省略，例如p4"},
                    },
                },
            },
        },
    }

    async def run(self, context, title, items, intro="", **kwargs):
        if not context.conversation_id or context.group_id:
            raise ValueError("仅支持单聊")

        def plain(value, limit):
            if (
                not isinstance(value, str)
                or not value.strip()
                or len(value) > limit
                or "[[" in value
                or "://" in value
            ):
                raise ValueError("请提供长度合适的纯文字")
            return value.strip()

        title = plain(title, 16)
        intro = plain(intro or f"{title}整理好啦～", 120)
        if not isinstance(items, list) or not 1 <= len(items) <= 12:
            raise ValueError("需要1到12条内容")
        entries = []
        if context.report_searches:
            depth = context.report_searches[0][0]
            items = items[: report_target(context.report_request, depth)]
        for item in items:
            if not isinstance(item, dict):
                raise ValueError("请分条填写")
            entry = {"title": plain(item.get("title"), 80), "body": plain(item.get("body"), 1000)}
            for field, prefix in (("source", "s"), ("photo", "p")):
                key = item.get(field)
                if isinstance(key, str) and key.startswith(prefix) and key in context.report_refs:
                    entry[field] = context.report_refs[key]
            entries.append(entry)
        if any(word in title for word in ("新闻", "早报", "资讯", "晚报", "快讯")) and not all(
            "source" in e for e in entries
        ):
            raise ValueError("请先搜索并为每条新闻填写有效的网页report_ref，无法核实的不要发布")
        payload = dict(
            title=title,
            items=entries,
            date=beijing_now().date().isoformat(),
            name=context.user.assistant_name or "搭子",
        )
        report = Report(
            user_id=context.user.id,
            conversation_id=context.conversation_id,
            payload=json.dumps(payload, ensure_ascii=False),
        )
        context.session.add(report)
        return ToolResult(content=intro, report_marker=f"[[report:{report.id}]]")
