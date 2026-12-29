"""Search from a device fix, named landmark or shared point."""

import json
import re
from datetime import timedelta
from urllib.parse import urlsplit

from sqlalchemy import Column, ForeignKey, String, Text
from sqlmodel import Field, SQLModel, select

from starry.db.models.base import new_id
from starry.db.models.conversations import Conversation, Message
from starry.db.models.groups import ChatGroup, GroupMessage
from starry.db.time import beijing_now
from starry.services.exceptions import ServiceError
from starry.services.nearby_context import device_origin
from starry.services.routes import point
from starry.tools.base import BaseTool, ToolResult


class PlaceSnapshot(SQLModel, table=True):
    __tablename__ = "place_snapshots"
    id: str = Field(default_factory=new_id, primary_key=True, max_length=36)
    user_id: str = Field(
        sa_column=Column(
            String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
        )
    )
    payload: str = Field(sa_column=Column(Text, nullable=False))


async def shared_point(ctx):
    since = beijing_now() - timedelta(minutes=30)
    if ctx.conversation_id:
        query = (
            select(Message.location_json)
            .join(Conversation, Conversation.id == Message.conversation_id)
            .where(
                Conversation.user_id == ctx.user.id,
                Message.conversation_id == ctx.conversation_id,
                Message.role == "user",
                Message.location_json.is_not(None),
                Message.created_at >= since,
            )
            .order_by(Message.created_at.desc())
            .limit(1)
        )
    elif ctx.group_id:
        query = (
            select(GroupMessage.attachment_json)
            .join(ChatGroup, ChatGroup.id == GroupMessage.group_id)
            .where(
                ChatGroup.owner_id == ctx.user.id,
                GroupMessage.group_id == ctx.group_id,
                GroupMessage.sender_type == "user",
                GroupMessage.attachment_json.is_not(None),
                GroupMessage.created_at >= since,
            )
            .order_by(GroupMessage.seq.desc())
            .limit(12)
        )
    else:
        return None
    for raw in (await ctx.session.exec(query)).all():
        position = json.loads(raw)
        if ctx.group_id:
            if position.get("type") != "location":
                continue
            position = position["location"]
        if position.get("precision") != "point" or (position.get("accuracy_m") or 0) > 300:
            return None
        return {
            "name": position["name"],
            "location": f"{position['longitude']},{position['latitude']}",
        }
    return None


async def center(maps, ctx, name, location_service=None):
    if not name or name in {
        "当前位置",
        "我附近",
        "我的位置",
        "这里",
        "附近",
        "我",
        "用户当前位置",
        "我的附近",
    }:
        device = device_origin(ctx.user.id)
        if location_service and (not device or device.status == "unavailable"):
            cached = await location_service.origin(ctx.user.id)
            if cached:
                return cached
        if device:
            if device.status == "disabled":
                raise ServiceError(422, "定位功能已关闭，请提示用户在设置中开启定位或提供地标。")
            if device.status == "denied":
                raise ServiceError(422, "请提示用户允许精确定位，或提供附近地标。")
            if device.status != "ok":
                raise ServiceError(422, "暂时无法定位，请询问用户附近的具体地标。")
            result = await maps._json(
                "assistant/coordinate/convert",
                {"locations": f"{device.longitude},{device.latitude}", "coordsys": "gps"},
            )
            location = result.get("locations")
            try:
                point(location)
            except (ValueError, TypeError, AttributeError):
                raise ServiceError(502, "定位坐标转换失败，请稍后重试或提供地标。") from None
            return {"name": "当前位置", "location": location, "source": "device"}
        origin = await shared_point(ctx)
        if not origin:
            raise ServiceError(422, "请先让用户发送具体位置或说一个地标，不能根据区县猜测距离。")
        return origin
    maps._limit(ctx.user.id)
    result = await maps._json("geocode/geo", {"address": name})
    matches = result.get("geocodes") or []
    if len(matches) != 1 or matches[0].get("level") in {
        "省",
        "市",
        "区县",
        "区",
        "国家",
        "乡镇",
        "村庄",
        "未知",
    }:
        raise ServiceError(422, "请补充所在城市和具体地标，或发送位置。")
    location = matches[0]["location"]
    point(location)
    return {"name": name, "location": location}


def text(value):
    return value.strip() if isinstance(value, str) else ""


