import secrets

from sqlmodel import Field, SQLModel


class GuestLink(SQLModel, table=True):
    __tablename__ = "guest_links"
    owner: str = Field(primary_key=True, foreign_key="users.id", ondelete="CASCADE")
    companion: str = Field(primary_key=True, foreign_key="roles.id", ondelete="CASCADE")
    token: str = Field(
        default_factory=lambda: secrets.token_urlsafe(32), unique=True, max_length=43
    )
