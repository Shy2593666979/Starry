import asyncio
import logging
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from starry.agent.model_client import create_group_model_client, create_model_client
from starry.agent.runtime import AgentRuntime
from starry.api import (
    agreements,
    asr,
    auth,
    call_invitations,
    chat,
    community,
    conversations,
    device_actions,
    engagement,
    group_calls,
    group_chat,
    guest,
    location,
    maps,
    memories,
    moments,
    party_games,
    party_voice,
    push,
    realtime_calls,
    reports,
    roles,
    stickers,
    voices,
)
from starry.api.exceptions import register_exception_handlers
from starry.api.middleware import RequestLoggingMiddleware
from starry.api.response import EnvelopeRoute
from starry.background import EngagementService
from starry.background.agreements import worker
from starry.config import Settings, get_settings
from starry.db.session import Database
from starry.official import install as install_website
from starry.push import PushService, create_push_provider
from starry.services.chat_runs import ChatRunService
from starry.services.chat_speech import ChatSpeechService
from starry.services.companion_welcome import CompanionWelcomeService
from starry.services.context import ServiceContext
from starry.services.group_chat import GroupChatService
from starry.services.location import LocationService
from starry.services.logging import configure_logging, log_event
from starry.services.maps import MapsService
from starry.services.reply_tts import ReplyTTS
from starry.services.voice_cloning import VoiceCloningService
from starry.tools import create_tool_registry

logger = logging.getLogger(__name__)


def create_app(settings: Settings | None = None) -> FastAPI:
    resolved_settings = settings or get_settings()
    if resolved_settings.app.environment != "test":
        configure_logging(resolved_settings.logging)
    database = Database(resolved_settings.database.url)
    model_client = create_model_client(resolved_settings)
    push_service = PushService(
        database.session_factory,
        create_push_provider(resolved_settings),
        poll_seconds=resolved_settings.push.worker_poll_seconds,
    )
    location_service = LocationService(resolved_settings.redis.url)
    from starry.agent.decision_model_client import DecisionModelClient

    decision = (
        DecisionModelClient(resolved_settings.decision_model)
        if resolved_settings.decision_model.enabled
        else None
    )
    engagement_service = (
        None
        if resolved_settings.app.environment == "test"
        else EngagementService(
            database.session_factory,
            model_client,
            redis_url=resolved_settings.redis.url,
            decision=decision,
            recommendation_delay=resolved_settings.engagement.recommendation_delay_seconds,
            poll_seconds=resolved_settings.engagement.worker_poll_seconds,
            worker_concurrency=resolved_settings.engagement.worker_concurrency,
            push_service=push_service,
            timezone=resolved_settings.app.timezone,
            location=location_service,
        )
    )
    maps_service = MapsService(resolved_settings.maps)
    tool_registry = create_tool_registry(maps_service, location_service)
    runtime = AgentRuntime(
        model_client,
        tool_registry,
        assistant_name=resolved_settings.agent.assistant_name,
        persona=resolved_settings.agent.assistant_persona,
        timezone=resolved_settings.app.timezone,
        engagement=engagement_service,
        location=location_service,
    )
    voice_cloning = VoiceCloningService(database, resolved_settings)
    reply_tts = ReplyTTS(voice_cloning)
    chat_runs = ChatRunService(database.session_factory, runtime, reply_tts)
    chat_speech = ChatSpeechService(voice_cloning)
    groups = GroupChatService(
        database,
        create_group_model_client(resolved_settings),
        resolved_settings.social_agent_runtime,
        decision_model=decision,
        route_tools=tool_registry if resolved_settings.maps.api_key else None,
        reply_tts=reply_tts,
    )
    groups.push_service = push_service
    welcomes = CompanionWelcomeService(database, model_client, groups)
    from starry.services.party_games import PartyGameService

    games = PartyGameService(database, groups.model, decision)

    @asynccontextmanager
    async def lifespan(application: FastAPI) -> AsyncIterator[None]:
        await database.initialize()
        await tool_registry.start()
        application.state.guest_model = model_client
        application.state.database = database
        application.state.runtime = runtime
        application.state.party_games = games
        await games.start()
        application.state.chat_runs = chat_runs
        application.state.tools = tool_registry
        application.state.engagement = engagement_service
        application.state.settings = resolved_settings
        application.state.push = push_service
        application.state.voice_cloning = voice_cloning
        application.state.location = location_service
        application.state.services = ServiceContext(
            resolved_settings,
            database,
            runtime,
            chat_runs,
            voice_cloning,
            engagement_service,
            location=location_service,
            maps=maps_service,
            chat_speech=chat_speech,
            group_chat=groups,
            companion_welcome=welcomes,
            party_games=games,
        )
        await groups.start(proactive=resolved_settings.app.environment != "test")
        if resolved_settings.app.environment != "test":
            await welcomes.start()
        await voice_cloning.start()
        await push_service.start()
        if engagement_service is not None:
            await engagement_service.start()
        log_event(logger, logging.INFO, "application.started")
        scheduler = None
        if resolved_settings.app.environment != "test":
            scheduler = asyncio.create_task(
                worker(
                    database.session_factory,
                    model_client,
                    tool_registry,
                    push_service,
                    location_service,
                )
            )
        try:
            yield
        finally:
            if scheduler:
                scheduler.cancel()
                await asyncio.gather(scheduler, return_exceptions=True)
        if engagement_service is not None:
            await engagement_service.close()
        await welcomes.close()
        await games.close()
        await groups.close()
        await chat_runs.close()
        await chat_speech.close()
        await reply_tts.close()
        await voice_cloning.close()
        await application.state.services.maps.close()
        await location_service.close()
        await push_service.close()
        await tool_registry.aclose()
        if close_model := getattr(model_client, "aclose", None):
            await close_model()
        await database.dispose()
        log_event(logger, logging.INFO, "application.stopped")

    application = FastAPI(
        title=resolved_settings.app.name,
        version="1.0",
        lifespan=lifespan,
    )
    application.add_middleware(RequestLoggingMiddleware)
    application.router.route_class = EnvelopeRoute
    register_exception_handlers(application)
    application.add_middleware(
        CORSMiddleware,
        allow_origins=resolved_settings.server.cors_origins,
        allow_credentials=False,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @application.get(f"{resolved_settings.server.api_prefix}/health", tags=["system"])
    async def health() -> dict[str, str]:
        return {"status": "ok"}

    application.include_router(auth.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(chat.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(moments.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(agreements.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(reports.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(conversations.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(memories.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(device_actions.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(call_invitations.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(engagement.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(push.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(asr.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(realtime_calls.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(roles.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(voices.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(community.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(group_chat.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(party_games.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(party_voice.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(group_calls.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(stickers.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(location.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(maps.router, prefix=resolved_settings.server.api_prefix)
    application.include_router(guest.router, prefix=resolved_settings.server.api_prefix)
    application.mount(f"{resolved_settings.server.api_prefix}/visit", guest.ui)
    install_website(application, resolved_settings)
    return application
