"""
Vodafone operator scraper.
"""
import sys
import os
from typing import List, Dict
from bs4 import BeautifulSoup
import structlog
from datetime import datetime, timedelta

# Add parent directory to path for imports
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from scrapers.base_scraper import BaseScraper
from schemas.tarife_schema import TarifSchema, PlanType

logger = structlog.get_logger(__name__)


class VodafoneScraper(BaseScraper):
    """Scraper for Vodafone Turkey telecom plans."""
    
    def __init__(self):
        super().__init__(operator_name="vodafone")
        self.base_url = "https://www.vodafone.com.tr"
        self.plans_url = f"{self.base_url}/portal/personal/packages"

    async def scrape(self) -> List[TarifSchema]:
        """Scrape Vodafone plans."""
        try:
            logger.info("vodafone_scrape_demo_mode")
            plans_data = await self.parse_plans("")
            
            # Convert to TarifSchema
            tarifs: List[TarifSchema] = []
            for plan in plans_data:
                try:
                    tarif = TarifSchema(
                        operator_slug="vodafone",
                        name=plan.get("name", ""),
                        plan_type=plan.get("type", "postpaid"),
                        data_gb=plan.get("data_gb", 0),
                        minutes=plan.get("minutes", 0),
                        sms=plan.get("sms", 0),
                        base_price=plan.get("price", 0),
                        first_month_discount=plan.get("discount", None),
                        contract_months=plan.get("contract", None),
                        valid_until=datetime.utcnow() + timedelta(days=365),
                        benefits=plan.get("benefits", []),
                        source_url=self.plans_url,
                    )
                    tarifs.append(tarif)
                    logger.debug("vodafone_plan_parsed", plan_name=plan["name"])
                except Exception as e:
                    logger.warning("vodafone_plan_parse_error", plan=plan, error=str(e))
                    continue
            
            return tarifs
        except Exception as e:
            logger.exception("vodafone_scrape_error", error=str(e))
            raise

    async def parse_plans(self, html: str) -> List[Dict]:
        """Parse Vodafone HTML and extract plan data."""
        # Mock data for demonstration
        mock_plans = [
            {
                "name": "Vodafone Red 25 GB",
                "type": "postpaid",
                "data_gb": 25,
                "minutes": 300,
                "sms": 300,
                "price": 199.99,
                "discount": 40.0,
                "contract": 24,
                "benefits": ["Tüm ağlara sınırsız gece arası", "50 DK ülke dışı"],
            },
            {
                "name": "Vodafone Red 40 GB",
                "type": "postpaid",
                "data_gb": 40,
                "minutes": 600,
                "sms": 600,
                "price": 299.99,
                "discount": None,
                "contract": 24,
                "benefits": ["Tüm ağlara sınırsız gece arası", "200 DK ülke dışı", "Disney+ Premium"],
            },
            {
                "name": "Vodafone Red 80 GB Pro",
                "type": "postpaid",
                "data_gb": 80,
                "minutes": 0,  # unlimited
                "sms": 0,  # unlimited
                "price": 399.99,
                "discount": None,
                "contract": 24,
                "benefits": ["Sınırsız konuşma ve SMS", "Disney+ + Hulu Premium", "5G erişimi"],
            },
        ]
        
        logger.info("vodafone_plans_extracted", count=len(mock_plans))
        return mock_plans
