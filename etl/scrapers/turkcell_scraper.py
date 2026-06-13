"""
Türkçell operator scraper.
Note: Türkçell website structure may change. This is a demonstration scraper.
"""
import asyncio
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


class TurkcellScraper(BaseScraper):
    """Scraper for Türkçell telecom plans."""
    
    def __init__(self):
        super().__init__(operator_name="turkcell")
        self.base_url = "https://www.turkcell.com.tr"
        self.plans_url = f"{self.base_url}/tr/bireysel/paketler"

    async def scrape(self) -> List[TarifSchema]:
        """Scrape Türkçell plans."""
        try:
            # In a real scenario, you would fetch from the actual website
            # html = await self.fetch(self.plans_url)
            # plans_data = await self.parse_plans(html)
            
            # For demonstration, we'll return mock data
            logger.info("turkcell_scrape_demo_mode")
            plans_data = await self.parse_plans("")
            
            # Convert to TarifSchema
            tarifs: List[TarifSchema] = []
            for plan in plans_data:
                try:
                    tarif = TarifSchema(
                        operator_slug="turkcell",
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
                    logger.debug("turkcell_plan_parsed", plan_name=plan["name"])
                except Exception as e:
                    logger.warning("turkcell_plan_parse_error", plan=plan, error=str(e))
                    continue
            
            return tarifs
        except Exception as e:
            logger.exception("turkcell_scrape_error", error=str(e))
            raise

    async def parse_plans(self, html: str) -> List[Dict]:
        """Parse Türkçell HTML and extract plan data."""
        # In real implementation, parse actual HTML
        # soup = BeautifulSoup(html, "lxml")
        # Extract plans from DOM...
        
        # Mock data for demonstration
        mock_plans = [
            {
                "name": "Türkçell 30 GB Paketi",
                "type": "postpaid",
                "data_gb": 30,
                "minutes": 500,
                "sms": 500,
                "price": 249.99,
                "discount": 50.0,
                "contract": 24,
                "benefits": ["Türkçell-Türkçell arası sınırsız", "500 DK ülke dışı"],
            },
            {
                "name": "Türkçell 50 GB Super Paketi",
                "type": "postpaid",
                "data_gb": 50,
                "minutes": 1000,
                "sms": 1000,
                "price": 349.99,
                "discount": None,
                "contract": 24,
                "benefits": ["Türkçell-Türkçell sınırsız", "1000 DK ülke dışı", "Spotify Premium"],
            },
            {
                "name": "Türkçell 100 GB Ultra Paketi",
                "type": "postpaid",
                "data_gb": 100,
                "minutes": 0,  # unlimited
                "sms": 0,  # unlimited
                "price": 449.99,
                "discount": None,
                "contract": 24,
                "benefits": ["Sınırsız konuşma ve SMS", "Spotify + YouTube Premium", "Game Pass Ultimate"],
            },
        ]
        
        logger.info("turkcell_plans_extracted", count=len(mock_plans))
        return mock_plans
