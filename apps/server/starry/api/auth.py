import secrets
import time
from typing import Literal

from fastapi import APIRouter, Request, Response, status
from pydantic import BaseModel, Field
from sqlalchemy import delete, update

from starry.api.dependencies import (
    AccessTokenDependency,
    CurrentUserDependency,
    SessionDependency,
    get_service_context,
)
from starry.api.response import EnvelopeRoute
from starry.db.models import AuthSession, User
from starry.db.repositories import AuthSessionRepository, UserRepository
from starry.schemas.auth import (
    AccountDeletion,
    AuthResponse,
    ChangePassword,
    CompanionSelection,
    Credentials,
    PersonalityUpdate,
    ProfileOptionsResponse,
    ProfileUpdate,
    RecoveryProfile,
    RegistrationCredentials,
    ResetPassword,
    UserDetailsUpdate,
    UserProfileResponse,
)
from starry.services import auth as auth_service
from starry.services.account_deletion import delete_account
from starry.services.exceptions import ServiceError
from starry.services.security import hash_password

router = APIRouter(tags=["auth"], route_class=EnvelopeRoute)


@router.delete("/me/account", status_code=204)
async def remove_account(
    payload: AccountDeletion,
    user: CurrentUserDependency,
    session: SessionDependency,
    request: Request,
) -> Response:
    await delete_account(user, session, get_service_context(request))
    return Response(status_code=204)


@router.post("/me/password", status_code=204)
async def change_password(
    payload: ChangePassword, user: CurrentUserDependency, session: SessionDependency
) -> None:
    await auth_service.change_password(payload=payload, user=user, session=session)
    return Response(status_code=204)


@router.post("/me/recovery-profile")
async def recovery_profile(
    payload: RecoveryProfile, user: CurrentUserDependency, session: SessionDependency
) -> dict:
    return await auth_service.recovery_profile(payload=payload, user=user, session=session)


class CodeRequest(BaseModel):
    phone: str = Field(pattern=r"^1[0-9]{10}$")
    purpose: Literal["register", "login", "reset"]


class CodeCheck(CodeRequest):
    code: str = Field(pattern=r"^[0-9]{6}$")


class CodeReset(BaseModel):
    phone: str = Field(pattern=r"^1[0-9]{10}$")
    ticket: str = Field(min_length=32, max_length=100)
    new_password: str = Field(min_length=8, max_length=128)


def preview_enabled(request: Request) -> bool:
    app = request.app.state.services.settings.app
    # Never expose test codes to network clients, even if a development
    # configuration is accidentally used on a public listener.
    local = request.client and request.client.host in {"127.0.0.1", "::1", "testclient"}
    return bool(local and app.environment in {"development", "test"} and app.preview_codes)


def challenges(request: Request):
    if not preview_enabled(request):
        raise ServiceError(403, "暂未接入短信服务")
    codes = request.app.state.services.verification_codes
    now = time.monotonic()
    for key in list(codes):
        if codes[key][0] <= now:
            del codes[key]
    return codes, now


@router.get("/auth/code-mode")
async def code_mode(request: Request) -> dict:
    return {"preview": preview_enabled(request)}


@router.post("/auth/code")
async def issue_code(payload: CodeRequest, request: Request) -> dict:
    codes, now = challenges(request)
    key = (payload.phone, payload.purpose)
    cooldown = (payload.phone, "cooldown")
    if cooldown in codes or len(codes) >= 10000:
        raise ServiceError(429, "请稍后再获取验证码")
    code = f"{secrets.randbelow(1000000):06d}"
    codes[cooldown] = (now + 60, "", 0)
    codes[key] = (now + 300, code, 5)
    if payload.purpose == "reset":
        codes.pop((payload.phone, "ticket"), None)
    return {"preview_code": code}


def consume(request: Request, phone: str, purpose: str, value: str):
    codes, _ = challenges(request)
    key = (phone, purpose)
    entry = codes.pop(key, None)
    if not entry or not secrets.compare_digest(entry[1].encode(), value.encode()):
        if entry and entry[2] > 1:
            codes[key] = (entry[0], entry[1], entry[2] - 1)
        raise ServiceError(400, "验证码错误或已失效，请重新获取")


