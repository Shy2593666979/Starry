"""Restrict model-proposed edits to the exact records provided for this turn."""

import json
from itertools import pairwise

from sqlmodel import select

from starry.db.models import Memory
from starry.db.repositories import MemoryRepository
from starry.db.time import beijing_now

CATEGORIES = {"identity", "preference", "habit", "goal", "relationship", "constraint"}
SCOPES = {"user", "role", "user_role"}


def _pairs(text):
    return set(pairwise(text))


async def candidates(session, uid, role_id, lines):
    recent = await MemoryRepository(session, uid).list(200, role_id=role_id)
    # Keep fresh context plus older records that share words with the correction.
    words = _pairs(" ".join(lines))
    ranked = sorted(recent[20:], key=lambda m: len(words & _pairs(m.content)), reverse=True)
    result = {}
    size = 0
    for row in recent[:20] + ranked[:20]:
        if size + len(row.content) > 6000:
            continue
        result[str(len(result) + 1)] = row
        size += len(row.content)
    return result


def render(rows):
    return json.dumps(
        [
            dict(id=key, category=m.category, scope=m.scope, content=m.content)
            for key, m in rows.items()
        ],
        ensure_ascii=False,
    )


async def apply_changes(session, uid, role_id, lines, rows, items):
    repository = MemoryRepository(session, uid)
    used = set()
    saved = 0
    for item in items:
        if saved >= 5:
            break
        if not isinstance(item, dict):
            continue
        action = item.get("action", "ADD")
        if action not in ("ADD", "UPDATE", "MERGE", "DELETE"):
            continue
        quote = item.get("evidence")
        if "action" in item and (
            not isinstance(quote, str)
            or not quote.strip()
            or not any(quote in line for line in lines)
        ):
            continue
        targets = []
        if action != "ADD":
            keys = item.get("ids") if action == "MERGE" else [item.get("id")]
            if not isinstance(keys, list) or not (
                2 <= len(keys) <= 5 if action == "MERGE" else len(keys) == 1
            ):
                continue
            keys = [str(k) for k in keys]
            if len(set(keys)) != len(keys) or any(k not in rows or k in used for k in keys):
                continue
            for key in keys:
                original = rows[key]
                current = await session.get(Memory, original.id)
                if (
                    not current
                    or current.user_id != uid
                    or current.category != original.category
                    or current.content != original.content
                    or current.scope != original.scope
                    or current.role_id != original.role_id
                ):
                    break
                targets.append(current)
            if len(targets) != len(keys):
                continue
            scope = targets[0].scope
            if item.get("scope", scope) != scope or any(
                t.scope != scope or t.role_id != (None if scope == "user" else role_id)
                for t in targets
            ):
                continue
            if action == "DELETE":
                if item.get("explicit_forget") is not True:
                    continue
                await session.delete(targets[0])
                await session.flush()
                used.update(keys)
                saved += 1
                continue
        else:
            scope = item.get("scope", "user")
        category = item.get("category", targets[0].category if targets else None)
        content = item.get("content")
        if not isinstance(scope, str) or scope not in SCOPES or (scope != "user" and not role_id):
            continue
        if (
            not isinstance(category, str)
            or category not in CATEGORIES
            or not isinstance(content, str)
            or not 0 < len(content.strip()) <= 2000
        ):
            continue
        content = content.strip()
        if not targets:
            await repository.add(content, category, scope=scope, role_id=role_id, commit=False)
        else:
            existing = (
                await session.exec(
                    select(Memory).where(
                        Memory.user_id == uid,
                        Memory.scope == scope,
                        Memory.role_id == targets[0].role_id,
                        Memory.content == content,
                    )
                )
            ).first()
            survivor = existing or targets[0]
            if existing and existing not in targets:
                # Never overwrite or remove a row outside the selected set.
                if existing.id not in {row.id for row in rows.values()}:
                    continue
                used.update(k for k, v in rows.items() if v.id == existing.id)
            else:
                survivor.content = content
                survivor.category = category
                survivor.created_at = beijing_now()
            for target in targets:
                if target.id != survivor.id:
                    await session.delete(target)
            used.update(keys)
            await session.flush()
        saved += 1
    return saved
