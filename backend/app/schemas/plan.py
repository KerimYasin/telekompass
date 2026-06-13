from pydantic import BaseModel, field_validator
from uuid import UUID
from datetime import datetime
from decimal import Decimal
from typing import List, Literal

from app.schemas.operator import OperatorSummary

BillingPeriod = Literal["daily", "weekly", "monthly"]


# ---------------------------------------------------------------------------
# TariffPrice şemaları (Dinamik Fiyatlandırma)
# ---------------------------------------------------------------------------

class TariffPriceBase(BaseModel):
    is_new_customer: bool = True
    contract_month_range_start: int = 1
    contract_month_range_end: int = 12
    price: Decimal

    @field_validator("contract_month_range_end")
    @classmethod
    def end_must_be_gte_start(cls, v: int, info) -> int:
        start = info.data.get("contract_month_range_start", 1)
        if v < start:
            raise ValueError("contract_month_range_end, contract_month_range_start'tan küçük olamaz.")
        return v


class TariffPriceCreate(TariffPriceBase):
    pass


class TariffPriceResponse(TariffPriceBase):
    id: UUID
    plan_id: UUID
    created_at: datetime

    class Config:
        from_attributes = True


# ---------------------------------------------------------------------------
# PlanHiddenCost şeması
# ---------------------------------------------------------------------------

class PlanHiddenCostSchema(BaseModel):
    cost_type: str
    amount: Decimal
    description: str
    applies_when: str | None = None

    class Config:
        from_attributes = True


# ---------------------------------------------------------------------------
# Plan (Tariff) şemaları
# ---------------------------------------------------------------------------

TargetAudience = Literal[
    "standart",
    "ogrenci",
    "cocuk",
    "emekli",
    "kamu",
    "yurt_disi",
]

UsagePreference = Literal["sosyal", "prime", "ev_internet", "aile"]


class PlanBase(BaseModel):
    operator_id: UUID
    name: str
    description: str | None = None
    plan_type: str
    # Veri Etiketleme: nlp_tagger tarafından belirlenir; manuel olarak da gönderilebilir
    target_audience: TargetAudience = "standart"
    data_gb: float | None = None
    is_unlimited_data: bool = False
    minutes: int | None = None
    sms: int | None = None
    base_price: Decimal
    first_month_discount: Decimal = Decimal("0")
    setup_fee: Decimal = Decimal("0")
    cancellation_fee: Decimal = Decimal("0")
    contract_months: int = 0
    billing_period: BillingPeriod = "monthly"
    valid_until: datetime | None = None
    source_url: str


class PlanCreate(PlanBase):
    hidden_costs: List[PlanHiddenCostSchema] = []
    tariff_prices: List[TariffPriceCreate] = []


class PlanResponse(PlanBase):
    id: UUID
    operator: OperatorSummary | None = None
    is_active: bool
    created_at: datetime
    updated_at: datetime
    hidden_costs: List[PlanHiddenCostSchema] = []
    tariff_prices: List[TariffPriceResponse] = []
    # (data_gb / base_price) * 100 — GB başına değer skoru.
    # Plan ORM property'sinden otomatik doldurulur; None = veri/fiyat eksik.
    value_score: float | None = None

    class Config:
        from_attributes = True


# ---------------------------------------------------------------------------
# Karşılaştırma şemaları
# ---------------------------------------------------------------------------

class PlanComparisonRequest(BaseModel):
    monthly_data_gb: float | None = None
    monthly_minutes: int | None = None
    monthly_sms: int | None = None
    contract_preference: str = "no_commitment"  # no_commitment, 12_months, 24_months
    max_budget: Decimal | None = None
    include_operators: List[str] | None = None
    # Kullanıcı demografik bilgileri (mimari B ve C maddelerine göre)
    target_audience: TargetAudience = "standart"
    is_new_customer: bool = True
    # Cayma bedeli hesabı için
    current_monthly_bill: Decimal | None = None
    months_remaining_in_contract: int = 0
    estimated_cancellation_fee: Decimal = Decimal("0")
    # Kullanım alışkanlığı filtresi — minimum kota gereksinimleri
    is_usage_filter_active: bool = False
    min_data_gb: float | None = None
    min_minutes: int | None = None
    min_sms: int | None = None
    # İsteğe bağlı kullanım tercihleri (sosyal, prime, ev_internet, aile)
    usage_preferences: List[str] = []


class PlanRecommendation(BaseModel):
    plan_id: UUID
    operator_name: str
    plan_name: str
    target_audience: TargetAudience
    base_price: Decimal
    effective_monthly_cost: Decimal
    total_12month_cost: Decimal
    match_score: int  # 0-100
    overage_risk: str  # low, medium, high
    recommendation_reason: str
    # Tarife detay alanları (Flutter UI için)
    data_gb: float | None = None
    is_unlimited_data: bool = False
    minutes: int | None = None
    sms: int | None = None
    # Cayma bedeli dahil toplam maliyet ve tasarruf (Mimari C maddesi)
    total_cost_with_cancellation_fee: Decimal | None = None
    savings_vs_current: Decimal | None = None
    is_advantageous: bool = False


class PlanComparisonResponse(BaseModel):
    recommended: List[PlanRecommendation]
    data_freshness: dict
