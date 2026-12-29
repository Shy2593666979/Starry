"""Shared limits for optional messages. User-scheduled agreements bypass this policy."""

import json
from collections import Counter
from contextlib import contextmanager
from datetime import datetime, timedelta

from sqlalchemy import update
from sqlmodel import select
from sqlmodel.ext.asyncio.session import AsyncSession

from starry.db.models import Conversation, Message, User
from starry.db.models.calls import CallInvitation
from starry.db.models.engagement import CompanionContactLog as Contact
from starry.db.models.engagement import CompanionEvent
from starry.db.models.games import PartyGame
from starry.db.models.groups import ChatGroup, GroupMessage

_calls = Counter()
GAP = timedelta(hours=2)
RECENT = timedelta(minutes=30)


@contextmanager
def active_call(user_id: str):
    _calls[user_id] += 1
    try:
        yield
    finally:
        _calls[user_id] -= 1
        if not _calls[user_id]:
            del _calls[user_id]


async def lock_user(session, uid):
    # Serialize the final quota check across different events and morning workers.
    await session.exec(update(User).where(User.id == uid).values(id=uid))


async def blocked(
    session: AsyncSession, uid: str, cid: str, now: datetime, *, morning=False
) -> tuple[str, datetime] | None:
    day = now.replace(hour=0, minute=0, second=0, microsecond=0)
    tomorrow = day + timedelta(days=1, hours=8)
    if now.hour < 8 or now.hour >= 23:
        return "quiet", day + timedelta(hours=8) if now.hour < 8 else tomorrow
    chat = await session.get(Conversation, cid)
    if not chat or chat.user_id != uid or chat.archived or chat.muted:
        return "unavailable", tomorrow
    if (
        await session.exec(
            select(CompanionEvent.id)
            .where(
                CompanionEvent.user_id == uid,
                CompanionEvent.conversation_id == cid,
                CompanionEvent.status == "silenced",
            )
            .limit(1)
        )
    ).first():
        return "silenced", tomorrow
    call = (
        select(CallInvitation.id)
        .where(
            CallInvitation.user_id == uid,
            (CallInvitation.status == "accepted")
            | ((CallInvitation.status == "ringing") & (CallInvitation.expires_at > now)),
        )
        .limit(1)
    )
    if uid in _calls or (await session.exec(call)).first():
        return "busy", now + timedelta(minutes=15)
    game = (
        await session.exec(select(PartyGame.state_json).where(PartyGame.active_user_id == uid))
    ).first()
    if game and not json.loads(game).get("paused"):
        return "busy", now + timedelta(minutes=15)
    sent = (
        select(Contact)
        .where(Contact.user_id == uid, Contact.action == "sent")
        .order_by(Contact.created_at.desc())
    )
    latest = (await session.exec(sent.limit(3))).all()
    if len(latest) == 3 and latest[-1].created_at >= day:
        return "daily_limit", tomorrow
    if latest and latest[0].created_at + GAP > now:
        return "interval", latest[0].created_at + GAP
    same = (
        await session.exec(
            sent.where(
                Contact.role_id == chat.role_id if chat.role_id else Contact.conversation_id == cid
            ).limit(2)
        )
    ).all()
    if len(same) == 2:
        if same[1].created_at >= day:
            return "partner_limit", tomorrow
        cool = same[0].created_at + timedelta(days=1)
        if (
            cool > now
            and not (
                await session.exec(
                    select(Message.id)
                    .where(
                        Message.conversation_id.in_([c.conversation_id for c in same]),
                        Message.role == "user",
                        Message.created_at > same[1].created_at,
                    )
                    .limit(1)
                )
            ).first()
        ):
            return "unanswered", cool
    private = (
        select(Message.created_at)
        .join(Conversation, Conversation.id == Message.conversation_id)
        .where(
            Conversation.user_id == uid, Message.role == "user", Message.created_at > now - RECENT
        )
        .order_by(Message.created_at.desc())
        .limit(1)
    )
    group = (
        select(GroupMessage.created_at)
        .join(ChatGroup, ChatGroup.id == GroupMessage.group_id)
        .where(
            ChatGroup.owner_id == uid,
            GroupMessage.sender_type == "user",
            GroupMessage.created_at > now - RECENT,
        )
        .order_by(GroupMessage.created_at.desc())
        .limit(1)
    )
    for query in (private, group):
        recent = (await session.exec(query)).first()
        if recent:
            return "recent_chat", recent + RECENT
    if (
        morning
        and (
            await session.exec(
                select(CompanionEvent.id)
                .where(
                    CompanionEvent.user_id == uid,
                    CompanionEvent.status == "pending",
                    CompanionEvent.next_check_at < now + GAP,
                    CompanionEvent.expires_at > now,
                )
                .limit(1)
            )
        ).first()
    ):
        return "event_first", now + GAP
    return None
