"""Serve a published Android release separately from local preview builds."""

import os
import re
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import FileResponse, JSONResponse

router = APIRouter()
BUILD = re.compile(r"星语-[\d.]+-(\d{8})-arm64-v(\d+)\.apk")
PACKAGE = Path(__file__).resolve().parents[1]
ARTIFACTS = PACKAGE.parents[2] / "artifacts" / "android"


def public_download():
    configured = os.getenv("STARRY_PUBLIC_APK")
    if not configured:
        raise HTTPException(404)
    path = Path(configured)
    if not path.is_absolute() or path.suffix.lower() != ".apk" or not path.is_file():
        raise HTTPException(404)
    # Pin the symlink target so HEAD and GET describe the file actually served.
    path = path.resolve()
    headers = {"Cache-Control": "no-store", "X-Content-Type-Options": "nosniff"}
    if match := re.fullmatch(r"v([1-9]\d{0,2})\.apk", path.name):
        headers["X-Starry-Build"] = match[1]
    return FileResponse(
        path,
        filename="Starry-Android-arm64.apk",
        media_type="application/vnd.android.package-archive",
        headers=headers,
    )


def find_apk() -> Path | None:
    configured = os.getenv("STARRY_OFFICIAL_APK")
    if configured:
        path = Path(configured).expanduser()
        return path if path.suffix.lower() == ".apk" and path.is_file() else None
    # Only source checkouts have a sibling artifacts directory.
    if (PACKAGE / "static" / "official").is_dir():
        return None
    candidates = {}
    for path in ARTIFACTS.glob("*.apk"):
        match = BUILD.fullmatch(path.name)
        if match and not path.is_symlink() and path.is_file():
            candidates[path] = (int(match[2]), match[1], path.name)
    return max(candidates, key=candidates.get, default=None)


def local_apk(request: Request) -> Path:
    if (
        not request.client
        or request.client.host != "127.0.0.1"
        or request.url.hostname != "127.0.0.1"
    ):
        raise HTTPException(404)
    path = find_apk()
    if path is None:
        raise HTTPException(404)
    return path


@router.get("/local.apk/info")
def download_info(request: Request):
    path = local_apk(request)
    return JSONResponse(
        {"filename": path.name, "size": path.stat().st_size}, headers={"Cache-Control": "no-store"}
    )


@router.get("/local.apk")
def local_download(request: Request):
    path = local_apk(request)
    return FileResponse(
        path,
        filename=path.name,
        media_type="application/vnd.android.package-archive",
        headers={"Cache-Control": "no-store"},
    )
