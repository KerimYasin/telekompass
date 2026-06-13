import asyncio
import os
import sys
from datetime import UTC, datetime, timedelta
from decimal import Decimal
from typing import Dict

import structlog
from sqlalchemy import select

# Add parent directory to path for imports
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, "/backend")  # Backend mounted at /backend in container

from app.db.base import async_session
from app.db.models.operator import Operator
from app.db.models.plan import Plan
from scrapers.csv_scraper import CsvScraper
from schemas.tarife_schema import TarifSchema

logger = structlog.get_logger(__name__)


async def _get_or_create_operator(session, slug: str, name: str) -> Operator:
    """Fetches an operator by slug or creates it if it doesn't exist."""
    result = await session.execute(select(Operator).where(Operator.slug == slug))
    operator = result.scalar_one_or_none()

    if operator is None:
        operator = Operator(slug=slug, name=name, logo_url=None, is_active=True)
        session.add(operator)
        await session.flush()
        logger.info("operator_created", slug=slug, name=name)
    else:
        # Ensure operator name is up-to-date
        if operator.name != name:
            operator.name = name
            await session.flush()
            logger.info("operator_updated", slug=slug, old_name=operator.name, new_name=name)
    return operator


async def _upsert_plan(session, operator: Operator, tarif: TarifSchema) -> None:
    """Inserts or updates a plan based on its source_url."""
    result = await session.execute(
        select(Plan).where(Plan.source_url == tarif.source_url)
    )
    plan = result.scalar_one_or_none()

    if plan is None:
        plan = Plan(
            operator_id=operator.id,
            name=tarif.name,
            plan_type=tarif.plan_type.value,
            data_gb=tarif.data_gb,
            is_unlimited_data=tarif.is_unlimited_data,
            minutes=tarif.minutes,
            sms=tarif.sms,
            base_price=Decimal(str(tarif.base_price)),
            first_month_discount=Decimal(str(tarif.first_month_discount or 0)),
            setup_fee=Decimal("0.00"),
            cancellation_fee=Decimal("0.00"),
            contract_months=tarif.contract_months,
            billing_period=tarif.billing_period,
            vat_rate=Decimal("0.20"),
            valid_until=tarif.valid_until,
            source_url=tarif.source_url,
            is_active=True,
        )
        session.add(plan)
        await session.flush()
        logger.info("plan_created", name=plan.name, operator_slug=operator.slug)
    else:
        # Update existing plan
        plan.operator_id = operator.id
        plan.name = tarif.name
        plan.plan_type = tarif.plan_type.value
        plan.data_gb = tarif.data_gb
        plan.is_unlimited_data = tarif.is_unlimited_data
        plan.minutes = tarif.minutes
        plan.sms = tarif.sms
        plan.base_price = Decimal(str(tarif.base_price))
        plan.first_month_discount = Decimal(str(tarif.first_month_discount or 0))
        plan.contract_months = tarif.contract_months
        plan.billing_period = tarif.billing_period
        plan.valid_until = tarif.valid_until
        plan.is_active = True
        await session.flush()
        logger.info("plan_updated", name=plan.name, operator_slug=operator.slug)


async def import_csv_data(csv_filepath: str):
    scraper = CsvScraper(csv_filepath)
    tarifs = await scraper.scrape()

    async with async_session() as session:
        operator_cache: Dict[str, Operator] = {}
        for tarif in tarifs:
            if tarif.operator_slug not in operator_cache:
                # Get operator name from slug map in scraper or define here
                operator_name = next(
                    (name for name, slug in scraper.operator_slug_map.items() if slug == tarif.operator_slug),
                    tarif.operator_slug.replace('-', ' ').title() # Fallback if not in map
                )
                operator_cache[tarif.operator_slug] = await _get_or_create_operator(
                    session, tarif.operator_slug, operator_name
                )
            operator = operator_cache[tarif.operator_slug]
            await _upsert_plan(session, operator, tarif)
        await session.commit()
    logger.info("csv_data_import_complete", total_plans=len(tarifs))


if __name__ == "__main__":
    # Docker içindeki doğru CSV dosya yolu
    CSV_FILE_PATH = "/data/tum_operatorler_tarifeler.csv"
    
    asyncio.run(import_csv_data(CSV_FILE_PATH))