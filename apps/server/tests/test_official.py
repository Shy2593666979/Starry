import json

import pytest
from fastapi.testclient import TestClient

from starry.agent.model_client import ModelTextDelta
from starry.config import Settings
from starry.official import main as official


class FakeModel:
    def __init__(self):
        self.calls = []

    async def stream(self, messages):
        self.calls.append(messages)
        yield ModelTextDelta("你好")
        yield ModelTextDelta("！")

    async def aclose(self):
        pass


@pytest.fixture
def website(monkeypatch):
    model = FakeModel()
    settings = Settings(model={"provider": "openai_compat", "api_key": "unused"})
    monkeypatch.setattr(official, "get_settings", lambda: settings)
    monkeypatch.setattr(official, "create_group_model_client", lambda _: model)
    with TestClient(official.app) as client:
        yield client, model


def test_four_personas_stream_without_shared_history(website):
    client, model = website
    for code, name in (
        ("girlfriend", "甜甜"),
        ("boyfriend", "暖暖"),
        ("yier", "一二"),
        ("bubu", "布布"),
    ):
        response = client.post("/chat", json={"person": code, "text": "你好"})
        assert response.status_code == 200
        assert [json.loads(line) for line in response.iter_lines()] == [
            {"delta": "你好"},
            {"delta": "！"},
            {"done": True},
        ]
        system, user = model.calls[-1]
        assert name in system.content
        assert user.content == "你好"


def test_official_chat_limits_input_and_origin(website):
    client, model = website
    assert client.get("/").status_code == 200
    assert client.get("/local.apk").status_code == 404
    data = {"person": "bubu", "text": "你好"}
    for change in [{"person": "unknown"}, {"text": " "}, {"text": "a" * 241}]:
        assert client.post("/chat", json=data | change).status_code == 422
    assert (
        client.post("/chat", json=data, headers={"Sec-Fetch-Site": "cross-site"}).status_code == 403
    )
    assert not model.calls


def test_failed_stream_returns_no_internal_error(website, monkeypatch):
    client, model = website

    async def broken(messages):
        yield ModelTextDelta("稍等")
        raise RuntimeError("internal details")

    monkeypatch.setattr(model, "stream", broken)
    response = client.post("/chat", json={"person": "yier", "text": "hello"})
    assert json.loads(response.text.splitlines()[-1]) == {"error": True}
    assert "internal" not in response.text


@pytest.mark.parametrize(
    "person,origin", [("unknown", "http://testserver"), ("yier", "https://other.example")]
)
def test_official_voice_rejects_invalid_requests(website, person, origin):
    from fastapi import WebSocketDisconnect

    client, _ = website
    with pytest.raises(WebSocketDisconnect) as exc:
        with client.websocket_connect(f"/voice/{person}", headers={"origin": origin}):
            pytest.fail("unexpected voice connection")
    assert exc.value.code == 1008


def test_microphone_worklet_mime_type(website):
    client, _ = website
    response = client.get("/microphone.js")
    assert response.headers["content-type"].startswith("text/javascript")


def test_public_android_download(website, tmp_path, monkeypatch):
    client, _ = website
    url = "/download/android"
    apk = tmp_path / "v107.apk"
    apk.write_bytes(b"release")
    monkeypatch.setenv("STARRY_OFFICIAL_APK", str(apk))
    monkeypatch.delenv("STARRY_PUBLIC_APK", raising=False)
    assert client.get(url).status_code == 404
    for page in ("/", "/index.html"):
        assert 'id="apk" href="./download/android"' in client.get(page).text
    monkeypatch.setenv("STARRY_PUBLIC_APK", str(apk))
    response = client.head(url)
    assert response.status_code == 200
    assert response.headers["content-type"] == "application/vnd.android.package-archive"
    assert "attachment" in response.headers["content-disposition"]
    assert response.headers["cache-control"] == "no-store"
    assert response.headers["x-starry-build"] == "107"
    assert not response.content
    assert client.get(url, headers={"Range": "bytes=2-4"}).content == b"lea"
    apk.write_bytes(b"next release")
    assert client.get(url).content == b"next release"
    apk.unlink()
    assert client.get(url).status_code == 404


