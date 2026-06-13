"""Configuration for the Haber ETL service."""
from pydantic_settings import BaseSettings, SettingsConfigDict
from pydantic import Field


class HaberETLSettings(BaseSettings):
    model_config = SettingsConfigDict(
        # Önce haber_etl/.env; yoksa proje kökündeki .env (Windows'ta `python main.py` için).
        env_file=(".env", "../.env"),
        env_file_encoding="utf-8",
        extra="ignore",  # tolerate telekompass-specific vars in the shared .env
    )

    # haber-postgres konteyneri içi her zaman :5432. Makineden bağlantıda compose’daki
    # host portunu kullanın (bu projede çoğunlukla localhost:5433).
    haber_database_url: str = Field(
        "postgresql+psycopg2://haber_scraper:password@haber-postgres:5432/HaberProjesiDB",
        env="HABER_DATABASE_URL",
    )
    # Örn. birincil URL haber-postgres içeriyorsa: ...@localhost:5433/... yedek URL.
    haber_database_fallback_url: str | None = Field(
        None,
        env="HABER_DATABASE_FALLBACK_URL",
    )
    haber_scheduler_interval_minutes: int = Field(
        60,
        env="HABER_SCHEDULER_INTERVAL_MINUTES",
    )
    log_level: str = Field("INFO", env="LOG_LEVEL")

    # Scraping parameters
    request_timeout: int = Field(30, env="REQUEST_TIMEOUT")
    max_retries: int = Field(3, env="MAX_RETRIES")

    # AI processing (optional — fallback mode used when absent)
    openai_api_key: str = Field("", env="OPENAI_API_KEY")


settings = HaberETLSettings()
