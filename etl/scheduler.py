"""
ETL Scheduler - coordinates scraping and data standardization.
"""
import asyncio
import sys
import os
from datetime import datetime, timedelta
from typing import List
import structlog
from sqlalchemy.ext.asyncio import AsyncSession

# Add parent directory to path for imports
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from scrapers.turkcell_scraper import TurkcellScraper
from scrapers.vodafone_scraper import VodafoneScraper
from scrapers.ttnet_scraper import TTNetScraper
from transformers.standardizer import DataStandardizer
from db.session import get_session

logger = structlog.get_logger(__name__)


class ETLScheduler:
    """Orchestrates ETL pipeline for scraping and standardizing telecom data."""
    
    def __init__(self):
        self.scrapers = [
            TurkcellScraper(),
            VodafoneScraper(),
            TTNetScraper(),
        ]
    
    async def run_scraping_job(self) -> dict:
        """
        Run complete scraping and standardization job.
        Returns stats about what was scraped and saved.
        """
        stats = {
            "start_time": datetime.utcnow(),
            "operators": {},
            "total_scraped": 0,
            "total_saved": 0,
            "total_skipped": 0,
            "errors": [],
        }
        
        try:
            logger.info("etl_job_started", operator_count=len(self.scrapers))
            
            # Run all scrapers in parallel
            scrape_tasks = [scraper.run() for scraper in self.scrapers]
            results = await asyncio.gather(*scrape_tasks, return_exceptions=True)
            
            # Process results
            for scraper, result in zip(self.scrapers, results):
                operator_name = scraper.operator_name
                
                if isinstance(result, Exception):
                    logger.error(
                        "etl_scraper_failed",
                        operator=operator_name,
                        error=str(result)
                    )
                    stats["errors"].append({
                        "operator": operator_name,
                        "error": str(result)
                    })
                    stats["operators"][operator_name] = {
                        "scraped": 0,
                        "saved": 0,
                        "skipped": 0,
                        "status": "failed"
                    }
                    continue
                
                plans, error = result
                
                if error:
                    logger.error(
                        "etl_scraper_error",
                        operator=operator_name,
                        error=str(error)
                    )
                    stats["errors"].append({
                        "operator": operator_name,
                        "error": str(error)
                    })
                    stats["operators"][operator_name] = {
                        "scraped": 0,
                        "saved": 0,
                        "skipped": 0,
                        "status": "error"
                    }
                    continue
                
                stats["total_scraped"] += len(plans)
                
                # Standardize and save to database
                try:
                    async with get_session() as session:
                        standardizer = DataStandardizer(session)
                        saved, skipped = await standardizer.standardize_and_save(plans)
                        stats["total_saved"] += saved
                        stats["total_skipped"] += skipped
                        
                        stats["operators"][operator_name] = {
                            "scraped": len(plans),
                            "saved": saved,
                            "skipped": skipped,
                            "status": "completed"
                        }
                        
                        logger.info(
                            "etl_operator_completed",
                            operator=operator_name,
                            scraped=len(plans),
                            saved=saved,
                            skipped=skipped
                        )
                except Exception as e:
                    logger.exception(
                        "etl_standardize_error",
                        operator=operator_name,
                        error=str(e)
                    )
                    stats["errors"].append({
                        "operator": operator_name,
                        "error": f"Standardization error: {str(e)}"
                    })
                    stats["operators"][operator_name] = {
                        "scraped": len(plans),
                        "saved": 0,
                        "skipped": 0,
                        "status": "standardization_failed"
                    }
            
            stats["end_time"] = datetime.utcnow()
            stats["duration_seconds"] = (stats["end_time"] - stats["start_time"]).total_seconds()
            
            logger.info(
                "etl_job_completed",
                total_scraped=stats["total_scraped"],
                total_saved=stats["total_saved"],
                total_skipped=stats["total_skipped"],
                error_count=len(stats["errors"]),
                duration=stats["duration_seconds"]
            )
            
            return stats
            
        except Exception as e:
            logger.exception("etl_job_failed", error=str(e))
            stats["errors"].append({"general": str(e)})
            stats["end_time"] = datetime.utcnow()
            return stats
