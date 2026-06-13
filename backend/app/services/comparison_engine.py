import structlog
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select
from sqlalchemy.orm import selectinload
from sqlalchemy import or_, and_
from decimal import Decimal
from typing import List

from app.db.models.plan import Plan
from app.db.models.operator import Operator
from app.schemas.plan import (
    PlanRecommendation,
    PlanComparisonRequest,
    PlanComparisonResponse,
)
from app.services.nlp_tagger import (
    plan_matches_audience,
    plan_matches_usage_preference,
    tag_target_audience,
)
from app.services.plan_service import apply_price_category_filter

logger = structlog.get_logger(__name__)

# Öneri listesinden dışlanacak anahtar kelimeler (büyük/küçük harf duyarsız)
_BLACKLISTED_KEYWORDS = [
    "aşım",
    "standart",
    "ön ödemeli",
    "kullandıkça öde",
    "baz tarife",
]


class ComparisonEngine:
    """Plan comparison and recommendation logic."""

    @staticmethod
    async def calculate_effective_price(plan: Plan) -> Decimal:
        """
        Sözleşmeli tarifelerde ilk ay indirimi dikkate alınarak
        aylık ortalama maliyet hesaplanır.
        """
        if plan.contract_months > 0:
            first_month = plan.base_price - plan.first_month_discount
            remaining_months = plan.contract_months - 1
            total = first_month + (plan.base_price * remaining_months)
            return total / plan.contract_months
        return plan.base_price

    @staticmethod
    def calculate_match_score(
        plan: Plan,
        monthly_data_gb: float | None,
        monthly_minutes: int | None,
        monthly_sms: int | None,
        target_audience: str = "standart",
        usage_preferences: list[str] | None = None,
    ) -> int:
        """
        Kullanıcı ihtiyaçlarına (veri, dakika, sms, hedef kitle) göre
        0-100 arasında eşleşme skoru hesaplar.
        """
        score = 50
        description = plan.description or ""

        if monthly_data_gb is not None:
            if plan.is_unlimited_data:
                score += 20
            elif plan.data_gb and plan.data_gb >= monthly_data_gb:
                score += 15

        if monthly_minutes is not None:
            if plan.minutes and plan.minutes >= monthly_minutes:
                score += 15

        if monthly_sms is not None:
            if plan.sms and plan.sms >= monthly_sms:
                score += 10

        tagged_audience = tag_target_audience(plan.name, description)
        if target_audience != "standart":
            if plan_matches_audience(plan.name, target_audience, description):
                score += 10
            elif tagged_audience == "standart":
                score += 3
        elif tagged_audience == "standart":
            score += 3

        if usage_preferences:
            matched_prefs = sum(
                1
                for pref in usage_preferences
                if plan_matches_usage_preference(plan.name, pref, description)
            )
            score += min(15, matched_prefs * 5)

        return min(100, score)

    @staticmethod
    def calculate_overage_risk(
        plan: Plan,
        monthly_data_gb: float | None,
        monthly_minutes: int | None,
        monthly_sms: int | None,
    ) -> str:
        """Kota aşım riskini belirler: low, medium, high."""
        risk_count = 0

        if monthly_data_gb and plan.data_gb and plan.data_gb < monthly_data_gb:
            risk_count += 1
        if monthly_minutes and plan.minutes and plan.minutes < monthly_minutes:
            risk_count += 1
        if monthly_sms and plan.sms and plan.sms < monthly_sms:
            risk_count += 1

        if risk_count == 0:
            return "low"
        elif risk_count == 1:
            return "medium"
        return "high"

    @staticmethod
    def calculate_cancellation_savings(
        effective_price: Decimal,
        months_remaining: int,
        cancellation_fee: Decimal,
        current_monthly_bill: Decimal,
    ) -> tuple[Decimal, Decimal, bool]:
        """
        Mimari C maddesi — Cayma Bedeli Hesabı.

        Formül:
          toplam_yeni_maliyet = (yeni_fiyat * kalan_ay) + cayma_bedeli
          mevcut_maliyet      = mevcut_fatura * kalan_ay
          tasarruf            = mevcut_maliyet - toplam_yeni_maliyet

        Returns:
            (total_cost_with_fee, savings, is_advantageous)
        """
        total_new = (effective_price * months_remaining) + cancellation_fee
        total_current = current_monthly_bill * months_remaining
        savings = total_current - total_new
        return total_new, savings, savings > Decimal("0")

    @staticmethod
    async def compare_plans(
        request: PlanComparisonRequest,
        session: AsyncSession,
    ) -> PlanComparisonResponse:
        """Ana karşılaştırma mantığı."""
        query = select(Plan).where(Plan.is_active == True)  # noqa: E712

        # Yalnızca Ana Tarife havuzu (>450₺ veya force-main; Superbox/Turbobox hariç)
        query = apply_price_category_filter(query, "ana_tarife")

        # Minimum fiyat eşiği: 400₺ altındaki tarifeler öneri dışı
        query = query.where(Plan.base_price >= Decimal("400"))

        # ── Kalite Filtresi 1: Gerçek internet paketi olmalı ─────────────────
        # data_gb > 0 VEYA sınırsız internet bayrağı işaretli olmalı.
        # 0 GB veya NULL data_gb'li baz/aşım tarifeleri öneri dışı kalır.
        query = query.where(
            or_(
                Plan.is_unlimited_data == True,  # noqa: E712
                and_(Plan.data_gb != None, Plan.data_gb > 0),  # noqa: E711
            )
        )

        # ── Kalite Filtresi 2: Kara liste anahtar kelimesi içermemeli ────────
        for keyword in _BLACKLISTED_KEYWORDS:
            query = query.where(Plan.name.notilike(f"%{keyword}%"))

        if request.contract_preference == "no_commitment":
            query = query.where(Plan.contract_months == 0)
        elif request.contract_preference == "12_months":
            query = query.where(Plan.contract_months >= 12)
        elif request.contract_preference == "24_months":
            query = query.where(Plan.contract_months >= 24)

        if request.max_budget:
            query = query.where(Plan.base_price <= request.max_budget)

        if request.include_operators:
            operator_stmt = select(Operator.id).where(
                Operator.slug.in_(request.include_operators)
            )
            op_result = await session.execute(operator_stmt)
            operator_ids = [row[0] for row in op_result]
            query = query.where(Plan.operator_id.in_(operator_ids))

        # ── Kullanım Alışkanlığı Filtresi ────────────────────────────────────
        # is_usage_filter_active=True ise yalnızca kullanıcının minimum
        # kotalarını karşılayan planlar listelenir.
        if request.is_usage_filter_active:
            if request.min_data_gb is not None and request.min_data_gb > 0:
                # Sınırsız internet planları her zaman koşulu karşılar
                query = query.where(
                    or_(
                        Plan.is_unlimited_data == True,  # noqa: E712
                        and_(
                            Plan.data_gb != None,  # noqa: E711
                            Plan.data_gb >= request.min_data_gb,
                        ),
                    )
                )

            if request.min_minutes is not None and request.min_minutes > 0:
                # minutes = None olan planlar (sınırsız konuşma) da koşulu karşılar
                query = query.where(
                    or_(
                        Plan.minutes == None,  # noqa: E711
                        Plan.minutes >= request.min_minutes,
                    )
                )

            if request.min_sms is not None and request.min_sms > 0:
                query = query.where(
                    or_(
                        Plan.sms == None,  # noqa: E711
                        Plan.sms >= request.min_sms,
                    )
                )

        query = query.options(
            selectinload(Plan.operator),
            selectinload(Plan.tariff_prices),
        )
        result = await session.execute(query)
        plans = list(result.scalars().all())

        # Hedef kitle: segment tarifeleri + genel (standart) tarifeler
        if request.target_audience != "standart":
            plans = [
                p
                for p in plans
                if plan_matches_audience(
                    p.name, request.target_audience, p.description or ""
                )
                or tag_target_audience(p.name, p.description or "") == "standart"
            ]

        # Kullanım tercihleri: seçilenlerden en az birine uyan tarifeler
        if request.usage_preferences:
            plans = [
                p
                for p in plans
                if any(
                    plan_matches_usage_preference(
                        p.name, pref, p.description or ""
                    )
                    for pref in request.usage_preferences
                )
            ]

        recommendations = []
        for plan in plans:
            effective_price = await ComparisonEngine.calculate_effective_price(plan)
            match_score = ComparisonEngine.calculate_match_score(
                plan,
                request.monthly_data_gb,
                request.monthly_minutes,
                request.monthly_sms,
                target_audience=request.target_audience,
                usage_preferences=request.usage_preferences,
            )
            overage_risk = ComparisonEngine.calculate_overage_risk(
                plan,
                request.monthly_data_gb,
                request.monthly_minutes,
                request.monthly_sms,
            )

            total_12month = plan.base_price * 12
            if plan.first_month_discount:
                total_12month -= plan.first_month_discount

            # Cayma bedeli hesabı (yalnızca kullanıcı mevcut fatura bilgisi girmişse)
            total_cost_with_fee: Decimal | None = None
            savings: Decimal | None = None
            is_advantageous = False

            if (
                request.current_monthly_bill
                and request.months_remaining_in_contract > 0
            ):
                total_cost_with_fee, savings, is_advantageous = (
                    ComparisonEngine.calculate_cancellation_savings(
                        effective_price=effective_price,
                        months_remaining=request.months_remaining_in_contract,
                        cancellation_fee=request.estimated_cancellation_fee,
                        current_monthly_bill=request.current_monthly_bill,
                    )
                )

            rec = PlanRecommendation(
                plan_id=plan.id,
                operator_name=plan.operator.name if plan.operator else "Bilinmiyor",
                plan_name=plan.name,
                target_audience=plan.target_audience,
                base_price=plan.base_price,
                effective_monthly_cost=effective_price,
                total_12month_cost=total_12month,
                match_score=match_score,
                overage_risk=overage_risk,
                recommendation_reason=f"İhtiyaçlarınızla %{match_score} uyumlu",
                data_gb=plan.data_gb,
                is_unlimited_data=plan.is_unlimited_data,
                minutes=plan.minutes,
                sms=plan.sms,
                total_cost_with_cancellation_fee=total_cost_with_fee,
                savings_vs_current=savings,
                is_advantageous=is_advantageous,
            )
            recommendations.append(rec)

        recommendations.sort(key=lambda x: (-x.match_score, x.effective_monthly_cost))

        logger.info(
            "comparison_completed",
            total_plans=len(recommendations),
            top_recommendation=recommendations[0].plan_name if recommendations else None,
        )

        return PlanComparisonResponse(
            recommended=recommendations,
            data_freshness={},
        )
