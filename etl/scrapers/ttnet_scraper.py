"""
TTNet (Türk Telekomu) operator scraper.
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


class TTNetScraper(BaseScraper):
    """Scraper for TTNet (Türk Telekomu) telecom plans."""
    
    def __init__(self):
        super().__init__(operator_name="ttnet")
        self.base_url = "https://www.ttnet.com.tr"
        self.plans_url = f"{self.base_url}/kurumsal/paketler"

    async def scrape(self) -> List[TarifSchema]:
        """Scrape TTNet plans."""
        try:
            logger.info("ttnet_scrape_demo_mode")
            plans_data = await self.parse_plans("")
            
            # Convert to TarifSchema
            tarifs: List[TarifSchema] = []
            for plan in plans_data:
                try:
                    tarif = TarifSchema(
                        operator_slug="ttnet",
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
                    logger.debug("ttnet_plan_parsed", plan_name=plan["name"])
                except Exception as e:
                    logger.warning("ttnet_plan_parse_error", plan=plan, error=str(e))
                    continue
            
            return tarifs
        except Exception as e:
            logger.exception("ttnet_scrape_error", error=str(e))
            raise

    async def parse_plans(self, html: str) -> List[Dict]:
        """Parse TTNet HTML and extract plan data."""
        # Mock data for demonstration
        mock_plans = [
            {
                "name": "TTNet Ekstra 20 GB",
                "type": "postpaid",
                "data_gb": 20,
                "minutes": 200,
                "sms": 200,
                "price": 149.99,
                "discount": 30.0,
                "contract": 12,
                "benefits": ["Ülke içi temassız", "100 DK ülke dışı"],
            },
            {
                "name": "TTNet Ekstra 35 GB",
                "type": "postpaid",
                "data_gb": 35,
                "minutes": 500,
                "sms": 500,
                "price": 249.99,
                "discount": None,
                "contract": 12,
                "benefits": ["Ülke içi temassız", "300 DK ülke dışı", "Puhon aylık bilet"],
            },
            {
                "name": "TTNet Ekstra 60 GB Max",
                "type": "postpaid",
                "data_gb": 60,
                "minutes": 0,  # unlimited
                "sms": 0,  # unlimited
                "price": 329.99,
                "discount": None,
                "contract": 12,
                "benefits": ["Sınırsız konuşma ve SMS", "Puhon + YouTube Premium", "5G teknolojisi"],
            },
        ]
        
        logger.info("ttnet_plans_extracted", count=len(mock_plans))
        return mock_plans
