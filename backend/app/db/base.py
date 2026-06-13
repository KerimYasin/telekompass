from sqlalchemy.ext.asyncio import AsyncSession, create_async_engine, async_sessionmaker
from sqlalchemy.orm import declarative_base

from app.core.config import settings

Base = declarative_base()

engine = create_async_engine(
    settings.database_url,
    echo=False,
    future=True,
    pool_pre_ping=True,
)

async_session = async_sessionmaker(
    bind=engine,
    expire_on_commit=False,
    class_=AsyncSession,
)

# Import models to register them with Base
from app.db.models.operator import Operator  # noqa: E402, F401
from app.db.models.plan import Plan  # noqa: E402, F401
from app.db.models.plan_hidden_cost import PlanHiddenCost  # noqa: E402, F401
from app.db.models.tariff_price import TariffPrice  # noqa: E402, F401
from app.db.models.raw_scrape_data import RawScrapeData  # noqa: E402, F401
from app.db.models.scrape_log import ScrapeLog  # noqa: E402, F401
from app.db.models.news import News  # noqa: E402, F401
from app.db.models.user import User  # noqa: E402, F401

