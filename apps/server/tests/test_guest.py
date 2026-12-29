from tests.api_support import api_payload
from tests.test_api import client  # noqa: F401


def test_visit(client):  # noqa: F811
    assert client.get("/api/v1/visit/chat.mjs").headers["content-type"] == "text/javascript"
    role = api_payload(client.get("/api/v1/roles"))[0]
    url = "/api/v1/roles/" + role["id"] + "/guest-link"
    before = api_payload(client.get("/api/v1/conversations"))
    key = api_payload(client.post(url))["token"]
    assert api_payload(client.post(url))["token"] == key
    login = client.headers.pop("Authorization")
    assert client.post(url).status_code == 401
    assert client.get("/api/v1/visit/").status_code == 200
    assert client.get("/api/v1/guest/profile", headers={"X-Guest": "bad"}).status_code == 404
    client.headers["X-Guest"] = key
    info = api_payload(client.get("/api/v1/guest/profile"))
    assert set(info) == {"name", "portrait", "avatar"}
    assert client.get("/api/v1/visit/" + info["portrait"]).status_code == 200
    reply = "/api/v1/guest/reply"
    assert (
        client.post(
            reply, json={"history": [{"role": "system", "content": "test"}], "text": "hi"}
        ).status_code
        == 422
    )
    for i in range(21):
        assert api_payload(client.post(reply, json={"text": str(i)}))["text"].endswith(str(i))
    history = [
        {"role": "user" if i % 2 == 0 else "assistant", "content": str(i)} for i in range(20)
    ]
    continued = api_payload(client.post(reply, json={"history": history, "text": "next"}))
    assert continued["folded"] == 10 and continued["summary"]
    assert continued["text"].endswith("next")
    assert client.post("/api/v1/guest/voice", content=b"bad").status_code == 422
    client.headers["Authorization"] = login
    assert api_payload(client.get("/api/v1/conversations")) == before
    assert client.delete(url).status_code == 200
    assert api_payload(client.post(url))["token"] != key
    assert client.post(reply, json={"text": "test"}).status_code == 404


def test_guest_assets(client):  # noqa: F811
    client.headers.pop("Authorization")
    base = "/api/v1/visit/"
    html = client.get(base).text
    assert "js/chat.mjs" in html and "css/style.css" in html
    first = client.get(base + "assets/emoji/faces.json").json()[0][0]
    for old, new in [
        ("chat.mjs", "js/chat.mjs"),
        ("style.css", "css/style.css"),
        ("faces.json", "assets/emoji/faces.json"),
        (f"faces/{first}.webp", f"assets/emoji/{first}.webp"),
        ("launch.webp", "assets/avatars/launch.webp"),
        ("paper.png", "assets/icons/paper.png"),
        ("smile.png", "assets/icons/smile.png"),
        ("mic.png", "assets/icons/mic.png"),
    ]:
        asset = client.get(base + new)
        assert asset.status_code == 200 and asset.content
        assert client.get(base + old).content == asset.content
