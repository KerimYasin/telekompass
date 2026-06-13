from pydantic import BaseModel
from uuid import UUID
from datetime import datetime

from app.schemas.operator import OperatorSummary


class NewsBase(BaseModel):
    operator_id: UUID | None = None
    title: str
    summary: str
    category: str
    source_url: str
    published_at: datetime


class NewsCreate(NewsBase):
    pass


class NewsResponse(NewsBase):
    id: UUID
    operator: OperatorSummary | None = None
    created_at: datetime

    class Config:
        from_attributes = True
