import asyncio
from datetime import UTC, datetime, timedelta
from decimal import Decimal

from sqlalchemy import select

from app.db.base import async_session
from app.db.models.news import News
from app.db.models.operator import Operator
from app.db.models.plan import Plan
from app.db.models.plan_hidden_cost import PlanHiddenCost

DEMO_SOURCE_PREFIX = "demo://"

OPERATOR_DEFINITIONS = [
    {
        "slug": "turkcell",
        "name": "Turkcell",
        "logo_url": None,
    },
    {
        "slug": "vodafone",
        "name": "Vodafone",
        "logo_url": None,
    },
    {
        "slug": "turk-telekom",
        "name": "Turk Telekom",
        "logo_url": None,
    },
]

PLAN_DEFINITIONS = {
    "turkcell": [
        {
            "name": "Platinum 20 GB",
            "plan_type": "postpaid",
            "data_gb": 20.0,
            "minutes": 1000,
            "sms": 250,
            "base_price": Decimal("349.90"),
            "first_month_discount": Decimal("50.00"),
            "setup_fee": Decimal("0.00"),
            "cancellation_fee": Decimal("0.00"),
            "contract_months": 12,
            "source_url": "demo://plans/turkcell/platinum-20-gb",
            "hidden_costs": [
                {
                    "cost_type": "Hat Aktivasyonu",
                    "amount": Decimal("39.90"),
                    "description": "Yeni hat açılış ücreti",
                    "applies_when": "Sadece ilk ay",
                },
            ],
        },
        {
            "name": "Genclik 30 GB",
            "plan_type": "postpaid",
            "data_gb": 30.0,
            "minutes": 750,
            "sms": 250,
            "base_price": Decimal("289.90"),
            "first_month_discount": Decimal("20.00"),
            "setup_fee": Decimal("0.00"),
            "cancellation_fee": Decimal("0.00"),
            "contract_months": 0,
            "source_url": "demo://plans/turkcell/genclik-30-gb",
            "hidden_costs": [],
        },
        {
            "name": "Mega 50 GB",
            "plan_type": "postpaid",
            "data_gb": 50.0,
            "minutes": 2000,
            "sms": 500,
            "base_price": Decimal("429.90"),
            "first_month_discount": Decimal("0.00"),
            "setup_fee": Decimal("0.00"),
            "cancellation_fee": Decimal("0.00"),
            "contract_months": 12,
            "source_url": "demo://plans/turkcell/mega-50-gb",
            "hidden_costs": [],
        },
    ],
    "vodafone": [
        {
            "name": "Redli 25 GB",
            "plan_type": "postpaid",
            "data_gb": 25.0,
            "minutes": 1000,
            "sms": 250,
            "base_price": Decimal("319.90"),
            "first_month_discount": Decimal("30.00"),
            "setup_fee": Decimal("0.00"),
            "cancellation_fee": Decimal("0.00"),
            "contract_months": 12,
            "source_url": "demo://plans/vodafone/redli-25-gb",
            "hidden_costs": [
                {
                    "cost_type": "Telsiz Kullanimi",
                    "amount": Decimal("21.50"),
                    "description": "Aylik telsiz kullanim tutari",
                    "applies_when": "Her ay",
                },
            ],
        },
        {
            "name": "FreeZone 20 GB",
            "plan_type": "postpaid",
            "data_gb": 20.0,
            "minutes": 750,
            "sms": 250,
            "base_price": Decimal("269.90"),
            "first_month_discount": Decimal("15.00"),
            "setup_fee": Decimal("0.00"),
            "cancellation_fee": Decimal("0.00"),
            "contract_months": 0,
            "source_url": "demo://plans/vodafone/freezone-20-gb",
            "hidden_costs": [],
        },
        {
            "name": "Sinirsiz Video 40 GB",
            "plan_type": "postpaid",
            "data_gb": 40.0,
            "minutes": 2000,
            "sms": 500,
            "base_price": Decimal("389.90"),
            "first_month_discount": Decimal("0.00"),
            "setup_fee": Decimal("0.00"),
            "cancellation_fee": Decimal("0.00"),
            "contract_months": 12,
            "source_url": "demo://plans/vodafone/sinirsiz-video-40-gb",
            "hidden_costs": [],
        },
    ],
    "turk-telekom": [
        {
            "name": "Prime 15 GB",
            "plan_type": "postpaid",
            "data_gb": 15.0,
            "minutes": 1000,
            "sms": 1000,
            "base_price": Decimal("259.90"),
            "first_month_discount": Decimal("25.00"),
            "setup_fee": Decimal("0.00"),
            "cancellation_fee": Decimal("0.00"),
            "contract_months": 12,
            "source_url": "demo://plans/turk-telekom/prime-15-gb",
            "hidden_costs": [],
        },
        {
            "name": "Selfy 25 GB",
            "plan_type": "postpaid",
            "data_gb": 25.0,
            "minutes": 750,
            "sms": 250,
            "base_price": Decimal("279.90"),
            "first_month_discount": Decimal("10.00"),
            "setup_fee": Decimal("0.00"),
            "cancellation_fee": Decimal("0.00"),
            "contract_months": 0,
            "source_url": "demo://plans/turk-telekom/selfy-25-gb",
            "hidden_costs": [],
        },
        {
            "name": "Ailece 40 GB",
            "plan_type": "postpaid",
            "data_gb": 40.0,
            "minutes": 3000,
            "sms": 1000,
            "base_price": Decimal("369.90"),
            "first_month_discount": Decimal("0.00"),
            "setup_fee": Decimal("49.90"),
            "cancellation_fee": Decimal("0.00"),
            "contract_months": 12,
            "source_url": "demo://plans/turk-telekom/ailece-40-gb",
            "hidden_costs": [
                {
                    "cost_type": "Kurulum",
                    "amount": Decimal("49.90"),
                    "description": "Ilk kurulum ucreti",
                    "applies_when": "Sadece ilk ay",
                },
            ],
        },
    ],
}

