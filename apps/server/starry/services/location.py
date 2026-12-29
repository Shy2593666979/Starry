import asyncio
import json
from datetime import datetime, timedelta

from redis.asyncio import Redis
from redis.exceptions import RedisError

from starry.db.time import beijing_now
from starry.schemas.location import DeviceFix, RegionLocation
from starry.services.exceptions import ServiceError


class LocationService:
    ttl_seconds = 7 * 86400

    def __init__(self, redis_url: str | None):
        self.cache = (
            Redis.from_url(
                redis_url, decode_responses=True, socket_connect_timeout=1, socket_timeout=1
            )
            if redis_url
            else None
        )

    def key(self, user_id: str) -> str:
        return f"starry:user:{user_id}:location"

    async def update_fix(self, user_id: str, fix: DeviceFix, maps) -> dict:
        result = await maps.reverse(user_id, fix.longitude, fix.latitude, "WGS84")
        point = result.location
        if not point or point.longitude is None or point.latitude is None:
            raise ServiceError(502, "未获取有效地址")
        try:
            region = RegionLocation(
                province=point.province, city=point.city, district=point.district
            )
        except ValueError:
            raise ServiceError(502, "地址信息不完整") from None
        return await self.update(
            user_id,
            region,
            address=point.address,
            longitude=point.longitude,
            latitude=point.latitude,
            accuracy_m=fix.accuracy_m,
            coordinate_system="GCJ-02",
        )

    async def update(self, user_id: str, region: RegionLocation, **details) -> dict:
        if self.cache is None:
            raise ServiceError(503, "地区缓存暂时不可用")
        value = {
            **region.model_dump(),
            **details,
            "display": (" ".join(details["address"].split()) + "附近")
            if details.get("address")
            else region.display,
            "updated_at": beijing_now().isoformat(),
        }
        try:
            await self.cache.set(
                self.key(user_id), json.dumps(value, ensure_ascii=False), ex=self.ttl_seconds
            )
        except RedisError as error:
            raise ServiceError(503, "地区缓存暂时不可用") from error
        return value

    async def current(self, user_id: str) -> dict | None:
        if self.cache is None:
            return None
        try:
            async with asyncio.timeout(1.5):
                raw = await self.cache.get(self.key(user_id))
            if raw is None:
                return None
            value = json.loads(raw)
            region = RegionLocation.model_validate(
                {key: value.get(key, "") for key in ("province", "city", "district")}
            )
            updated = datetime.fromisoformat(value["updated_at"])
            age = beijing_now() - updated
            if age >= timedelta(seconds=self.ttl_seconds):
                return None
            recent = age >= timedelta(days=1)
            display = region.display
            if value.get("coordinate_system") == "GCJ-02":
                display = " ".join(value["address"].split()) + "附近"
            if recent:
                display = f"暂未获取；最近一次定位（{updated:%m月%d日 %H:%M}）：{display}。"
                display += "仅作参考，不要说用户仍在那里，使用时注明依据。"
            return {**value, "display": display, "recent": recent}
        except (RedisError, ValueError, TypeError, TimeoutError, KeyError, AttributeError):
            return None

    async def origin(self, user_id: str) -> dict | None:
        value = await self.current(user_id)
        if not value or value.get("coordinate_system") != "GCJ-02":
            return None
        name = "上次定位" if value["recent"] else "当前位置"
        return dict(
            name=name,
            address=name,
            source="device",
            city=value["city"] or value["province"],
            location=f"{value['longitude']},{value['latitude']}",
        )

    async def clear(self, user_id: str) -> None:
        if self.cache is None:
            return
        try:
            await self.cache.delete(self.key(user_id))
        except RedisError as error:
            raise ServiceError(503, "地区缓存暂时不可用") from error

    async def close(self) -> None:
        if self.cache is not None:
            await self.cache.aclose()
