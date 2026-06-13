"""
Pydantic schema for standardized telecom plan data.
"""
from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from enum import Enum


class PlanType(str, Enum):
    postpaid = "postpaid"
    prepaid = "prepaid"
    hybrid = "hybrid"
    campaign = "campaign"  # For "Ek Paket/Kampanya"
    usage_based = "usage_based"  # For "Kullanım Bazlı/Aşım"
    roaming = "roaming"  # For "Yurt Dışı"


class TarifSchema(BaseModel):
    # Basic info
    operator_slug: str
    name: str
    plan_type: PlanType
    data_gb: Optional[float] = None
    is_unlimited_data: bool = False
    minutes: Optional[int] = None
    sms: Optional[int] = None
    # Pricing
    base_price: float
    first_month_discount: Optional[float] = None
    contract_months: int = 0
    # Faturalama periyodu: daily | weekly | monthly
    billing_period: str = "monthly"
    # Validity
    valid_until: datetime
    # Additional
    source_url: str
