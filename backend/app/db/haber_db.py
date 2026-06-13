"""
Sync SQLAlchemy connection to HaberProjesiDB (written by the haber-etl service).

The backend reads this DB in read-only fashion via the /api/v1/news endpoints.
Connection URL is injected via HABER_DATABASE_URL env variable so it works
both inside Docker (haber-postgres hostname) and locally (localhost fallback).
"""
from sqlalchemy import create_engine, text
from sqlalchemy.orm import sessionmaker, declarative_base
from sqlalchemy.exc import OperationalError

from app.core.config import settings


def _fallback_url(primary: str) -> str | None:
    """Returns a localhost variant for local development outside Docker."""
    for host in ("localhost", "127.0.0.1"):
        if host in primary:
            return primary.replace(host, "host.docker.internal", 1)
    return None


haber_engine = create_engine(settings.haber_database_url, pool_pre_ping=True)

_fallback = settings.haber_database_fallback_url or _fallback_url(settings.haber_database_url)
haber_fallback_engine = (
    create_engine(_fallback, pool_pre_ping=True)
    if _fallback and _fallback != settings.haber_database_url
    else None
)

HaberBase = declarative_base()

HaberSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=haber_engine)
HaberFallbackSessionLocal = (
    sessionmaker(autocommit=False, autoflush=False, bind=haber_fallback_engine)
    if haber_fallback_engine
    else None
)


def get_haber_db():
    """FastAPI dependency — yields a working DB session with automatic fallback."""
    db = HaberSessionLocal()
    try:
        db.execute(text("SELECT 1"))
        yield db
        return
    except OperationalError:
        db.close()
        if HaberFallbackSessionLocal is None:
            raise

    fallback_db = HaberFallbackSessionLocal()
    try:
        fallback_db.execute(text("SELECT 1"))
        yield fallback_db
    finally:
        fallback_db.close()
