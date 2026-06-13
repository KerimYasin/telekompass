"""
Base scraper class with common functionality for all telecom operators.
"""
import asyncio
import sys
import os
import httpx
from abc import ABC, abstractmethod
from typing import List, Dict, Optional
from datetime import datetime
import structlog

# Add parent directory to path for imports
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from schemas.tarife_schema import TarifSchema

logger = structlog.get_logger(__name__)


class BaseScraper(ABC):
    """Abstract base class for telecom operator scrapers."""
    
    def __init__(self, operator_name: str, timeout: int = 30):
        self.operator_name = operator_name
        self.timeout = timeout
        self.session: Optional[httpx.AsyncClient] = None
        self.base_url: str = ""
        self.user_agent = (
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
            "AppleWebKit/537.36 (KHTML, like Gecko) "
            "Chrome/91.0.4472.124 Safari/537.36"
        )

    async def __aenter__(self):
        """Context manager entry."""
        self.session = httpx.AsyncClient(
            timeout=self.timeout,
            headers={"User-Agent": self.user_agent},
            follow_redirects=True
        )
        logger.info("scraper_session_started", operator=self.operator_name)
        return self

    async def __aexit__(self, exc_type, exc_val, exc_tb):
        """Context manager exit."""
        if self.session:
            await self.session.aclose()
        logger.info("scraper_session_closed", operator=self.operator_name)

    async def fetch(self, url: str, method: str = "GET", **kwargs) -> str:
        """Fetch HTML content from URL with error handling."""
        if not self.session:
            raise RuntimeError("Session not initialized. Use 'async with' context manager.")
        
        try:
            logger.debug("fetching_url", operator=self.operator_name, url=url)
            response = await self.session.request(method, url, **kwargs)
            response.raise_for_status()
            return response.text
        except httpx.HTTPStatusError as e:
            logger.warning(
                "fetch_http_error",
                operator=self.operator_name,
                url=url,
                status_code=e.response.status_code
            )
            raise
        except (httpx.RequestError, asyncio.TimeoutError) as e:
            logger.warning(
                "fetch_network_error",
                operator=self.operator_name,
                url=url,
                error=str(e)
            )
            raise
        except Exception as e:
            logger.exception(
                "fetch_unexpected_error",
                operator=self.operator_name,
                url=url
            )
            raise

    @abstractmethod
    async def scrape(self) -> List[TarifSchema]:
        """
        Scrape operator's website and return list of plans.
        Must be implemented by subclasses.
        """
        pass

    @abstractmethod
    async def parse_plans(self, html: str) -> List[Dict]:
        """
        Parse HTML and extract plan data.
        Must be implemented by subclasses.
        """
        pass

    def validate_plan_data(self, plan_data: Dict) -> bool:
        """Validate that plan has required fields."""
        required_fields = {"name", "type", "data_gb", "minutes", "sms", "price"}
        return all(field in plan_data for field in required_fields)

    async def run(self) -> tuple[List[TarifSchema], Optional[Exception]]:
        """
        Run the scraper with error handling.
        Returns (list of plans, exception if any)
        """
        try:
            async with self:
                logger.info("starting_scrape", operator=self.operator_name)
                plans = await self.scrape()
                logger.info(
                    "scrape_completed",
                    operator=self.operator_name,
                    plans_found=len(plans)
                )
                return plans, None
        except Exception as e:
            logger.exception(
                "scrape_failed",
                operator=self.operator_name,
                error=str(e)
            )
            return [], e
