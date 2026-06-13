"""
POST /api/v1/recommendations

Kullanıcının demografik ve taahhüt bilgilerini alır;
nlp_tagger ile hedef kitle eşleşmesi, comparison_engine ile
cayma bedeli dahil maliyet/tasarruf hesabı yaparak öneri listesi döner.

Mimari referansı: Bölüm B (Dinamik Fiyatlandırma) + Bölüm C (Akıllı Öneri ve Cayma Bedeli).
"""

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select
from sqlalchemy.orm import selectinload
from uuid import UUID
from decimal import Decimal

from app.core.dependencies import get_db
from app.db.models.plan import Plan
from app.db.models.tariff_price import TariffPrice
from app.schemas.plan import (
    PlanComparisonRequest,
    PlanComparisonResponse,
    PlanCreate,
    PlanResponse,
    TariffPriceResponse,
)
from app.services.comparison_engine import ComparisonEngine
from app.services.nlp_tagger import tag_target_audience

router = APIRouter(prefix="/recommendations", tags=["recommendations"])


@router.post("", response_model=PlanComparisonResponse)
async def get_recommendations(
    request: PlanComparisonRequest,
    session: AsyncSession = Depends(get_db),
):
    """
    Akıllı tarife önerisi hesaplar (yalnızca Ana Tarife havuzundan).

    - **target_audience**: standart, ogrenci, cocuk, emekli, kamu, yurt_disi —
      seçilen segmente uygun + genel tarifeler listelenir.
    - **usage_preferences**: sosyal, prime, ev_internet, aile (isteğe bağlı çoklu).
    - **is_new_customer**: Yeni/mevcut müşteri ayrımı için TariffPrice'daki
      fiyat satırını seçerken kullanılır.
    - **current_monthly_bill** + **months_remaining_in_contract** +
      **estimated_cancellation_fee** girilirse her tarife için
      cayma bedeli dahil toplam maliyet ve tasarruf miktarı hesaplanır.
    """
    return await ComparisonEngine.compare_plans(request, session)


@router.get("/plans/{plan_id}/prices", response_model=list[TariffPriceResponse])
async def get_plan_prices(
    plan_id: UUID,
    is_new_customer: bool | None = Query(None, description="Yeni müşteri filtresi"),
    session: AsyncSession = Depends(get_db),
):
    """
    Bir tarifenin tüm dinamik fiyat satırlarını döner.
    Opsiyonel olarak yeni/mevcut müşteri filtrelemesi yapılabilir.
    """
    stmt = select(TariffPrice).where(TariffPrice.plan_id == plan_id)
    if is_new_customer is not None:
        stmt = stmt.where(TariffPrice.is_new_customer == is_new_customer)
    stmt = stmt.order_by(
        TariffPrice.is_new_customer.desc(),
        TariffPrice.contract_month_range_start,
    )
    result = await session.execute(stmt)
    prices = result.scalars().all()
    return prices


@router.post("/tag", tags=["utils"])
async def tag_tariff(
    name: str = Query(..., description="Tarife adı"),
    description: str = Query("", description="Tarife açıklaması (opsiyonel)"),
):
    """
    Verilen tarife adı ve açıklamasını NLP taggera gönderir,
    hedef kitle etiketini döner.

    Scraper / ETL pipeline testleri için kullanışlıdır.

    Örnek: ?name=Freezone+Genç+10GB → { "target_audience": "ogrenci" }
    """
    audience = tag_target_audience(title=name, description=description)
    return {"input": {"name": name, "description": description}, "target_audience": audience}
