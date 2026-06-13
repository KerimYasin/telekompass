from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select
from sqlalchemy.orm import selectinload
from uuid import UUID

from app.core.dependencies import get_db
from app.db.models.plan import Plan
from app.schemas.plan import (
    PlanComparisonRequest,
    PlanComparisonResponse,
    PlanCreate,
    PlanResponse,
)
from app.services.comparison_engine import ComparisonEngine
from app.services.nlp_tagger import tag_target_audience
from app.services.plan_service import (
    PlanPriceCategory,
    apply_blacklist_filter,
    apply_price_category_filter,
    filter_and_sort_plans,
)

router = APIRouter(prefix="/plans", tags=["plans"])

# selectinload seçenekleri — her sorgu tariff_prices'i de eager-load eder
_PLAN_OPTIONS = [
    selectinload(Plan.operator),
    selectinload(Plan.hidden_costs),
    selectinload(Plan.tariff_prices),
]

# Periyoda göre varsayılan minimum fiyat eşikleri (₺) — anormal veriye karşı güvenlik katmanı
_MIN_PRICE_FLOOR = {"daily": 1.0, "weekly": 5.0, "monthly": 15.0}
_MAX_PRICE_CEIL = 5000.0


@router.post("/compare", response_model=PlanComparisonResponse)
async def compare_plans(
    request: PlanComparisonRequest,
    session: AsyncSession = Depends(get_db),
):
    """
    Eski karşılaştırma endpoint'i (geriye dönük uyumluluk için korundu).
    Yeni akıllı öneriler için POST /api/v1/recommendations kullanın.
    """
    return await ComparisonEngine.compare_plans(request, session)


@router.post("", response_model=PlanResponse, status_code=201)
async def create_plan(
    payload: PlanCreate,
    session: AsyncSession = Depends(get_db),
):
    """
    Yeni tarife oluşturur.
    target_audience belirtilmemişse nlp_tagger otomatik etiketler.
    """
    # NLP auto-tag: eğer 'standart' geliyorsa isim/açıklama analiz edilir
    if payload.target_audience == "standart":
        audience = tag_target_audience(
            title=payload.name,
            description=payload.description or "",
        )
    else:
        audience = payload.target_audience

    plan = Plan(
        operator_id=payload.operator_id,
        name=payload.name,
        description=payload.description,
        plan_type=payload.plan_type,
        target_audience=audience,
        data_gb=payload.data_gb,
        is_unlimited_data=payload.is_unlimited_data,
        minutes=payload.minutes,
        sms=payload.sms,
        base_price=payload.base_price,
        first_month_discount=payload.first_month_discount,
        setup_fee=payload.setup_fee,
        cancellation_fee=payload.cancellation_fee,
        contract_months=payload.contract_months,
        valid_until=payload.valid_until,
        source_url=payload.source_url,
    )
    session.add(plan)
    await session.flush()  # plan.id oluşturulsun

    # TariffPrice satırlarını ekle
    from app.db.models.tariff_price import TariffPrice
    from app.db.models.plan_hidden_cost import PlanHiddenCost

    for tp in payload.tariff_prices:
        session.add(TariffPrice(plan_id=plan.id, **tp.model_dump()))

    for hc in payload.hidden_costs:
        session.add(PlanHiddenCost(plan_id=plan.id, **hc.model_dump()))

    await session.commit()
    await session.refresh(plan)

    # İlişkileri eager-load et
    stmt = select(Plan).options(*_PLAN_OPTIONS).where(Plan.id == plan.id)
    result = await session.execute(stmt)
    return result.scalar_one()


@router.get("/grouped", summary="Tarifeleri periyoda göre grupla")
async def list_plans_grouped(
    operator: str | None = Query(None, description="Operatör slug'ı"),
    target_audience: str | None = Query(
        None,
        description="standart | ogrenci | cocuk | emekli | kamu | yurt_disi",
    ),
    max_price: float | None = Query(None, description="Maksimum ücret (₺)"),
    exclude_anomalies: bool = Query(True, description="Anormal fiyatlı planları gizle"),
    session: AsyncSession = Depends(get_db),
):
    """
    Tarifeleri faturalama periyoduna göre gruplar.
    Flutter için: günlük / haftalık / aylık sekme ayrımı.

    Yanıt:
      {
        "daily":   [...],
        "weekly":  [...],
        "monthly": [...]
      }
    """
    stmt = select(Plan).options(*_PLAN_OPTIONS).where(Plan.is_active == True)  # noqa: E712

    if operator:
        stmt = stmt.join(Plan.operator).where(Plan.operator.has(slug=operator))
    if target_audience:
        stmt = stmt.where(Plan.target_audience == target_audience)
    if max_price:
        stmt = stmt.where(Plan.base_price <= max_price)
    if exclude_anomalies:
        from sqlalchemy import case, and_
        period_col = Plan.billing_period
        floor_expr = case(
            (period_col == "daily", _MIN_PRICE_FLOOR["daily"]),
            (period_col == "weekly", _MIN_PRICE_FLOOR["weekly"]),
            else_=_MIN_PRICE_FLOOR["monthly"],
        )
        stmt = stmt.where(
            and_(
                Plan.base_price >= floor_expr,
                Plan.base_price <= _MAX_PRICE_CEIL,
            )
        )

    result = await session.execute(stmt)
    plans = result.scalars().all()

    grouped: dict[str, list] = {"daily": [], "weekly": [], "monthly": []}
    for plan in plans:
        period = plan.billing_period or "monthly"
        bucket = grouped.get(period, grouped["monthly"])
        bucket.append(plan)

    return grouped


