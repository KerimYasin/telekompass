"""Database connection and persistence layer for Haber ETL."""
import structlog
from contextlib import contextmanager

from sqlalchemy import create_engine, text
from sqlalchemy.engine import make_url
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.orm import Session, sessionmaker

from haber_etl.config import settings
from haber_etl.database.models import HaberBase, OperatorHaberleri

logger = structlog.get_logger("haber_etl.database")


def _localhost_variant(url: str) -> str | None:
    """Docker içi hostname'i makine üzerinden erişilebilir localhost ile değiştirir."""
    try:
        u = make_url(url)
        if u.host == "haber-postgres":
            return u.set(host="localhost").render_as_string(hide_password=False)
    except Exception:  # noqa: BLE001
        return None
    return None


def _create_engine_for_url(url: str):
    return create_engine(
        url,
        pool_pre_ping=True,
        pool_recycle=3600,
        echo=False,
    )


def _pick_working_engine():
    """
    Önce HABER_DATABASE_URL, sonra HABER_DATABASE_FALLBACK_URL,
    en son haber-postgres → localhost otomatik denemesi.
    """
    candidates: list[tuple[str, str]] = [
        ("primary", settings.haber_database_url),
    ]
    if settings.haber_database_fallback_url:
        fb = settings.haber_database_fallback_url.strip()
        if fb and fb != settings.haber_database_url:
            candidates.append(("fallback", fb))
    local = _localhost_variant(settings.haber_database_url)
    if local and local not in {c[1] for c in candidates}:
        candidates.append(("localhost_auto", local))

    last_error: str | None = None
    for label, url in candidates:
        eng = _create_engine_for_url(url)
        try:
            with eng.connect() as conn:
                conn.execute(text("SELECT 1"))
            logger.info("haber_db_initialized", source=label, url=url.split("@")[-1])
            return eng
        except Exception as exc:  # noqa: BLE001
            last_error = str(exc)
            logger.warning(
                "haber_db_connect_failed",
                source=label,
                error=last_error,
            )
            eng.dispose()

    raise RuntimeError(
        "Haber veritabanına bağlanılamadı. Docker dışında çalışıyorsanız "
        ".env içinde HABER_DATABASE_FALLBACK_URL ile localhost:5432 kullanın "
        f"(haber-postgres makinede çözülmez). Son hata: {last_error}"
    )

_MIGRATIONS = [
    # ozet_metin varchar uzunluğunu 1000'e çıkar (zaten TEXT/unlimited ise no-op)
    """
    DO $$
    BEGIN
        IF EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_name = 'operator_haberleri'
              AND column_name = 'ozet_metin'
              AND character_maximum_length < 1000
        ) THEN
            ALTER TABLE operator_haberleri ALTER COLUMN ozet_metin TYPE VARCHAR(1000);
        END IF;
    END $$;
    """,
    # orijinal_dil kolonu ekle (yoksa)
    """
    DO $$
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_name = 'operator_haberleri'
              AND column_name = 'orijinal_dil'
        ) THEN
            ALTER TABLE operator_haberleri
                ADD COLUMN orijinal_dil VARCHAR(10) NOT NULL DEFAULT 'tr';
        END IF;
    END $$;
    """,
    # kategori kolonu ekle (yoksa)
    """
    DO $$
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_name = 'operator_haberleri'
              AND column_name = 'kategori'
        ) THEN
            ALTER TABLE operator_haberleri
                ADD COLUMN kategori VARCHAR(100) NOT NULL DEFAULT 'Genel';
        END IF;
    END $$;
    """,
    # global_kaynak boolean kolonu ekle (yoksa)
    """
    DO $$
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_name = 'operator_haberleri'
              AND column_name = 'global_kaynak'
        ) THEN
            ALTER TABLE operator_haberleri
                ADD COLUMN global_kaynak BOOLEAN NOT NULL DEFAULT FALSE;
        END IF;
    END $$;
    """,
    # Türkçe başlık (AI çeviri sonrası) — yoksa ekle
    """
    DO $$
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_name = 'operator_haberleri'
              AND column_name = 'haber_basligi_tr'
        ) THEN
            ALTER TABLE operator_haberleri
                ADD COLUMN haber_basligi_tr VARCHAR(255);
        END IF;
    END $$;
    """,
    # Haber görsel URL (RSS thumbnail / enclosure) — yoksa ekle
    """
    DO $$
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_name = 'operator_haberleri'
              AND column_name = 'gorsel_url'
        ) THEN
            ALTER TABLE operator_haberleri
                ADD COLUMN gorsel_url VARCHAR(2000);
        END IF;
    END $$;
    """,
    # OpenAI ile özet/çeviri kullanıldı mı (yoksa kural tabanlı fallback)
    """
    DO $$
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_name = 'operator_haberleri'
              AND column_name = 'ozet_ai'
        ) THEN
            ALTER TABLE operator_haberleri
                ADD COLUMN ozet_ai BOOLEAN NOT NULL DEFAULT FALSE;
        END IF;
    END $$;
    """,
]


