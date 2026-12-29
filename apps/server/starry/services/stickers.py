from pathlib import Path
from uuid import UUID

from sqlmodel import select

from starry.db.models.stickers import UserSticker
from starry.services.exceptions import ServiceError
from starry.utils.stickers.catalog import CATALOG
from starry.utils.stickers.content import PREFIX, encode_sticker, parse_sticker

DIRECTORY = Path(__file__).resolve().parents[2] / "data" / "stickers"


def file_path(identifier):
    return DIRECTORY / (str(UUID(identifier)) + ".image")


async def normalize_sticker(session, user_id, content):
    if not content.startswith(PREFIX):
        return content
    value = parse_sticker(content)
    if not value:
        raise ServiceError(422, "表情消息格式无效")
    if value["id"] in CATALOG:
        return encode_sticker(CATALOG[value["id"]])
    if not value["id"].startswith("custom_"):
        raise ServiceError(422, "表情不存在")
    row = await session.get(UserSticker, value["id"][7:])
    if not row or row.user_id != user_id or row.deleted:
        raise ServiceError(404, "表情不存在或已移除")
    return encode_sticker(
        {"id": "custom_" + row.id, "label": row.label, "description": row.description}
    )


def sticker_response(row):
    return {"id": "custom_" + row.id, "label": row.label, "description": row.description}


async def list_stickers(user, session) -> list[dict]:
    rows = (
        await session.exec(
            select(UserSticker)
            .where(UserSticker.user_id == user.id, UserSticker.deleted.is_(False))
            .order_by(UserSticker.id)
        )
    ).all()
    return [sticker_response(row) for row in rows]


async def sticker_image(identifier: str, user, session):
    row = await session.get(UserSticker, identifier)
    if not row or row.user_id != user.id:
        raise ServiceError(404, "表情不存在")
    path = file_path(row.id)
    if not path.is_file():
        raise ServiceError(404, "表情图片不存在")
    return path, row.mime_type


async def remove_sticker(identifier: str, user, session):
    row = await session.get(UserSticker, identifier)
    if not row or row.user_id != user.id:
        raise ServiceError(404, "表情不存在")
    row.deleted = True
    await session.commit()