NEWS_DEFINITIONS = [
    {
        "operator_slug": "turkcell",
        "title": "Turkcell Bahar Kampanyasi",
        "summary": "Secili paketlerde ilk ay indirim ve ek 5 GB internet firsati.",
        "category": "campaign",
        "source_url": "demo://news/turkcell/bahar-kampanyasi",
        "published_at": datetime.now(UTC) - timedelta(days=1),
    },
    {
        "operator_slug": "vodafone",
        "title": "Vodafone Red Yeni Musteri Avantaji",
        "summary": "Yeni gelen musterilere ilk 3 ay boyunca ek sosyal medya paketi.",
        "category": "campaign",
        "source_url": "demo://news/vodafone/red-yeni-musteri",
        "published_at": datetime.now(UTC) - timedelta(days=2),
    },
    {
        "operator_slug": "turk-telekom",
        "title": "Turk Telekom Selfy Yaz Donemi",
        "summary": "Selfy tarifelerinde yaz donemine ozel ekstra dakika ve internet.",
        "category": "new_plan",
        "source_url": "demo://news/turk-telekom/selfy-yaz-donemi",
        "published_at": datetime.now(UTC) - timedelta(days=3),
    },
]


async def _get_or_create_operator(session, definition: dict) -> Operator:
    result = await session.execute(
        select(Operator).where(Operator.slug == definition["slug"])
    )
    operator = result.scalar_one_or_none()

    if operator is None:
        operator = Operator(
            slug=definition["slug"],
            name=definition["name"],
            logo_url=definition["logo_url"],
            is_active=True,
        )
        session.add(operator)
        await session.flush()
        return operator

    operator.name = definition["name"]
    operator.logo_url = definition["logo_url"]
    operator.is_active = True
    await session.flush()
    return operator