class HaberDatabaseManager:
    """Manages sync SQLAlchemy connection to HaberProjesiDB."""

    def __init__(self):
        self.engine = _pick_working_engine()
        self.SessionLocal = sessionmaker(
            autocommit=False,
            autoflush=False,
            bind=self.engine,
        )

    def create_tables(self) -> None:
        HaberBase.metadata.create_all(bind=self.engine)
        self._run_migrations()
        logger.info("haber_tables_verified")

    def _run_migrations(self) -> None:
        """Idempotent ALTER TABLE migrations — safe to run on every startup."""
        with self.engine.begin() as conn:
            for stmt in _MIGRATIONS:
                try:
                    conn.execute(text(stmt))
                except Exception as exc:  # noqa: BLE001
                    logger.warning("migration_skipped", error=str(exc))
        logger.info("haber_migrations_applied")

    @contextmanager
    def get_session(self) -> Session:
        session = self.SessionLocal()
        try:
            yield session
            session.commit()
        except Exception:
            session.rollback()
            raise
        finally:
            session.close()

    def check_url_exists(self, url: str) -> bool:
        try:
            with self.get_session() as session:
                return (
                    session.query(OperatorHaberleri)
                    .filter(OperatorHaberleri.kaynak_link == url)
                    .first()
                ) is not None
        except Exception as exc:
            logger.error("check_url_error", error=str(exc))
            return False

    def save_article(
        self,
        operator_name: str,
        title: str,
        summary: str,
        url: str,
        orijinal_dil: str = "tr",
        kategori: str = "Genel",
        global_kaynak: bool = False,
        *,
        haber_basligi_tr: str | None = None,
        gorsel_url: str | None = None,
        ozet_ai: bool = False,
    ) -> bool:
        try:
            with self.get_session() as session:
                existing = (
                    session.query(OperatorHaberleri)
                    .filter(OperatorHaberleri.kaynak_link == url)
                    .first()
                )
                if existing:
                    return False
                tr_title = (
                    haber_basligi_tr[:255]
                    if haber_basligi_tr and haber_basligi_tr.strip()
                    else None
                )
                img = gorsel_url[:2000] if gorsel_url and gorsel_url.strip() else None
                session.add(
                    OperatorHaberleri(
                        operator_adi=operator_name,
                        haber_basligi=title[:255],
                        haber_basligi_tr=tr_title,
                        ozet_metin=summary[:1000] if summary else summary,
                        kaynak_link=url,
                        gorsel_url=img,
                        orijinal_dil=orijinal_dil[:10],
                        kategori=kategori[:100],
                        global_kaynak=global_kaynak,
                        ozet_ai=bool(ozet_ai),
                    )
                )
                return True
        except IntegrityError:
            return False
        except SQLAlchemyError as exc:
            logger.error("save_article_db_error", error=str(exc))
            return False
