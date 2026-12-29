import json
from datetime import date, datetime, timedelta
from typing import Literal
from uuid import uuid4

from pydantic import BaseModel, ConfigDict
from pydantic import Field as Param
from sqlalchemy import Column, ForeignKey, String
from sqlmodel import Field, SQLModel, select

from starry.db.models import Conversation
from starry.db.time import BEIJING_TIMEZONE, beijing_now
from starry.tools.base import BaseTool, ToolResult


class Agreement(SQLModel, table=True):
    id: str = Field(default_factory=lambda: str(uuid4()), primary_key=True, max_length=36)
    conversation_id: str = Field(
        sa_column=Column(
            String(36),
            ForeignKey("conversations.id", ondelete="CASCADE"),
            index=True,
            nullable=False,
        )
    )
    user_id: str = Field(index=True, max_length=36)
    content: str = Field(max_length=500)
    title: str = Field(max_length=40)
    clock: str
    repeat: str
    start: str
    due: int | None = Field(index=True)
    lease: int = 0
    version: int = 0


class AgreementRecord(SQLModel, table=True):
    id: str = Field(primary_key=True, max_length=36)
    conversation_id: str = Field(
        sa_column=Column(
            String(36),
            ForeignKey("conversations.id", ondelete="CASCADE"),
            index=True,
            nullable=False,
        )
    )
    user_id: str = Field(index=True, max_length=36)
    agreement_id: str = Field(index=True, max_length=36)
    title: str
    content: str = Field(max_length=2000)
    sent: str


class Edit(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    content: str = Param(min_length=1, max_length=500)
    title: str = Param(default="", max_length=40)
    clock: str = Param(pattern=r"^([01][0-9]|2[0-3]):[0-5][0-9]$")
    repeat: Literal["一次", "每天", "工作日"]
    start: date | None = None


def next_due(item, now):
    day = max(date.fromisoformat(item.start), now.date())
    if item.repeat == "一次":
        day = date.fromisoformat(item.start)
    dt = datetime.combine(day, datetime.strptime(item.clock, "%H:%M").time(), BEIJING_TIMEZONE)
    if dt <= now:
        if item.repeat == "一次":
            return None
        dt += timedelta(days=1)
    while item.repeat == "工作日" and dt.weekday() > 4:
        dt += timedelta(days=1)
    return int(dt.timestamp())


def public(item):
    return {
        k: getattr(item, k)
        for k in ("id", "title", "content", "clock", "repeat", "start", "version")
    }


async def manage(ctx, action, **args):
    s = ctx.session
    cid = ctx.conversation_id
    uid = ctx.user.id
    if ctx.group_id or not cid:
        raise ValueError("请在单聊中管理搭子约定")
    chat = await s.get(Conversation, cid)
    if not chat or chat.user_id != uid:
        raise ValueError("会话不可用")
    if action == "records":
        q = select(AgreementRecord).where(
            AgreementRecord.user_id == uid, AgreementRecord.conversation_id == cid
        )
        if args.get("id"):
            q = q.where(AgreementRecord.agreement_id == args["id"])
        return [
            dict(title=x.title, content=x.content, sent=x.sent)
            for x in (await s.exec(q.order_by(AgreementRecord.sent.desc()).limit(100))).all()
        ]
    q = select(Agreement).where(
        Agreement.user_id == uid, Agreement.conversation_id == cid, Agreement.due.is_not(None)
    )
    if action == "list":
        return [public(x) for x in (await s.exec(q.order_by(Agreement.due))).all()]
    now = beijing_now()
    if action in ("update", "delete"):
        item = (
            await s.exec(q.where(Agreement.id == args.pop("id", None)).with_for_update())
        ).first()
        if not item:
            raise ValueError("未找到当前搭子的约定，请重新查询")
        if args.pop("version", None) != item.version:
            raise ValueError("约定已变化，请重新查询")
        if action == "delete":
            await s.delete(item)
            await s.commit()
            return {"deleted": True}
        data = public(item)
        for k in ("id", "version"):
            data.pop(k)
        if "content" in args and "title" not in args:
            data.pop("title")
        args = {**data, **args}
    elif action == "create":
        item = Agreement(user_id=uid, conversation_id=cid, version=0)
    else:
        raise ValueError("未知操作")
    edit = Edit.model_validate(args)
    item.content = edit.content
    item.title = edit.title or edit.content[:16]
    item.clock = edit.clock
    item.repeat = edit.repeat
    item.start = (edit.start or now.date()).isoformat()
    item.due = next_due(item, now)
    if not item.due:
        raise ValueError("一次性约定请选择未来的日期和时间")
    item.version += 1
    item.lease = 0
    s.add(item)
    await s.commit()
    return public(item)


class AgreementTool(BaseTool):
    def __init__(self, action):
        self.action = action
        self.name = action + "_agreement" if action != "list" else "list_agreements"
        self.description = {
            "create": (
                "用户明确委托你在未来定时发消息、查新闻或推荐等时创建搭子"
                "约定。title简短概括，content写具体任务，cl"
                "ock北京时间HH:mm，start日期YYYY-MM-"
                "DD，工作日为周一到周五。"
            ),
            "list": "查询用户和当前搭子之间所有有效约定。修改或删除前先查询，多条匹配须询问用户。",
            "update": (
                "仅在用户要求时修改明确的一条约定，使用查询返回的id和version，只传变化的字段。"
            ),
            "delete": "仅在用户明确要求删除时使用查询返回的id和version删除唯一匹配的约定。",
        }[action] + "仅工具成功后告知成功，不展示内部编号。"
        props = Edit.model_json_schema()["properties"] if action in ("update", "create") else {}
        req = ["content", "title", "clock", "repeat"] if action == "create" else []
        if action in ("update", "delete"):
            props.update(id={"type": "string"}, version={"type": "integer"})
            req = ["id", "version"]
        self.parameters = dict(
            type="object", properties=props, required=req, additionalProperties=False
        )

    async def run(self, context, **args):
        result = await manage(context, self.action, **args)
        return ToolResult(json.dumps(result, ensure_ascii=False))
