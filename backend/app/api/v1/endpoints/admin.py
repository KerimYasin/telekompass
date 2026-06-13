"""
Admin yardımcı endpoint'leri — yalnızca geliştirme ortamında kullanılır.

POST /api/v1/admin/fix-plan-data
  Veritabanındaki planlarda data_gb ve is_unlimited_data alanlarını
  tarife adından PostgreSQL regex ile otomatik düzeltir.
"""

from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import text

from app.core.dependencies import get_db

router = APIRouter(prefix="/admin", tags=["admin"])


@router.post("/fix-plan-data", summary="Tarife data_gb alanlarını isimden otomatik düzelt")
async def fix_plan_data(session: AsyncSession = Depends(get_db)):
    """
    Veritabanındaki `data_gb` değeri NULL olan veya 0 olan planları,
    plan ismine gömülü GB/MB bilgisinden PostgreSQL regex ile günceller.

    Sınırsız internet içeren plan adları `is_unlimited_data = TRUE` olarak işaretlenir.

    Bir kez çalıştırılması yeterlidir.
    """

    # 1) data_gb'yi isimden çıkar — "8 GB", "20GB", "1.5 GB" gibi desenleri yakalar
    fix_data_gb = text("""
        UPDATE plans
        SET data_gb = CASE
            WHEN name ~* '(\\d+(?:\\.\\d+)?)\\s*GB'
                THEN (regexp_match(name, '(\\d+(?:\\.\\d+)?)\\s*[Gg][Bb]'))[1]::float
            WHEN name ~* '(\\d+(?:\\.\\d+)?)\\s*MB'
                THEN (regexp_match(name, '(\\d+(?:\\.\\d+)?)\\s*[Mm][Bb]'))[1]::float / 1024.0
            ELSE data_gb
        END
        WHERE (data_gb IS NULL OR data_gb = 0)
          AND NOT is_unlimited_data
          AND (name ~* '\\d+\\s*[GgMm][Bb]')
        RETURNING id
    """)

    # 2) Sınırsız internet içeren planları işaretle
    fix_unlimited = text("""
        UPDATE plans
        SET is_unlimited_data = TRUE,
            data_gb           = NULL
        WHERE (
            name ~* 'sınırsız|sinirsiz|limitsiz|unlimited|snrsz'
            OR name ~* 'sınırsız internet'
        )
        AND is_unlimited_data = FALSE
        RETURNING id
    """)

    # 3) minutes: isimde "X DK" veya "X DAKİKA" gibi kalıp varsa çıkar
    # (?:...) yerine düz grup kullan — SQLAlchemy text() içinde ':' bind param sayılır
    fix_minutes = text("""
        UPDATE plans
        SET minutes = (regexp_match(name, '(\\d+)\\s*dk', 'i'))[1]::int
        WHERE minutes IS NULL
          AND name ~* '\\d+\\s*dk'
        RETURNING id
    """)

    r1 = await session.execute(fix_data_gb)
    updated_data_gb = len(r1.fetchall())

    r2 = await session.execute(fix_unlimited)
    updated_unlimited = len(r2.fetchall())

    r3 = await session.execute(fix_minutes)
    updated_minutes = len(r3.fetchall())

    await session.commit()

    return {
        "status": "ok",
        "updated_data_gb": updated_data_gb,
        "updated_unlimited": updated_unlimited,
        "updated_minutes": updated_minutes,
        "message": (
            f"{updated_data_gb} planın data_gb'si güncellendi, "
            f"{updated_unlimited} plan sınırsız olarak işaretlendi, "
            f"{updated_minutes} planın dakika bilgisi güncellendi."
        ),
    }
