from fastapi.testclient import TestClient

from starry.config import Settings
from starry.main import create_app
from tests.api_support import api_payload


def test_preview_auth(tmp_path):
    settings = Settings(
        app=dict(environment="test", preview_codes=True),
        database={"url": f"sqlite+aiosqlite:///{tmp_path / 'codes.db'}"},
    )
    with TestClient(create_app(settings)) as client:
        url = "/api/v1/auth/"
        phone = "13900000001"

        def post(path, **body):
            return client.post(url + path, json=dict(phone=phone, **body))

        def issue(purpose):
            client.app.state.services.verification_codes.pop((phone, "cooldown"), None)
            return api_payload(post("code", purpose=purpose))["preview_code"]

        assert api_payload(client.get(url + "code-mode"))["preview"]
        code = issue("register")
        assert post("code", purpose="register").status_code == 429
        assert post("register", password="example01").status_code == 400
        assert post("register", password="example01", code=code).status_code == 201
        code = issue("login")
        assert post("verify-code", purpose="reset", code=code).status_code == 400
        token = api_payload(post("verify-code", purpose="login", code=code))["access_token"]
        assert post("verify-code", purpose="login", code=code).status_code == 400
        ticket = api_payload(post("verify-code", purpose="reset", code=issue("reset")))["ticket"]
        assert post("code-reset", ticket=ticket, new_password="example02").status_code == 200
        assert post("code-reset", ticket=ticket, new_password="example03").status_code == 400
        assert (
            client.get("/api/v1/me", headers={"Authorization": "Bearer " + token}).status_code
            == 401
        )
        assert post("login", password="example02").status_code == 200
        settings.app.environment = "production"
        assert post("code", purpose="login").status_code == 403