@router.post("/auth/verify-code")
async def verify_code(payload: CodeCheck, request: Request, session: SessionDependency) -> dict:
    if payload.purpose == "register":
        raise ServiceError(400, "请在注册时验证")
    consume(request, payload.phone, payload.purpose, payload.code)
    user = await UserRepository(session).get_by_phone(payload.phone)
    if not user:
        raise ServiceError(400, "该手机号尚未注册")
    if payload.purpose == "reset":
        codes, now = challenges(request)
        ticket = secrets.token_urlsafe(32)
        codes[(payload.phone, "ticket")] = (now + 300, ticket, 1)
        return {"ticket": ticket}
    token = await AuthSessionRepository(session).create(user.id)
    return AuthResponse(
        access_token=token, user=await auth_service.user_response(user, session)
    ).model_dump()


@router.post("/auth/code-reset")
async def code_reset(payload: CodeReset, request: Request, session: SessionDependency) -> dict:
    consume(request, payload.phone, "ticket", payload.ticket)
    user = await UserRepository(session).get_by_phone(payload.phone)
    if not user:
        raise ServiceError(400, "账号不存在")
    await session.exec(
        update(User)
        .where(User.id == user.id)
        .values(password_hash=hash_password(payload.new_password))
    )
    await session.exec(delete(AuthSession).where(AuthSession.user_id == user.id))
    await session.commit()
    return {}


@router.post("/auth/reset-password")
async def reset_password(
    payload: ResetPassword, session: SessionDependency, request: Request
) -> dict:
    if preview_enabled(request):
        raise ServiceError(400, "请使用验证码找回密码")
    return await auth_service.reset_password(
        payload=payload, session=session, context=get_service_context(request)
    )


@router.post("/auth/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
async def register(
    payload: RegistrationCredentials, session: SessionDependency, request: Request
) -> AuthResponse:
    if preview_enabled(request) or payload.code is not None:
        consume(request, payload.phone, "register", payload.code or "")
    return await auth_service.register(payload=payload, session=session)


@router.post("/auth/login", response_model=AuthResponse)
async def login(payload: Credentials, session: SessionDependency) -> AuthResponse:
    return await auth_service.login(payload=payload, session=session)


@router.post("/auth/logout", status_code=status.HTTP_204_NO_CONTENT)
async def logout(token: AccessTokenDependency, session: SessionDependency) -> None:
    await auth_service.logout(token=token, session=session)
    return Response(status_code=204)


@router.get("/me", response_model=UserProfileResponse)
async def get_profile(
    user: CurrentUserDependency, session: SessionDependency
) -> UserProfileResponse:
    return await auth_service.get_profile(user=user, session=session)


@router.put("/me/profile", response_model=UserProfileResponse)
async def update_profile(
    payload: ProfileUpdate, user: CurrentUserDependency, session: SessionDependency
) -> UserProfileResponse:
    return await auth_service.update_profile(payload=payload, user=user, session=session)


@router.put("/me/user-profile")
async def update_user_details(
    payload: UserDetailsUpdate, user: CurrentUserDependency, session: SessionDependency
) -> dict:
    return await auth_service.update_user_details(payload=payload, user=user, session=session)


@router.put("/me/personality", response_model=UserProfileResponse)
async def update_personality(
    payload: PersonalityUpdate, user: CurrentUserDependency, session: SessionDependency
) -> UserProfileResponse:
    return await auth_service.update_personality(payload=payload, user=user, session=session)


@router.get("/profile/options", response_model=ProfileOptionsResponse)
async def profile_options(
    session: SessionDependency, user: CurrentUserDependency
) -> ProfileOptionsResponse:
    return await auth_service.profile_options(session=session, user=user)


@router.get("/onboarding/companions")
async def companion_candidates(user: CurrentUserDependency, session: SessionDependency):
    from starry.services.companion_selection import candidates

    return await candidates(user, session)


@router.get("/onboarding/welcome")
async def initial_welcome_status(user: CurrentUserDependency, session: SessionDependency):
    from starry.services.companion_welcome import welcome_status

    return await welcome_status(session, user.id)


@router.post("/onboarding/welcome/retry")
async def retry_initial_welcome(user: CurrentUserDependency, session: SessionDependency):
    from starry.services.companion_welcome import retry_welcome

    return await retry_welcome(session, user.id)


@router.post("/onboarding/companions", response_model=UserProfileResponse)
async def choose_companions(
    payload: CompanionSelection, user: CurrentUserDependency, session: SessionDependency
):
    from starry.services.companion_selection import complete

    return await complete(user, session, payload.role_ids)
