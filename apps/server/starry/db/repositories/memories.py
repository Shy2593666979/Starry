from sqlalchemy import delete, or_, tuple_
from sqlmodel import select
from sqlmodel.ext.asyncio.session import AsyncSession

from starry.db.models import (
    Conversation,
    Memory,
    MemoryCheckpoint,
    Message,
)
from starry.db.models.memories import EventCheckpoint
from starry.db.time import beijing_now


class MemoryCheckpointRepository:
    model = MemoryCheckpoint

    def __init__(self, session: AsyncSession, user_id: str) -> None:
        self._session = session
        self._user_id = user_id

    async def pending_messages(
        self,
        conversation_id: str,
        completed_message_id: str,
        role_id: str | None,
    ) -> list[Message]:
        # Both extractors use this window, so never load the entire chat to slice it.
        bounds = (
            select(Message.created_at, Message.id)
            .join(Conversation, Conversation.id == Message.conversation_id)
            .where(
                Message.conversation_id == conversation_id,
                Conversation.user_id == self._user_id,
                Message.status != "streaming",
                Message.message_type == "chat",
            )
        )
        end = (await self._session.exec(bounds.where(Message.id == completed_message_id))).first()
        if end is None:
            return []
        checkpoint = await self._get(conversation_id, role_id)
        position = tuple_(Message.created_at, Message.id)
        statement = select(Message).where(
            Message.conversation_id == conversation_id,
            Message.status != "streaming",
            Message.message_type == "chat",
            or_(Message.role_id.is_(None), Message.role_id == role_id),
            position <= tuple(end),
        )
        if checkpoint:
            start = (
                await self._session.exec(bounds.where(Message.id == checkpoint.last_message_id))
            ).first()
            if start:
                statement = statement.where(position > tuple(start))
        return list(
            (await self._session.exec(statement.order_by(Message.created_at, Message.id))).all()
        )

    async def advance(
        self,
        conversation_id: str,
        role_id: str | None,
        last_message_id: str,
    ) -> None:
        checkpoint = await self._get(conversation_id, role_id)
        if checkpoint is None:
            checkpoint = self.model(
                user_id=self._user_id,
                conversation_id=conversation_id,
                role_id=role_id,
                last_message_id=last_message_id,
            )
            self._session.add(checkpoint)
        else:
            checkpoint.last_message_id = last_message_id
            checkpoint.updated_at = beijing_now()
        await self._session.commit()

    async def _get(
        self, conversation_id: str, role_id: str | None
    ) -> MemoryCheckpoint | EventCheckpoint | None:
        role_filter = (
            self.model.role_id.is_(None) if role_id is None else self.model.role_id == role_id
        )
        return (
            await self._session.exec(
                select(self.model).where(
                    self.model.user_id == self._user_id,
                    self.model.conversation_id == conversation_id,
                    role_filter,
                )
            )
        ).first()


class EventCheckpointRepository(MemoryCheckpointRepository):
    model = EventCheckpoint


class MemoryRepository:
    def __init__(self, session: AsyncSession, user_id: str) -> None:
        self._session = session
        self._user_id = user_id

    async def list(self, limit: int = 50, role_id: str | None = None) -> list[Memory]:
        filters = [Memory.user_id == self._user_id]
        if role_id is None:
            filters.append(Memory.scope == "user")
        else:
            filters.append(or_(Memory.scope == "user", Memory.role_id == role_id))
        statement = select(Memory).where(*filters).order_by(Memory.created_at.desc()).limit(limit)
        return list((await self._session.exec(statement)).all())

    async def add(
        self,
        content: str,
        category: str = "fact",
        *,
        scope: str = "user",
        role_id: str | None = None,
        commit: bool = True,
    ) -> Memory:
        if scope not in {"user", "role", "user_role"}:
            raise ValueError("Invalid memory scope")
        if scope == "user":
            role_id = None
        elif role_id is None:
            raise ValueError("Role-scoped memories require role_id")
        existing = (
            await self._session.exec(
                select(Memory).where(
                    Memory.user_id == self._user_id,
                    Memory.content == content,
                    Memory.scope == scope,
                    Memory.role_id == role_id,
                )
            )
        ).first()
        if existing is not None:
            return existing
        memory = Memory(
            user_id=self._user_id,
            role_id=role_id,
            scope=scope,
            content=content,
            category=category,
        )
        self._session.add(memory)
        if commit:
            await self._session.commit()
            await self._session.refresh(memory)
        else:
            await self._session.flush()
        return memory

    async def delete(self, memory_id: str) -> bool:
        result = await self._session.exec(
            delete(Memory).where(
                Memory.id == memory_id,
                Memory.user_id == self._user_id,
            )
        )
        await self._session.commit()
        return bool(result.rowcount)
