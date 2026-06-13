from sqlalchemy import Numeric, Integer, DateTime, Boolean, ForeignKey, func
from sqlalchemy.orm import Mapped, mapped_column, relationship
from datetime import datetime
from uuid import UUID, uuid4
from decimal import Decimal

from app.db.base import Base


class TariffPrice(Base):
    """
    Dinamik Fiyatlandırma tablosu.
    Bir tarifenin (Plan) birden fazla fiyat satırı olabilir.
    Fiyatlar; yeni/eski müşteri ayrımına ve taahhüt dönemi aralığına göre değişir.

    Örnek:
      - is_new_customer=True,  contract_month_range_start=1,  contract_month_range_end=12  -> 199.90 TL
      - is_new_customer=True,  contract_month_range_start=13, contract_month_range_end=24  -> 229.90 TL
      - is_new_customer=False, contract_month_range_start=1,  contract_month_range_end=12  -> 249.90 TL
    """

    __tablename__ = "tariff_prices"

    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    plan_id: Mapped[UUID] = mapped_column(ForeignKey("plans.id"), index=True)

    # Yeni müşteri mi (True) yoksa mevcut/eski müşteri mi (False)?
    is_new_customer: Mapped[bool] = mapped_column(Boolean, default=True, index=True)

    # Taahhüt ayı aralığı başlangıcı (örn: 1. ay)
    contract_month_range_start: Mapped[int] = mapped_column(Integer, default=1)

    # Taahhüt ayı aralığı bitişi (örn: 12. ay)
    contract_month_range_end: Mapped[int] = mapped_column(Integer, default=12)

    # Bu koşullara uyan aylık fiyat (KDV dahil)
    price: Mapped[Decimal] = mapped_column(Numeric(10, 2))

    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    # relationship
    plan = relationship("Plan", back_populates="tariff_prices")

    def __repr__(self) -> str:
        customer_type = "yeni" if self.is_new_customer else "mevcut"
        return (
            f"<TariffPrice("
            f"plan_id={self.plan_id}, "
            f"musteri={customer_type}, "
            f"ay={self.contract_month_range_start}-{self.contract_month_range_end}, "
            f"fiyat={self.price}"
            f")>"
        )
