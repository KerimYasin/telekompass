"""Pydantic schemas for the haber (news) endpoints."""
from pydantic import BaseModel, Field
from datetime import datetime
from typing import Optional


class HaberNewsResponse(BaseModel):
    """Single news article — consumed by Flutter."""
    id: int
    operator_name: Optional[str] = Field(None, alias="operator_adi")
    title: Optional[str] = Field(None, alias="haber_basligi")
    summary: Optional[str] = Field(None, alias="ozet_metin")
    source_url: str = Field(..., alias="kaynak_link")
    published_at: Optional[datetime] = Field(None, alias="yayin_tarihi")
    is_active: bool = Field(True, alias="haber_durumu")
    category: str = "genel"

    model_config = {"populate_by_name": True, "from_attributes": True}


class PaginationMeta(BaseModel):
    page: int
    page_size: int
    total: int
    total_pages: int
    has_next: bool
    has_prev: bool


class HaberNewsListResponse(BaseModel):
    """Paginated news list — matches haber_proje API envelope for Flutter compatibility."""
    success: bool = True
    data: dict  # {"items": [...], "pagination": {...}}
    error: Optional[str] = None
