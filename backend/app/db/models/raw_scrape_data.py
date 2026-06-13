from sqlalchemy import String, DateTime, func, Text, ForeignKey
from sqlalchemy.orm import Mapped, mapped_column, relationship
from datetime import datetime
from uuid import UUID, uuid4

from app.db.base import Base


class RawScrapeData(Base):
    __tablename__ = "raw_scrape_data"

    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    operator_id: Mapped[UUID] = mapped_column(ForeignKey("operators.id"), index=True)
    raw_content: Mapped[str] = mapped_column(Text)
    scraper_version: Mapped[str] = mapped_column(String(50))
    source_url: Mapped[str] = mapped_column(String(500))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    # relationships
    operator = relationship("Operator")

    def __repr__(self) -> str:
        return f"<RawScrapeData(operator_id={self.operator_id}, version={self.scraper_version})>"
