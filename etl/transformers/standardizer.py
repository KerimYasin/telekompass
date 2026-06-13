"""
Data transformer/standardizer for converting raw scraped data into database models.
"""
import sys
import os
from typing import List, Optional
from datetime import datetime, timedelta
import structlog
from uuid import uuid4
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select

# Add parent directory to path for imports
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from schemas.tarife_schema import TarifSchema

logger = structlog.get_logger(__name__)


class DataStandardizer:
    """Transform standardized tariff schemas into database models."""
    
    def __init__(self, db_session: AsyncSession):
        self.session = db_session
    
    async def standardize_and_save(self, tarifs: List[TarifSchema]) -> tuple[int, int]:
        """
        Standardize tariffs and save to database.
        Returns: (saved_count, skipped_count)
        """
        saved_count = 0
        skipped_count = 0
        
        try:
            from app.db.models.operator import Operator
            from app.db.models.plan import Plan
            from app.db.models.plan_hidden_cost import PlanHiddenCost
            
            for tarif in tarifs:
                try:
                    # Get or create operator
                    operator = await self._get_or_create_operator(tarif.operator_slug)
                    if not operator:
                        logger.warning(
                            "standardizer_operator_not_found",
                            operator_slug=tarif.operator_slug
                        )
                        skipped_count += 1
                        continue
                    
                    # Check if plan already exists
                    existing_plan = await self._find_existing_plan(
                        operator.id,
                        tarif.name
                    )
                    
                    if existing_plan:
                        logger.debug(
                            "standardizer_plan_exists",
                            operator=tarif.operator_slug,
                            plan_name=tarif.name
                        )
                        skipped_count += 1
                        continue
                    
                    # Create new plan
                    plan = Plan(
                        operator_id=operator.id,
                        name=tarif.name,
                        type=tarif.plan_type,
                        data_gb=tarif.data_gb,
                        minutes=tarif.minutes,
                        sms=tarif.sms,
                        base_price=tarif.base_price,
                        first_month_discount=tarif.first_month_discount,
                        contract_months=tarif.contract_months,
                        valid_until=tarif.valid_until,
                    )
                    self.session.add(plan)
                    
                    # Flush to get the plan ID for hidden costs
                    await self.session.flush()
                    
                    # Add hidden costs if any
                    for hidden_cost in tarif.hidden_costs:
                        cost = PlanHiddenCost(
                            plan_id=plan.id,
                            cost_type=hidden_cost.cost_type,
                            amount=hidden_cost.amount,
                            applies_when=hidden_cost.applies_when,
                        )
                        self.session.add(cost)
                    
                    logger.debug(
                        "standardizer_plan_created",
                        operator=tarif.operator_slug,
                        plan_name=tarif.name,
                        data_gb=tarif.data_gb,
                        price=tarif.base_price
                    )
                    saved_count += 1
                    
                except Exception as e:
                    logger.warning(
                        "standardizer_plan_error",
                        operator=tarif.operator_slug,
                        plan=tarif.name,
                        error=str(e)
                    )
                    skipped_count += 1
                    continue
            
            # Commit all changes
            await self.session.commit()
            logger.info(
                "standardizer_completed",
                saved=saved_count,
                skipped=skipped_count
            )
            
        except Exception as e:
            logger.exception("standardizer_error", error=str(e))
            await self.session.rollback()
            raise
        
        return saved_count, skipped_count
    
    async def _get_or_create_operator(self, operator_slug: str):
        """Get existing operator or create new one."""
        try:
            from app.db.models.operator import Operator
            
            stmt = select(Operator).where(Operator.slug == operator_slug)
            result = await self.session.execute(stmt)
            operator = result.scalar_one_or_none()
            
            if operator:
                return operator
            
            # Create new operator
            operator_names = {
                "turkcell": "Türkçell",
                "vodafone": "Vodafone",
                "ttnet": "TTNet (Türk Telekomu)",
            }
            
            operator = Operator(
                slug=operator_slug,
                name=operator_names.get(operator_slug, operator_slug),
                is_active=True,
            )
            self.session.add(operator)
            await self.session.flush()
            
            logger.info("standardizer_operator_created", operator=operator_slug)
            return operator
            
        except Exception as e:
            logger.exception("standardizer_operator_error", error=str(e))
            return None
    
    async def _find_existing_plan(self, operator_id, plan_name: str) -> Optional[object]:
        """Check if plan already exists for this operator."""
        try:
            from app.db.models.plan import Plan
            
            stmt = select(Plan).where(
                (Plan.operator_id == operator_id) & (Plan.name == plan_name)
            )
            result = await self.session.execute(stmt)
            return result.scalar_one_or_none()
        except Exception as e:
            logger.warning("standardizer_check_error", error=str(e))
            return None
