from dataclasses import dataclass, field
from typing import Any

from starry.config import Settings


@dataclass
class ServiceContext:
    settings: Settings
    database: Any
    runtime: Any
    chat_runs: Any
    voice_cloning: Any
    engagement: Any
    location: Any = None
    maps: Any = None
    chat_speech: Any = None
    group_chat: Any = None
    companion_welcome: Any = None
    party_games: Any = None
    public_base_url: str = ""
    client_address: str = "unknown"
    verification_codes: dict = field(default_factory=dict)
    password_reset_attempts: dict = field(default_factory=dict)
    preview_usage: dict = field(default_factory=dict)


@dataclass
class BinaryAsset:
    data: bytes
    media_type: str
    headers: dict[str, str] = field(default_factory=dict)