async def _upsert_plan(session, operator: Operator, definition: dict) -> None:
    result = await session.execute(
        select(Plan).where(Plan.source_url == definition["source_url"])
    )
    plan = result.scalar_one_or_none()

    if plan is None:
        plan = Plan(
            operator_id=operator.id,
            name=definition["name"],
            plan_type=definition["plan_type"],
            data_gb=definition["data_gb"],
            is_unlimited_data=definition.get("is_unlimited_data", False), # Use value from definition or default to False
            minutes=definition["minutes"],
            sms=definition["sms"],
            base_price=definition["base_price"],
            first_month_discount=definition["first_month_discount"],
            setup_fee=definition["setup_fee"],
            cancellation_fee=definition["cancellation_fee"],
            contract_months=definition["contract_months"],
            source_url=definition["source_url"],
            valid_until=datetime.now(UTC) + timedelta(days=90),
            is_active=True,
        )
        session.add(plan)
        await session.flush()
    else:
        plan.operator_id = operator.id
        plan.name = definition["name"]
        plan.plan_type = definition["plan_type"]
        plan.data_gb = definition["data_gb"]
        plan.is_unlimited_data = definition.get("is_unlimited_data", False) # Update this field as well
        plan.minutes = definition["minutes"]
        plan.sms = definition["sms"]
        plan.base_price = definition["base_price"]
        plan.first_month_discount = definition["first_month_discount"]
        plan.setup_fee = definition["setup_fee"]
        plan.cancellation_fee = definition["cancellation_fee"]
        plan.contract_months = definition["contract_months"]
        plan.valid_until = datetime.now(UTC) + timedelta(days=90)
        plan.is_active = True
        await session.flush()

        hidden_cost_result = await session.execute(
            select(PlanHiddenCost).where(PlanHiddenCost.plan_id == plan.id)
        )
        for hidden_cost in hidden_cost_result.scalars().all():
            await session.delete(hidden_cost)
        await session.flush()

    for hidden_cost in definition["hidden_costs"]:
        session.add(
            PlanHiddenCost(
                plan_id=plan.id,
                cost_type=hidden_cost["cost_type"],
                amount=hidden_cost["amount"],
                description=hidden_cost["description"],
                applies_when=hidden_cost["applies_when"],
            )
        )


async def _upsert_news(session, operator_map: dict[str, Operator], definition: dict) -> None:
    result = await session.execute(
        select(News).where(News.source_url == definition["source_url"])
    )
    news = result.scalar_one_or_none()
    operator = operator_map[definition["operator_slug"]]

    if news is None:
        news = News(
            operator_id=operator.id,
            title=definition["title"],
            summary=definition["summary"],
            category=definition["category"],
            source_url=definition["source_url"],
            published_at=definition["published_at"],
        )
        session.add(news)
        return

    news.operator_id = operator.id
    news.title = definition["title"]
    news.summary = definition["summary"]
    news.category = definition["category"]
    news.published_at = definition["published_at"]


async def seed_demo_data() -> None:
    async with async_session() as session:
        operator_map: dict[str, Operator] = {}

        for operator_definition in OPERATOR_DEFINITIONS:
            operator = await _get_or_create_operator(session, operator_definition)
            operator_map[operator.slug] = operator

        for slug, plans in PLAN_DEFINITIONS.items():
            operator = operator_map[slug]
            for definition in plans:
                await _upsert_plan(session, operator, definition)

        for definition in NEWS_DEFINITIONS:
            await _upsert_news(session, operator_map, definition)

        await session.commit()

    total_plans = sum(len(plans) for plans in PLAN_DEFINITIONS.values())
    print(
        "Demo veri hazir: "
        f"{len(OPERATOR_DEFINITIONS)} operator, "
        f"{total_plans} plan, "
        f"{len(NEWS_DEFINITIONS)} haber."
    )


if __name__ == "__main__":
    asyncio.run(seed_demo_data())