def card(row, origin):
    point(row["location"])
    business = row.get("business") or {}
    kind = text(business.get("keytag")) or text(row.get("type")).split(";")[-1]
    category = text(row.get("type")).split(";")[0]
    housing = category == "商务住宅" or kind in {"住宅区", "小区", "公寓"}
    cost = text(business.get("cost"))
    rating = text(business.get("rating"))
    tags = [kind]
    for tag in text(business.get("tag")).split(","):
        if tag and len(tag) <= 9 and tag not in tags and not re.search(r"\d:\d", tag):
            tags.append(tag)
    if len(tags) < 2:
        tags.append(text(row.get("adname")))
    photos = []
    for photo in row.get("photos") or []:
        url = urlsplit(text(photo.get("url")))
        if url.netloc in {"store.is.autonavi.com", "aos-comment.amap.com"} and url.scheme in {
            "https",
            "http",
        }:
            photos.append(url._replace(scheme="https").geturl())
    phone = text(business.get("tel")).split(";")[0]
    return dict(
        name=text(row["name"]),
        address=text(row.get("address")) or text(row.get("adname")),
        location=row["location"],
        # A saved card only needs its destination. Navigation uses the phone's new fix.
        origin={"name": origin["name"], "source": "device"}
        if origin.get("source") == "device"
        else origin,
        distance=int(row["distance"]),
        rating=rating if re.fullmatch(r"\d(\.\d+)?", rating) and 0 < float(rating) <= 5 else None,
        price=f"{float(cost):g}"
        if category in {"餐饮服务", "生活服务"}
        and not housing
        and re.fullmatch(r"\d+(\.\d+)?", cost)
        and float(cost) > 0
        else None,
        tags=[t for t in tags if t][:3],
        photos=photos[:3],
        hours="" if housing else text(business.get("opentime_today")),
        tel=phone if not housing and re.fullmatch(r"[0-9-]{7,20}", phone) else "",
    )


class NearbySearchTool(BaseTool):
    name = "nearby_search"
    description = (
        "用户想找附近的餐厅、理发店、商场、小区等真实地点时调用。"
        "用户说附近时直接调用并省略地标，工具优先使用本次手机定位，没有本次定位时先查定位缓存，再查本会话最近分享的位置。中心为上次定位时须说明，不能当作实时距离。禁止从区县猜测地标。"
        "需要更具体位置时请询问，不编造商户、评价或距离。"
    )
    parameters = {
        "type": "object",
        "properties": {
            "keyword": {
                "type": "string",
                "description": "地点类别或具体需求，例如火锅、理发店、购物中心、住宅小区",
            },
            "landmark": {
                "type": "string",
                "description": "仅当用户明确指定搜索中心时填写，如北京站；不填坐标。",
            },
            "radius": {
                "type": "integer",
                "minimum": 100,
                "maximum": 10000,
                "description": "半径米，默认 2000",
            },
        },
        "required": ["keyword"],
        "additionalProperties": False,
    }

    def __init__(self, maps, location=None):
        self.location = location
        self.maps = maps

    async def run(self, context, keyword, landmark="", radius=2000):
        if not (
            1 <= len(text(keyword)) <= 60
            and isinstance(landmark, str)
            and len(landmark) <= 80
            and isinstance(radius, int)
            and 100 <= radius <= 10000
        ):
            raise ValueError("请提供有效的地点类型、地标和搜索范围")
        try:
            self.maps._limit(context.user.id)
            origin = await center(self.maps, context, landmark.strip(), self.location)
            result = await self.maps._json(
                "place/around",
                dict(
                    location=origin["location"],
                    keywords=keyword.strip(),
                    radius=radius,
                    page_size=20,
                    show_fields="business,photos",
                ),
                version="v5",
            )
        except ServiceError as exc:
            return ToolResult(content=exc.message)
        places = []
        seen = set()
        for row in result.get("pois") or []:
            try:
                p = card(row, origin)
            except (TypeError, KeyError, ValueError, AttributeError):
                continue
            if not p["name"] or p["name"] in seen or not 0 <= p["distance"] <= radius:
                continue
            seen.add(p["name"])
            places.append(p)
        if not places:
            return ToolResult(content="范围内没有匹配的地点，询问是否扩大范围。")
        choices = []
        for p in sorted(places, key=lambda x: (not x["photos"], x["distance"]))[:8]:
            record = PlaceSnapshot(
                user_id=context.user.id, payload=json.dumps(p, ensure_ascii=False)
            )
            context.session.add(record)
            choices.append(
                {
                    "place_id": record.id,
                    **{
                        k: p[k]
                        for k in ("name", "address", "distance", "price", "rating", "tags", "hours")
                    },
                }
            )
        await context.session.flush()
        return ToolResult(
            content=json.dumps({"center": origin["name"], "places": choices}, ensure_ascii=False)
        )


async def load_place_snapshot(session, place_id: str, user_id: str) -> dict:
    row = await session.get(PlaceSnapshot, place_id)
    if not row or row.user_id != user_id:
        raise ServiceError(404, "地点不存在")
    return json.loads(row.payload)