def test_local_apk_selection_and_access(website, tmp_path, monkeypatch):
    from starry.official import download

    monkeypatch.delenv("STARRY_OFFICIAL_APK", raising=False)
    monkeypatch.setattr(download, "ARTIFACTS", tmp_path)
    old = tmp_path / "星语-1.0-20261228-arm64-v99.apk"
    latest = tmp_path / "星语-1.1-20261229-arm64-v100.apk"
    for file in (old, latest, tmp_path / "星语-1.0-20261229-x86-v999.apk"):
        file.write_bytes(file.name.encode())
    client, _ = website
    for url in ("/local.apk", "/local.apk/info"):
        assert client.get("http://127.0.0.1" + url).status_code == 404
    local = TestClient(official.app, base_url="http://127.0.0.1", client=("127.0.0.1", 5000))
    assert local.get("/local.apk", headers={"host": "example.com"}).status_code == 404
    assert local.get("/local.apk/info").json() == {
        "filename": latest.name,
        "size": latest.stat().st_size,
    }
    assert local.get("/local.apk").content == latest.read_bytes()
    monkeypatch.setenv("STARRY_OFFICIAL_APK", str(old))
    assert local.get("/local.apk").content == old.read_bytes()
    old.unlink()
    assert local.get("/local.apk/info").status_code == 404
    assert local.get("/local.apk").status_code == 404


def test_website_entry_and_assets(website):
    from starry.official import app

    assert app is official.app
    client, _ = website
    for path in [
        "/v2.html",
        "/night.css",
        "/assets/starry-ui.woff2",
        "/assets/companions-1230.webp",
    ]:
        assert client.get(path).status_code == 200


def test_website_voice_uses_shared_settings(website, monkeypatch):
    from starry.official import voice

    client, _ = website
    client.app.state.official_settings.realtime_call.api_key = "unused"

    async def run(self, socket, **kwargs):
        await socket.send_json({"type": "ready"})

    monkeypatch.setattr(voice.RealtimeCallProxy, "run", run)
    with client.websocket_connect("/voice/yier", headers={"origin": "http://testserver"}) as ws:
        assert ws.receive_json() == {"type": "ready"}


def test_unified_server(tmp_path, monkeypatch):
    from starry.main import create_app
    from starry.official import voice

    settings = Settings(
        app={"environment": "test"},
        database={"url": f"sqlite+aiosqlite:///{tmp_path / 'unified.db'}"},
        server={"api_prefix": "/custom"},
        model={"provider": "echo"},
        realtime_call={"api_key": "unused"},
    )

    async def run(self, socket, **kwargs):
        await socket.send_json({"type": "ready"})

    monkeypatch.setattr(voice.RealtimeCallProxy, "run", run)
    with TestClient(create_app(settings)) as client:
        home = client.get("/")
        assert home.status_code == 200
        assert home.content == client.get("/v2.html").content
        assert client.get("/official/").content == home.content
        assert client.get("/assets/starry-ui.woff2").status_code == 200
        assert client.get("/microphone.js").headers["content-type"].startswith("text/javascript")
        assert client.get("/custom/health").json()["data"] == {"status": "ok"}
        assert client.get("/custom/roles").status_code == 401
        assert client.get("/guest/", follow_redirects=False).headers["location"] == "/custom/visit/"
        assert client.get("/guest/").content == client.get("/custom/visit/").content
        assert client.get("/official/local.apk").status_code == 404
        assert client.get("/local.apk").status_code == 404
        response = client.post("/official/chat", json={"person": "bubu", "text": "hello"})
        assert response.headers["content-type"].startswith("application/x-ndjson")
        assert [json.loads(line) for line in response.iter_lines()] == [
            {"delta": "You said: hello"},
            {"done": True},
        ]
        with client.websocket_connect(
            "/official/voice/yier", headers={"origin": "http://testserver"}
        ) as socket:
            assert socket.receive_json() == {"type": "ready"}
