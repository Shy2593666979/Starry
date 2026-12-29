"""Validate extracted events against the original speaker, scope and turn."""

import json
import re
from datetime import datetime, timedelta

from sqlmodel import select

from starry.db.models import Conversation, Message
from starry.db.models.engagement import CompanionEvent as Event

END = {"CANCEL": "cancelled", "COMPLETE": "completed", "DISMISS": "dismissed"}
TYPES = {
    "travel",
    "interview",
    "emotion",
    "study",
    "work",
    "life",
    "health",
    "other",
    "exam",
    "relationship",
    "family",
    "pet",
    "fitness",
    "anniversary",
    "holiday",
    "concern",
}


def describe(event):
    return dict(
        id=event.id,
        topic=event.topic,
        content=event.content,
        status=event.status,
        event_time=event.event_time.date().isoformat()
        if event.date_only and event.event_time
        else event.event_time,
        event_type=event.event_type,
        priority=event.priority,
        expires_at=event.expires_at,
        follow_up_count=event.follow_up_count,
        last_contact_at=event.last_contact_at,
    )


async def snapshot(session, uid, cid):
    rows = (
        await session.exec(
            select(Event)
            .where(
                Event.user_id == uid,
                Event.conversation_id == cid,
                Event.status.in_(["pending", "silenced"]),
            )
            .order_by(Event.created_at.desc())
            .limit(30)
        )
    ).all()
    return json.dumps([describe(e) for e in rows], default=str, ensure_ascii=False)


def parse_time(value, now):
    dt = datetime.fromisoformat(str(value))
    return dt.astimezone(now.tzinfo) if dt.tzinfo else dt.replace(tzinfo=now.tzinfo)


async def apply_events(session, payload, items, user_lines, now):
    actions = [x for x in items if isinstance(x, dict) and "action" in x]
    if not actions:
        return
    uid, cid = payload["user_id"], payload["conversation_id"]
    chat = await session.get(Conversation, cid)
    if (
        not chat
        or chat.user_id != uid
        or (payload.get("role_id") and chat.role_id != payload["role_id"])
    ):
        return
    if mid := payload.get("completed_message_id"):
        message = await session.get(Message, mid)
        if not message or message.conversation_id != cid:
            return
    rows = list(
        (
            await session.exec(
                select(Event).where(
                    Event.user_id == uid,
                    Event.status.in_(["pending", "silenced"]),
                    Event.expires_at > now,
                )
            )
        ).all()
    )
    for item in actions[:30]:
        action = item["action"]
        quote = item.get("evidence")
        if (
            not isinstance(action, str)
            or not isinstance(quote, str)
            or not quote.strip()
            or not any(quote in line for line in user_lines)
        ):
            continue
        local = [
            e for e in rows if e.conversation_id == cid and e.status in ("pending", "silenced")
        ]
        silent = next((e for e in local if e.status == "silenced"), None)
        if action == "ALLOW":
            if silent:
                silent.status = "completed"
            continue
        if action == "SILENCE":
            if not silent:
                marker = Event(
                    user_id=uid,
                    conversation_id=cid,
                    role_id=chat.role_id,
                    event_type="boundary",
                    topic="免打扰",
                    content="不要主动联系",
                    status="silenced",
                    next_check_at=now,
                    expires_at=now + timedelta(days=36500),
                )
                session.add(marker)
                rows.append(marker)
            for e in local:
                if e.status == "pending":
                    e.status = "dismissed"
                    e.revision += 1
            continue
        event = next((e for e in local if e.id == item.get("id") and e.status == "pending"), None)
        if action in END and event:
            event.status = END[action]
            event.revision += 1
            continue
        if silent or action not in ("CREATE", "UPDATE") or (action == "UPDATE" and not event):
            continue
        if item.get("confirmed") is not True:
            continue
        kind, topic, content = (item.get(k) for k in ("event_type", "topic", "content"))
        if (
            not all(isinstance(v, str) and v.strip() for v in (kind, topic, content))
            or kind not in TYPES
        ):
            continue
        topic = re.sub(r"\s+", "", topic)[:60]
        try:
            when = parse_time(item["event_time"], now) if item.get("event_time") else None
            due = max(parse_time(item.get("next_check_at"), now), now + timedelta(minutes=30))
            expiry = parse_time(item.get("expires_at"), now)
        except (ValueError, OverflowError):
            continue
        if kind in {"emotion", "concern", "relationship"} and not when:
            expiry = min(expiry, now + timedelta(hours=36))
        if kind == "anniversary" and not when:
            continue
        if when and kind == "anniversary":
            day = when.replace(hour=0, minute=0, second=0, microsecond=0)
            due = max(due, day + timedelta(hours=8))
            expiry = min(expiry, day + timedelta(days=1))
        if not due < expiry or (when and when >= expiry):
            continue
        if action == "CREATE":
            # Same user, topic and day: keep the original conversation as owner.
            if any(
                e.status == "pending"
                and e.topic == topic
                and (not when or not e.event_time or e.event_time.date() == when.date())
                for e in rows
            ):
                continue
            event = Event(user_id=uid, conversation_id=cid, role_id=chat.role_id, created_at=now)
            session.add(event)
            rows.append(event)
        event.topic = topic
        event.content = content.strip()[:300]
        event.event_type = kind
        event.date_only = bool(when and len(str(item["event_time"])) == 10)
        event.event_time = when
        event.next_check_at = due
        event.expires_at = expiry
        event.priority = {"low": 0, "high": 2}.get(str(item.get("priority")), 1)
        event.revision += 1
