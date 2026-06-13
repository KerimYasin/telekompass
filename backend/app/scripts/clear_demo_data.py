import asyncio

from sqlalchemy import select

from app.db.base import async_session
from app.db.models.news import News
from app.db.models.operator import Operator
from app.db.models.plan import Plan
from app.db.models.plan_hidden_cost import PlanHiddenCost
from app.scripts.seed_demo_data import DEMO_SOURCE_PREFIX, OPERATOR_DEFINITIONS


async def clear_demo_data() -> None:
    async with async_session() as session:
        news_result = await session.execute(
            select(News).where(News.source_url.like(f"{DEMO_SOURCE_PREFIX}%"))
        )
        for news in news_result.scalars().all():
            await session.delete(news)

        plan_result = await session.execute(
            select(Plan).where(Plan.source_url.like(f"{DEMO_SOURCE_PREFIX}%"))
        )
        demo_plans = plan_result.scalars().all()
        demo_plan_ids = [plan.id for plan in demo_plans]

        if demo_plan_ids:
            hidden_cost_result = await session.execute(
                select(PlanHiddenCost).where(PlanHiddenCost.plan_id.in_(demo_plan_ids))
            )
            for hidden_cost in hidden_cost_result.scalars().all():
                await session.delete(hidden_cost)

        for plan in demo_plans:
            await session.delete(plan)

        operator_slugs = [definition["slug"] for definition in OPERATOR_DEFINITIONS]
        operator_result = await session.execute(
            select(Operator).where(Operator.slug.in_(operator_slugs))
        )
        for operator in operator_result.scalars().all():
            remaining_plan_result = await session.execute(
                select(Plan.id).where(Plan.operator_id == operator.id).limit(1)
            )
            remaining_news_result = await session.execute(
                select(News.id).where(News.operator_id == operator.id).limit(1)
            )
            if (
                remaining_plan_result.scalar_one_or_none() is None
                and remaining_news_result.scalar_one_or_none() is None
            ):
                await session.delete(operator)

        await session.commit()

    print("Demo veriler temizlendi.")


if __name__ == "__main__":
    asyncio.run(clear_demo_data())
