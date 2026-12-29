"""Account-scoped AMap route snapshots. Store geometry, never the provider key."""

import asyncio
import json
import math
from typing import Literal

from sqlalchemy import Column, ForeignKey, String, Text
from sqlmodel import Field, SQLModel

from starry.db.models.base import new_id
from starry.services.exceptions import ServiceError

Mode = Literal["driving", "transit", "cycling", "walking"]
PATHS = {
    "driving": "driving",
    "transit": "transit/integrated",
    "cycling": "bicycling",
    "walking": "walking",
}


class RouteSnapshot(SQLModel, table=True):
    __tablename__ = "route_snapshots"
    id: str = Field(default_factory=new_id, primary_key=True, max_length=36)
    user_id: str = Field(
        sa_column=Column(
            String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
        )
    )
    payload: str = Field(sa_column=Column(Text, nullable=False))


def point(raw):
    x, y = map(float, raw.replace(" ", ",").split(","))
    if not (-180 <= x <= 180 and -85 <= y <= 85):
        raise ValueError("无效坐标")
    return x / 360, -math.asinh(math.tan(math.radians(y))) / (2 * math.pi)


async def resolve(maps, user_id, name):
    maps._limit(user_id)
    if name in {"这里", "当前位置", "我的位置", "我家", "我", "附近", "公司"}:
        raise ServiceError(422, "请先确认具体地点或请用户发送位置")
    geo = await maps._json("geocode/geo", {"address": name})
    places = geo.get("geocodes") or []
    if not places:
        raise ServiceError(422, f"未找到{name}，请补充城市及详细地点")
    if len({p.get("adcode") for p in places}) > 1:
        raise ServiceError(422, f"{name}有多个匹配，请确认所在区县")
    item = places[0]
    municipality = item.get("formatted_address") in {"北京市", "重庆市", "天津市", "上海市"}
    if (item.get("level") in ("省", "国家") and not municipality) or not item.get("location"):
        raise ServiceError(422, "请提供具体城市或地址")
    point(item["location"])
    return {
        "name": name,
        "address": item.get("formatted_address") or name,
        "location": item["location"],
        "city": item.get("citycode") or item.get("adcode"),
    }


def geometry(start, end, lines):
    # Mercator projection for the existing unmarked 480 x 282 static map.
    pins = [point(p["location"]) for p in (start, end)]
    xs, ys = zip(*pins, strict=True)
    xs = list(xs)
    ys = list(ys)
    for line, _ in lines:
        xs.extend(p[0] for p in line)
        ys.extend(p[1] for p in line)
    x, y = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
    z = max(
        3,
        min(
            18,
            math.floor(
                math.log2(
                    min(410 / max(1e-10, max(xs) - min(xs)), 207 / max(1e-10, max(ys) - min(ys)))
                    / 256
                )
            ),
        ),
    )

    def project(p):
        return [
            round(0.5 + (v - c) * 256 * 2**z / w, 5)
            for v, c, w in zip(p, (x, y), (480, 282), strict=True)
        ]

    def simplify(line):
        points = [project(line[0])]
        for p in line[1:-1]:
            pos = project(p)
            if math.dist(pos, points[-1]) > 0.002:
                points.append(pos)
        return [*points, project(line[-1])]

    return {
        "longitude": x * 360,
        "latitude": math.degrees(math.atan(math.sinh(-y * 2 * math.pi))),
        "zoom": z,
        "pins": [project(p) for p in pins],
        "lines": [{"points": simplify(line), "dashed": dash} for line, dash in lines],
    }


def parse_path(start, end, mode, path):
    steps = []
    lines = []

    def add(poly, dashed=False):
        if isinstance(poly, dict):
            poly = poly.get("polyline")
        if poly:
            lines.append(([point(p) for p in poly.split(";") if p], dashed))

    def walk(items):
        for step in items:
            if step.get("instruction"):
                steps.append(step["instruction"])
            add(step.get("polyline"))

    walk(path.get("steps", []))
    for seg in path.get("segments", []):
        walk((seg.get("walking") or {}).get("steps", []))
        for bus in (seg.get("bus") or {}).get("buslines", [])[:1]:
            steps.append(
                bus["name"].split("(")[0]
                + " · "
                + bus["departure_stop"]["name"]
                + " → "
                + bus["arrival_stop"]["name"]
            )
            add(bus.get("polyline"))
        rail = seg.get("railway")
        if rail:
            a, b = rail["departure_stop"], rail["arrival_stop"]
            steps.append(rail["trip"] + " · " + a["name"] + " → " + b["name"])
            add(a["location"] + ";" + b["location"], True)
        taxi = seg.get("taxi")
        if taxi:
            steps.append(f"乘出租车约 {int(taxi['distance']) / 1000:.1f} 公里")
            add(taxi.get("polyline"))
    cost = path.get("cost") or {}
    if not steps or not lines:
        raise ValueError("缺少路线步骤")
    return {
        "origin": start,
        "destination": end,
        "mode": mode,
        "distance": int(path["distance"]),
        "duration": int(cost.get("duration") or path["duration"]),
        "tolls": float(cost["tolls"])
        if mode == "driving" and cost.get("tolls") not in (None, "", [])
        else None,
        "steps": steps,
        "map": geometry(start, end, lines),
    }


async def plan(maps, user_id, start, end, mode):
    maps._limit(user_id)
    params = dict(
        origin=start["location"], destination=end["location"], show_fields="cost,polyline"
    )
    if mode == "transit":
        params.update(city1=start["city"], city2=end["city"])
    data = await maps._json("direction/" + PATHS[mode], params, version="v5")
    paths = (data.get("route") or {}).get("transits" if mode == "transit" else "paths")
    if not paths:
        raise ServiceError(422, "未找到该出行方式的可用路线")
    try:
        return parse_path(start, end, mode, paths[0])
    except (KeyError, ValueError, TypeError, IndexError):
        raise ServiceError(502, "路线数据不完整，请尝试其他出行方式") from None


async def device_start(location, user_id):
    start = await location.origin(user_id) if location else None
    if not start:
        raise ServiceError(422, "暂无可用定位，请提供具体起点")
    return start


async def create_route(maps, session, user_id, origin, destination, mode, *, location=None):
    if mode not in PATHS or not all(
        isinstance(p, str) and 0 < len(p.strip()) <= 80 for p in (origin, destination)
    ):
        raise ValueError("请提供有效的起点、终点及出行方式")
    start, end = await asyncio.gather(
        device_start(location, user_id)
        if origin.strip() in {"当前位置", "我的位置", "我", "这里", "用户当前位置", "我现在的位置"}
        else resolve(maps, user_id, origin.strip()),
        resolve(maps, user_id, destination.strip()),
    )
    data = await plan(maps, user_id, start, end, mode)
    # A device-relative route must not persist the user's coordinates or polyline.
    snapshot = (
        {"origin": {"source": "device"}, "destination": end, "mode": mode}
        if start.get("source") == "device"
        else data
    )
    row = RouteSnapshot(user_id=user_id, payload=json.dumps(snapshot, ensure_ascii=False))
    identifier = row.id
    session.add(row)
    await session.flush()
    return identifier, data


async def load_route_snapshot(session, route_id: str, user_id: str) -> dict:
    row = await session.get(RouteSnapshot, route_id)
    if not row or row.user_id != user_id:
        raise ServiceError(404, "路线不存在")
    return json.loads(row.payload)
