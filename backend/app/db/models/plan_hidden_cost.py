from sqlalchemy import String, Numeric, ForeignKey, DateTime, func, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship
from datetime import datetime
from uuid import UUID, uuid4
from decimal import Decimal

from app.db.base import Base


class PlanHiddenCost(Base):
    __tablename__ = "plan_hidden_costs"

    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    plan_id: Mapped[UUID] = mapped_column(ForeignKey("plans.id"), index=True)
    cost_type: Mapped[str] = mapped_column(String(100))
    amount: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    description: Mapped[str] = mapped_column(String(500))
    applies_when: Mapped[str | None] = mapped_column(String(255), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    # relationships
    plan = relationship("Plan", back_populates="hidden_costs")

    def __repr__(self) -> str:
        return f"<PlanHiddenCost(type={self.cost_type}, amount={self.amount})>"
