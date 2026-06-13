"""
Database session management for ETL service.
"""
import sys
import os
from contextlib import asynccontextmanager
from sqlalchemy.ext.asyncio import AsyncSession, create_async_engine, async_sessionmaker
import structlog

# Add parent directory to path for imports
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from core.config import settings

logger = structlog.get_logger(__name__)

# Create async engine
engine = create_async_engine(
    str(settings.database_url),
    echo=False,
    future=True,
    pool_pre_ping=True,
)

# Create session factory
async_session = async_sessionmaker(
    engine,
    class_=AsyncSession,
    expire_on_commit=False,
)


@asynccontextmanager
async def get_session() -> AsyncSession:
    """Get database session context manager."""
    session = async_session()
    try:
        yield session
    except Exception as e:
        await session.rollback()
        logger.exception("session_error", error=str(e))
        raise
    finally:
        await session.close()


async def close_engine():
    """Close database engine."""
    await engine.dispose()
    logger.info("database_engine_closed")
