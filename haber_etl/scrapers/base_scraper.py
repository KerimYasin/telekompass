"""Base HTTP scraper with retries and politeness delay."""
import time
import random
import logging
import requests
from abc import ABC, abstractmethod

logger = logging.getLogger(__name__)

USER_AGENTS = [
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.6 Safari/605.1.15",
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:122.0) Gecko/20100101 Firefox/122.0",
]


class BaseScraper(ABC):
    def __init__(self, name: str):
        self.name = name
        self.session = requests.Session()

    def _headers(self) -> dict:
        return {
            "User-Agent": random.choice(USER_AGENTS),
            "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
            "Accept-Language": "tr-TR,tr;q=0.9,en-US;q=0.8",
        }

    def make_request(self, url: str, retries: int = 3) -> str | None:
        for attempt in range(retries):
            try:
                time.sleep(random.uniform(1.0, 2.5))
                logger.debug(f"[{self.name}] GET {url[:80]} (attempt {attempt+1}/{retries})")
                resp = self.session.get(url, headers=self._headers(), timeout=15)
                resp.raise_for_status()
                return resp.text

            except requests.exceptions.HTTPError as exc:
                status = exc.response.status_code if exc.response is not None else 0
                logger.warning(f"[{self.name}] HTTP {status} on {url[:80]} — skipping.")
                if status and 400 <= status < 500:
                    return None
                if attempt == retries - 1:
                    return None
                time.sleep(2 ** (attempt + 1))

            except requests.exceptions.RequestException as exc:
                logger.error(f"[{self.name}] Network error: {exc}")
                if attempt == retries - 1:
                    return None
                time.sleep(2 ** (attempt + 1))
        return None

    @abstractmethod
    def scrape_news(self, target_operator: str) -> list[dict]:
        pass
