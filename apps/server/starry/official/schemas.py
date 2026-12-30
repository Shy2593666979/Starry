from typing import Annotated, Literal

from pydantic import BaseModel, Field, StringConstraints

Question = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=240)]


class Exchange(BaseModel):
    question: Question
    answer: str = Field(min_length=1, max_length=600)


class Chat(BaseModel):
    person: Literal["girlfriend", "boyfriend", "yier", "bubu"]
    text: Question
    history: list[Exchange] = Field(default_factory=list, max_length=4)
