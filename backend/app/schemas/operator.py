from pydantic import BaseModel
from uuid import UUID
from datetime import datetime


class OperatorBase(BaseModel):
    slug: str
    name: str
    logo_url: str | None = None
    is_active: bool = True


class OperatorCreate(OperatorBase):
    pass


class OperatorSummary(BaseModel):
    id: UUID
    slug: str
    name: str
    logo_url: str | None = None

    class Config:
        from_attributes = True


class OperatorResponse(OperatorBase):
    id: UUID
    created_at: datetime
    updated_at: datetime

    class Config:
        from_attributes = True
