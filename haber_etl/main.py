"""
Haber ETL entry point.

Runs a scheduled RSS scraping pipeline that writes telecom news into HaberProjesiDB.
No API server — Telekompass backend reads from this DB via /api/v1/news.
"""
import sys
import os
import time
import structlog
from apscheduler.schedulers.background import BackgroundScheduler

# Allow `haber_etl.*` imports when running as `python main.py` from /haber_etl dir
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from haber_etl.config import settings
from haber_etl.database.connection import HaberDatabaseManager
from haber_etl.scrapers.rss_aggregator import RssAggregator

import logging
logging.basicConfig(
    level=getattr(logging, settings.log_level.upper(), logging.INFO),
    format="%(asctime)s %(levelname)s %(name)s — %(message)s",
)

logger = structlog.get_logger("haber_etl")

TARGET_OPERATORS = ["Turkcell", "Vodafone", "Türk Telekom"]

db = HaberDatabaseManager()


def _save_articles(articles: list[dict], label: str) -> int:
    inserted = 0
    for article in articles:
        if db.check_url_exists(article["kaynak_link"]):
            continue
        if db.save_article(
            operator_name=article["operator_adi"],
            title=article["haber_basligi"],
            summary=article["ozet_metin"],
            url=article["kaynak_link"],
            orijinal_dil=article.get("orijinal_dil", "tr"),
            kategori=article.get("kategori", "Genel"),
            global_kaynak=article.get("global_kaynak", False),
            haber_basligi_tr=article.get("haber_basligi_tr"),
            gorsel_url=article.get("gorsel_url"),
            ozet_ai=article.get("ozet_ai", False),
        ):
            inserted += 1
    logger.info("etl_batch_done", label=label, inserted=inserted, found=len(articles))
    return inserted


def run_etl_pipeline() -> None:
    logger.info("etl_pipeline_started")
    scraper = RssAggregator()

    # Türk operatör haberleri
    for operator in TARGET_OPERATORS:
        try:
            articles = scraper.scrape_news(operator)
            _save_articles(articles, label=operator)
        except Exception as exc:
            logger.exception("operator_etl_error", operator=operator, error=str(exc))

    # Global telecom & teknoloji haberleri
    try:
        global_articles = scraper.scrape_global()
        _save_articles(global_articles, label="global")
    except Exception as exc:
        logger.exception("global_etl_error", error=str(exc))

    logger.info("etl_pipeline_completed")


def main() -> None:
    db.create_tables()

    interval = settings.haber_scheduler_interval_minutes
    scheduler = BackgroundScheduler()
    scheduler.add_job(run_etl_pipeline, "interval", minutes=interval, id="haber_etl_job")
    scheduler.start()

    logger.info("haber_etl_scheduler_started", interval_minutes=interval)

    # Run immediately on startup
    run_etl_pipeline()

    try:
        while True:
            time.sleep(5)
    except (KeyboardInterrupt, SystemExit):
        scheduler.shutdown()
        logger.info("haber_etl_shutdown")


if __name__ == "__main__":
    main()
