"""Official website routes shared by the main server and standalone previews."""

import asyncio
import mimetypes
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import APIRouter, FastAPI, Request
from fastapi.responses import FileResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles

from starry.agent.model_client import create_group_model_client
from starry.config import Settings, get_settings

from . import chat, download, voice

WEB = Path(__file__).resolve().parents[1] / "static" / "official"
if not WEB.is_dir():
    WEB = Path(__file__).resolve().parents[3] / "web" / "official"

# AudioWorklet refuses plain text JS on some Windows hosts.
mimetypes.add_type("text/javascript", ".js")


def install(application: FastAPI, settings: Settings | None = None) -> None:
    @asynccontextmanager
    async def lifespan(server: FastAPI):
        config = (settings or get_settings()).model_copy(deep=True)
        config.model.max_output_tokens = 384
        model = create_group_model_client(config)
        server.state.official_settings = config
        server.state.official_model = model
        server.state.official_calls = asyncio.Semaphore(3)
        server.state.official_slots = asyncio.Semaphore(6)
        try:
            yield
        finally:
            if close := getattr(model, "aclose", None):
                await close()

    site = APIRouter(lifespan=lifespan, include_in_schema=False)
    for module in (chat, voice, download):
        site.include_router(module.router, prefix="/official")
        if settings is None:
            # Direct URLs remain available in the isolated preview app.
            site.include_router(module.router)

    if settings is not None:

        @site.get("/guest")
        @site.get("/guest/")
        async def guest_link(request: Request):
            prefix = request.scope.get("root_path", "") + settings.server.api_prefix
            return RedirectResponse(f"{prefix}/visit/")

    @site.get("/official")
    @site.get("/official/")
    async def website_home():
        return RedirectResponse("../")

    # Register only actual website files; leave unknown API paths and slash
    # redirects to the main router. FileResponse uses the server's MIME map.
    def page(path: Path):
        async def serve():
            return FileResponse(path)

        return serve

    site.add_api_route("/", page(WEB / "v2.html"), methods=["GET", "HEAD"])
    site.add_api_route("/download/android", download.public_download, methods=["GET", "HEAD"])
    for path in sorted(WEB.iterdir()):
        if path.suffix in {".html", ".css", ".js"} and path.is_file():
            site.add_api_route("/" + path.name, page(path), methods=["GET", "HEAD"])
    application.include_router(site)
    application.mount("/assets", StaticFiles(directory=WEB / "assets"), name="official-assets")


app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
install(app)
