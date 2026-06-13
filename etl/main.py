import asyncio
import sys
import os
import structlog

from apscheduler.schedulers.asyncio import AsyncIOScheduler

# Add parent directory to path for imports
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from core.config import settings
from core.logging import configure_logging
from scheduler import ETLScheduler
from db.session import close_engine

configure_logging()
logger = structlog.get_logger("etl")

scheduler_instance = ETLScheduler()


async def scraping_job() -> None:
    """Job that runs scraping and standardization."""
    logger.info("scraping_job_started")
    try:
        stats = await scheduler_instance.run_scraping_job()
        logger.info(
            "scraping_job_completed",
            stats=stats
        )
    except Exception as e:
        logger.exception("scraping_job_error", error=str(e))


def heartbeat() -> None:
    logger.info("etl_heartbeat", message="ETL runner is alive", scrape_interval=settings.etl_scrape_interval_minutes)


async def main() -> None:
    scheduler = AsyncIOScheduler()
    
    # Add scraping job at configured interval
    scheduler.add_job(
        scraping_job,
        "interval",
        minutes=settings.etl_scrape_interval_minutes,
        id="scraping_job",
        name="Telecom plans scraping job"
    )
    
    # Add heartbeat job every 6 hours
    scheduler.add_job(
        heartbeat,
        "interval",
        hours=6,
        id="heartbeat",
        name="ETL service heartbeat"
    )
    
    scheduler.start()
    logger.info(
        "etl_started",
        scrape_interval_minutes=settings.etl_scrape_interval_minutes
    )
    
    try:
        await asyncio.Event().wait()
    except KeyboardInterrupt:
        logger.info("etl_interrupted")
    finally:
        scheduler.shutdown()
        await close_engine()
        logger.info("etl_shutdown_complete")


if __name__ == "__main__":
    asyncio.run(main())