@router.get("", response_model=list[PlanResponse])
async def list_plans(
    operator: str | None = Query(None, description="Operatör slug'ı"),
    target_audience: str | None = Query(
        None,
        description="standart | ogrenci | cocuk | emekli | kamu | yurt_disi",
    ),
    min_data: float | None = Query(None, description="Minimum veri (GB)"),
    min_price: float | None = Query(None, ge=0, description="Minimum aylık ücret (₺)"),
    max_price: float | None = Query(None, description="Maksimum aylık ücret (₺)"),
    billing_period: str | None = Query(
        None,
        description="Opsiyonel periyot filtresi (daily | weekly | monthly). "
        "Verilmezse zaman bazlı filtre uygulanmaz.",
    ),
    category: PlanPriceCategory | None = Query(
        None,
        description=(
            "Fiyat odaklı kategori: "
            "ana_tarife (>450₺, Superbox/Turbobox hariç), "
            "ozel_tarife (<=450₺ veya Superbox/Turbobox). "
            "PlanListScreen sekmeleri bu parametreyi kullanır."
        ),
    ),
    exclude_anomalies: bool = Query(
        True,
        description=(
            "True ise anormal fiyatlı planları (günlük <1₺, haftalık <5₺, aylık <15₺ "
            "veya >5000₺) otomatik olarak sonuçlardan çıkar"
        ),
    ),
    quality_filter: bool = Query(
        True,
        description=(
            "True (varsayılan) ise veri kalitesi filtreleri uygulanır: "
            "• Ek Paket / Kampanya (plan_type=prepaid) planlar çıkarılır. "
            "• Adında 'tekrarsız, aşım, ön ödemeli, baz tarife' gibi kelime geçen planlar elenir. "
            "• Sonuçlar (data_gb/fiyat)*100 skoruna göre azalan sırada döner. "
            "False ise ham DB sırası döner (eski davranış)."
        ),
    ),
    page: int = Query(1, ge=1),
    limit: int = Query(100, ge=1, le=500),
    session: AsyncSession = Depends(get_db),
):
    """Tarifeleri filtreli listeler (tariff_prices dahil).

    **category** — Fiyat odaklı sekme filtresi (ana_tarife / ozel_tarife).

    **quality_filter=True (varsayılan)** — PlanListScreen için temiz veri:
    - Ek Paket / Kampanya türleri çıkarılır
    - Adında çöp kelime geçen planlar elenir
    - Sonuçlar GB/fiyat değer skoruna göre sıralanır (en mantıklı önce)

    billing_period yalnızca açıkça verilirse uygulanır; varsayılan olarak zaman bazlı filtre yoktur.
    """
    from sqlalchemy import and_

    stmt = select(Plan).options(*_PLAN_OPTIONS).where(Plan.is_active == True)  # noqa: E712
    stmt = apply_blacklist_filter(stmt)

    if operator:
        stmt = stmt.join(Plan.operator).where(Plan.operator.has(slug=operator))
    if target_audience:
        stmt = stmt.where(Plan.target_audience == target_audience)
    if min_data:
        stmt = stmt.where(
            (Plan.data_gb >= min_data) | (Plan.is_unlimited_data == True)  # noqa: E712
        )
    if min_price is not None:
        stmt = stmt.where(Plan.base_price >= min_price)
    if max_price:
        stmt = stmt.where(Plan.base_price <= max_price)

    # ── Opsiyonel periyot filtresi (açıkça istenirse) ───────────────────────
    if billing_period:
        stmt = stmt.where(Plan.billing_period == billing_period)

    # ── Fiyat odaklı kategori (Ana Tarife / Özel Tarifeler) ───────────────
    stmt = apply_price_category_filter(stmt, category)

    # ── Ek Paket / Kampanya filtresi (SQL) ──────────────────────────────────
    if quality_filter:
        from sqlalchemy import or_

        stmt = stmt.where(
            or_(
                Plan.plan_type != "prepaid",
                Plan.name.ilike("%Esneyen Paket%"),
            )
        )

    if exclude_anomalies:
        from sqlalchemy import case
        period_col = Plan.billing_period
        floor_expr = case(
            (period_col == "daily", _MIN_PRICE_FLOOR["daily"]),
            (period_col == "weekly", _MIN_PRICE_FLOOR["weekly"]),
            else_=_MIN_PRICE_FLOOR["monthly"],
        )
        stmt = stmt.where(
            and_(
                Plan.base_price >= floor_expr,
                Plan.base_price <= _MAX_PRICE_CEIL,
            )
        )

    # Sayfalama yalnızca quality_filter=False durumunda DB seviyesinde uygulanır.
    # quality_filter=True'da Python sıralaması yapıldığı için önce tüm sonuçları
    # çekip ardından dilim alırız (plan sayısı makul aralıkta kalır).
    if not quality_filter:
        offset = (page - 1) * limit
        stmt = stmt.offset(offset).limit(limit)

    result = await session.execute(stmt)
    plans = result.scalars().all()

    if quality_filter:
        # Python katmanı: çöp isim filtresi + değer skoruna göre sıralama
        plans = filter_and_sort_plans(plans)
        # Sayfalama: Python sıralamasından sonra dilim al
        offset = (page - 1) * limit
        plans = plans[offset: offset + limit]

    return plans


@router.get("/{plan_id}", response_model=PlanResponse)
async def get_plan(plan_id: UUID, session: AsyncSession = Depends(get_db)):
    """Tarife detaylarını döner (tariff_prices dahil)."""
    stmt = select(Plan).options(*_PLAN_OPTIONS).where(Plan.id == plan_id)
    result = await session.execute(stmt)
    plan = result.scalar_one_or_none()

    if not plan:
        raise HTTPException(status_code=404, detail="Plan bulunamadı")

    return plan
