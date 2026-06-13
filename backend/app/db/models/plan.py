from sqlalchemy import String, Numeric, Integer, DateTime, Boolean, ForeignKey, func, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship
from datetime import datetime
from uuid import UUID, uuid4
from decimal import Decimal

from app.db.base import Base


class Plan(Base):
    __tablename__ = "plans"

    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    operator_id: Mapped[UUID] = mapped_column(ForeignKey("operators.id"), index=True)
    name: Mapped[str] = mapped_column(String(255))
    description: Mapped[str | None] = mapped_column(Text, nullable=True)
    plan_type: Mapped[str] = mapped_column(String(20))  # prepaid, postpaid, hybrid
    # Veri Etiketleme: nlp_tagger tarafından otomatik belirlenir
    # Olası değerler: standart, ogrenci, cocuk, emekli, kamu, yurt_disi
    target_audience: Mapped[str] = mapped_column(String(20), default="standart", index=True)
    data_gb: Mapped[float | None] = mapped_column(nullable=True)
    is_unlimited_data: Mapped[bool] = mapped_column(Boolean, default=False)
    minutes: Mapped[int | None] = mapped_column(nullable=True)
    sms: Mapped[int | None] = mapped_column(nullable=True)
    base_price: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    first_month_discount: Mapped[Decimal] = mapped_column(Numeric(10, 2), default=Decimal("0"))
    setup_fee: Mapped[Decimal] = mapped_column(Numeric(10, 2), default=Decimal("0"))
    cancellation_fee: Mapped[Decimal] = mapped_column(Numeric(10, 2), default=Decimal("0"))
    contract_months: Mapped[int] = mapped_column(default=0)  # 0 = taahhütsüz
    # Faturalama periyodu: daily | weekly | monthly
    billing_period: Mapped[str] = mapped_column(String(10), default="monthly", index=True)
    vat_rate: Mapped[Decimal] = mapped_column(Numeric(5, 2), default=Decimal("0.20"))
    valid_until: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    source_url: Mapped[str] = mapped_column(String(500))
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now()
    )

    # relationships
    operator = relationship("Operator", back_populates="plans")
    hidden_costs = relationship("PlanHiddenCost", back_populates="plan", cascade="all, delete-orphan")
    # Dinamik Fiyatlandırma: bir tarifenin birden fazla fiyat satırı olabilir
    tariff_prices = relationship("TariffPrice", back_populates="plan", cascade="all, delete-orphan")

    @property
    def value_score(self) -> float | None:
        """
        (data_gb / base_price) * 100 — GB başına değer skoru.
        Pydantic from_attributes=True ile otomatik olarak PlanResponse'a yansır.
        Sınırsız veri planları için sabit 999 999 döner.
        """
        if self.is_unlimited_data:
            return 999_999.0
        gb = self.data_gb
        price = float(self.base_price) if self.base_price else 0.0
        if gb and gb > 0 and price > 0:
            return round((float(gb) / price) * 100, 4)
        return None

    def __repr__(self) -> str:
        return f"<Plan(name={self.name}, target_audience={self.target_audience})>"
