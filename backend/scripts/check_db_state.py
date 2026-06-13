import asyncio
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from sqlalchemy import text
from sqlalchemy.ext.asyncio import create_async_engine

from app.core.config import settings


async def main() -> None:
    engine = create_async_engine(settings.database_url)
    async with engine.connect() as conn:
        try:
            ver = await conn.execute(text("SELECT version_num FROM alembic_version"))
            row = ver.first()
            print("alembic_version:", row[0] if row else "YOK")
        except Exception as exc:
            print("alembic_version:", f"hata ({exc})")
            await conn.rollback()

        cols = await conn.execute(
            text(
                """
                SELECT column_name FROM information_schema.columns
                WHERE table_name = 'plans'
                  AND column_name IN ('billing_period', 'target_audience', 'description')
                ORDER BY column_name
                """
            )
        )
        print("plans_kolonlari:", [r[0] for r in cols.fetchall()])

        ucols = await conn.execute(
            text(
                """
                SELECT column_name FROM information_schema.columns
                WHERE table_name = 'users'
                ORDER BY column_name
                """
            )
        )
        print("users_kolonlari:", [r[0] for r in ucols.fetchall()])

    await engine.dispose()


if __name__ == "__main__":
    asyncio.run(main())
