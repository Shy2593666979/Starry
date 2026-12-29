import base64

import pytest
from fastapi.testclient import TestClient
from sqlmodel import select

from starry.agent.model_client import ModelMessage
from starry.config import Settings
from starry.db.models import User
from starry.db.models.stickers import UserSticker
from starry.main import create_app
from starry.services import stickers
from starry.utils.stickers.catalog import CATALOG
from starry.utils.stickers.content import encode_sticker, parse_sticker
from tests.api_support import api_payload
from tests.test_group_chat import create, group_app, wait  # noqa: F401,F811

P = "/api/v1"
PNG = base64.b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jVn0AAAAASUVORK5CYII="
)


@pytest.fixture
def app(tmp_path, monkeypatch):
    monkeypatch.setattr(stickers, "DIRECTORY", tmp_path / "stickers")
    settings = Settings(
        app={"environment": "test"},
        model={"provider": "echo"},
        database={"url": f"sqlite+aiosqlite:///{tmp_path / 'stickers.db'}"},
    )
    with TestClient(create_app(settings)) as client:
        users = []
        for number in ("19966660001", "19966660002"):
            data = api_payload(
                client.post(P + "/auth/register", json={"phone": number, "password": "password123"})
            )
            headers = {"Authorization": "Bearer " + data["access_token"]}
            client.put(
                P + "/me/profile",
                headers=headers,
                json={
                    "username": "表情测试",
                    "assistant_name": "搭子",
                    "personality": "温柔体贴",
                    "role": "同事",
                },
            )
            users.append(headers)
        yield client, users


def test_sticker_upload_disabled(app):
    client, (alice, _) = app
    payload = {"label": "晚安啦", "mime_type": "image/png", "data": base64.b64encode(PNG).decode()}
    assert client.post(P + "/stickers", headers=alice, json=payload).status_code == 405
    assert api_payload(client.get(P + "/stickers", headers=alice)) == []
    assert not stickers.DIRECTORY.exists()


def test_legacy_private_sticker_removal_and_old_message_image(app):
    client, (alice, bob) = app

    async def seed():
        async with client.app.state.database.session_factory() as session:
            user = (await session.exec(select(User).where(User.phone == "19966660001"))).one()
            row = UserSticker(
                user_id=user.id,
                digest="legacy",
                label="晚安啦",
                description="晚安啦",
                mime_type="image/png",
            )
            session.add(row)
            value = stickers.sticker_response(row)
            await session.commit()
            stickers.DIRECTORY.mkdir(parents=True, exist_ok=True)
            stickers.file_path(row.id).write_bytes(PNG)
            return value

    value = client.portal.call(seed)
    path = P + "/stickers/" + value["id"][7:]
    assert len(api_payload(client.get(P + "/stickers", headers=alice))) == 1
    assert api_payload(client.get(P + "/stickers", headers=bob)) == []
    assert client.get(path + "/image", headers=bob).status_code == 404
    assert client.delete(path, headers=bob).status_code == 404
    assert client.get(path + "/image", headers=alice).content == PNG
    assert (
        client.post(P + "/chat", headers=bob, json={"content": encode_sticker(value)}).status_code
        == 404
    )
    assert client.delete(path, headers=alice).status_code == 204
    assert api_payload(client.get(P + "/stickers", headers=alice)) == []
    assert client.get(path + "/image", headers=alice).content == PNG
    assert (
        client.post(P + "/chat", headers=alice, json={"content": encode_sticker(value)}).status_code
        == 404
    )
    assert (
        client.request(
            "DELETE", P + "/me/account", headers=alice, json={"confirmed": True}
        ).status_code
        == 204
    )
    assert list(stickers.DIRECTORY.glob("*.image")) == []


def test_builtin_canonical_caption_round_trip_and_model_semantics(app):
    client, (alice, _) = app
    spoofed = {**CATALOG["girlfriend_1"], "label": "假文字", "description": "伪造语义"}
    result = client.post(P + "/chat", headers=alice, json={"content": encode_sticker(spoofed)})
    assert result.status_code == 200, result.text
    value = api_payload(result)
    assert "抱抱" in value["content"]
    assert "伪造语义" not in value["content"]
    messages = api_payload(
        client.get(P + f"/conversations/{value['conversation_id']}/messages", headers=alice)
    )
    sent = next(row for row in messages if row["role"] == "user")
    assert parse_sticker(sent["content"])["label"] == "抱抱"
    model = ModelMessage(role="user", content=sent["content"])
    assert "张开双臂" in model.content
    assert "starry.sticker" not in model.content and "girlfriend_1" not in model.content
    titles = api_payload(client.get(P + "/conversations", headers=alice))
    assert titles[0]["title"] == "[表情] 抱抱"


def test_invalid_envelope_and_mixed_attachments_rejected(app):
    client, (alice, _) = app
    assert (
        client.post(
            P + "/chat", headers=alice, json={"content": "[[starry.sticker.v1]]bad"}
        ).status_code
        == 422
    )
    assert (
        client.post(
            P + "/chat",
            headers=alice,
            json={
                "content": encode_sticker(CATALOG["girlfriend_2"]),
                "images": [{"mime_type": "image/png", "data": base64.b64encode(PNG).decode()}],
            },
        ).status_code
        == 422
    )


def test_group_sticker_keeps_caption_and_model_receives_meaning(group_app):  # noqa: F811
    client, ((alice, _), _), roles, model = group_app
    group = create(client, alice, roles[:2])
    response = client.post(
        P + f"/groups/{group['id']}/chat",
        headers=alice,
        json={
            "content": encode_sticker(CATALOG["girlfriend_2"]),
            "mentions": [roles[0]["id"]],
            "client_message_id": "sticker-group-test-0001",
        },
    )
    assert response.status_code == 200, response.text
    wait(client)
    messages = api_payload(client.get(P + f"/groups/{group['id']}/messages", headers=alice))
    assert parse_sticker(messages[0]["content"])["label"] == "晚安啦"
    assert model.contexts
    context = "\n".join(message.content for message in model.contexts[0])
    assert "晚安啦" in context and "闭眼抱枕" in context
    assert "starry.sticker" not in context
