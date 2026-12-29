"""Stateless seat decisions. Only the acting player's private cards are accepted."""

import asyncio
import json
import logging
import time
from collections import Counter
from typing import Annotated, Literal

import httpx
from pydantic import BaseModel, ConfigDict, Field, model_validator

from starry.db.repositories import RoleRepository
from starry.services.exceptions import ServiceError
from starry.services.party_games import game_role

Rank = Annotated[int, Field(strict=True, ge=3, le=17)]
Cards = Annotated[list[Rank], Field(max_length=20)]
logger = logging.getLogger(__name__)


class Action(BaseModel):
    model_config = ConfigDict(extra="forbid")
    seat: Literal[0, 1, 2]
    cards: Cards


class Table(BaseModel):
    model_config = ConfigDict(extra="forbid")
    role_id: str = Field(min_length=1, max_length=100)
    seat: Literal[1, 2]
    landlord: Literal[-1, 0, 1, 2]
    hand: Cards
    counts: list[Annotated[int, Field(ge=0, le=20)]] = Field(min_length=3, max_length=3)
    bottom: list[Rank] = Field(max_length=3)
    multiplier: int = Field(ge=1, le=65536)
    history: list[Action] = Field(max_length=162)
    target: Action | None
    moves: list[Cards] = Field(max_length=100)
    bids: list[bool] = Field(max_length=3)

    @model_validator(mode="after")
    def check_view(self):
        bidding = self.landlord == -1
        if not self.hand or len(self.hand) != self.counts[self.seat]:
            raise ValueError("Invalid hand size")
        if bidding and (self.bottom or self.target or self.moves or self.history):
            raise ValueError("Cards cannot be revealed during bidding")
        if not bidding and (len(self.bottom) != 3 or not self.moves):
            raise ValueError("Incomplete turn")
        hand = Counter(self.hand)
        for move in self.moves:
            if not Counter(move) <= hand or (not move and not self.target):
                raise ValueError("Invalid choice")
        return self


class SpeechRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    role_id: str = Field(min_length=1, max_length=100)
    text: str = Field(min_length=1, max_length=60)


async def speech_source(games, user_id: str, payload: SpeechRequest) -> tuple[str, str | None]:
    text = payload.text.strip()
    if not text:
        raise ServiceError(422, "台词不能为空")
    async with games.database.session_factory() as session:
        roles = await RoleRepository(session).list_enabled(user_id)
        role = next((r for r in roles if r.id == payload.role_id), None)
        if role is None:
            raise ServiceError(422, "只能选择已添加的搭子")
        role = await game_role(session, user_id, role)
        return text, role.voice


def describe(cards):
    names = {11: "J", 12: "Q", 13: "K", 14: "A", 15: "2", 16: "小王", 17: "大王"}
    return " ".join(names.get(rank, str(rank)) for rank in cards) or "不出"


async def decide(games, user_id, table: Table):
    client = games.ai.decision
    if client is None:
        return {"choice": None}
    async with games.database.session_factory() as session:
        roles = await RoleRepository(session).list_enabled(user_id)
        role = next((r for r in roles if r.id == table.role_id), None)
        if role is None:
            raise ServiceError(422, "只能选择已添加的搭子")
        role = await game_role(session, user_id, role)
        persona = {
            "name": role.nickname,
            "style": role.speaking_style,
            "traits": json.loads(role.traits_json),
        }
    state = table.model_dump(exclude={"role_id", "moves"})
    state["persona"] = persona
    bidding = table.landlord == -1
    if bidding:
        options = (
            {"m0": "不抢", "m1": "抢地主"} if any(table.bids) else {"m0": "不叫", "m1": "叫地主"}
        )
    else:
        options = {f"m{i}": describe(cards) for i, cards in enumerate(table.moves)}
    instructions = (
        "你是三人斗地主的seat号玩家，结合persona性格在候选项中选一步争胜，不输出对话。"
        "座位0、1、2依次行动，counts按座位排列，landlord为地主。点数11到17是J Q K A 2 小王 大王。"
        "地主为-1时根据手牌强度叫抢，bids按行动顺序记录。否则按target跟牌，history中空牌表示过。"
        "优先走完、减少剩余手数，保留顺子和炸弹，农民协作放队友走，拦住即将走完的对手。"
    )
    started = time.monotonic()
    try:
        async with asyncio.timeout(2.4):
            result = await client.decide(state, options, instructions)
            if result in options:
                logger.info(
                    "doudizhu.decision phase=%s options=%d elapsed_ms=%.0f",
                    "bid" if bidding else "play",
                    len(options),
                    (time.monotonic() - started) * 1000,
                )
                return {"choice": int(result[1:])}
    except (TimeoutError, httpx.HTTPError, ValueError, TypeError, KeyError):
        logger.warning("Dou Dizhu decision unavailable, using local strategy")
    return {"choice": None}
