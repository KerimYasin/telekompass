from pydantic_settings import BaseSettings, SettingsConfigDict
from pydantic import Field


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8")

    environment: str = Field("development", env="ENVIRONMENT")

    postgres_user: str = Field(..., env="POSTGRES_USER")
    postgres_password: str = Field(..., env="POSTGRES_PASSWORD")
    postgres_db: str = Field(..., env="POSTGRES_DB")
    postgres_host: str = Field("postgres", env="POSTGRES_HOST")
    postgres_port: int = Field(5432, env="POSTGRES_PORT")

    redis_host: str = Field("redis", env="REDIS_HOST")
    redis_port: int = Field(6379, env="REDIS_PORT")
    redis_db: int = Field(0, env="REDIS_DB")
    redis_cache_db: int = Field(1, env="REDIS_CACHE_DB")

    jwt_secret_key: str = Field(..., env="JWT_SECRET_KEY")
    access_token_expire_minutes: int = Field(15, env="ACCESS_TOKEN_EXPIRE_MINUTES")
    refresh_token_expire_days: int = Field(7, env="REFRESH_TOKEN_EXPIRE_DAYS")

    google_client_id: str | None = Field(None, env="GOOGLE_CLIENT_ID")
    apple_client_id: str | None = Field(None, env="APPLE_CLIENT_ID")

    log_level: str = Field("INFO", env="LOG_LEVEL")

    @property
    def database_url(self) -> str:
        return (
            f"postgresql+asyncpg://{self.postgres_user}:"
            f"{self.postgres_password}@{self.postgres_host}:"
            f"{self.postgres_port}/{self.postgres_db}"
        )

    @property
    def redis_dsn(self) -> str:
        return f"redis://{self.redis_host}:{self.redis_port}/{self.redis_db}"

    @property
    def redis_cache_dsn(self) -> str:
        return f"redis://{self.redis_host}:{self.redis_port}/{self.redis_cache_db}"

    # HaberProjesiDB — ETL’in yazdığı ayrı Postgres. Konteyner içi: haber-postgres:5432.
    # Host makineden (yerel backend): docker-compose.yml’deki host eşlemesi, örn. localhost:5433.
    haber_database_url: str = Field(
        "postgresql+psycopg2://haber_scraper:change_me@localhost:5433/HaberProjesiDB",
        env="HABER_DATABASE_URL",
    )
    # Docker içi hostname içeren URL kullanılıyorsa yerel geliştirme için localhost:5433 yedeği.
    haber_database_fallback_url: str | None = Field(
        None,
        env="HABER_DATABASE_FALLBACK_URL",
    )

settings = Settings()
