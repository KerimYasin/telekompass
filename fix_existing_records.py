"""
fix_existing_records.py
=======================
Mevcut DB kayıtlarındaki iki sorunu düzeltir:

1. HTML etiketleri başlıklarda (haber_basligi, haber_basligi_tr)
   <a href="...">başlık</a>  →  başlık

2. gorsel_url = NULL olan kayıtlar için og:image çekimi
   Her kaynak URL ziyaret edilir, og:image/twitter:image bulunursa güncellenir.

Kullanım (haber_etl container DÜŞÜKken veya dışarıdan):
  cd <proje-kökü>
  python fix_existing_records.py

  # ya da env override ile:
  HABER_DATABASE_URL="postgresql+psycopg2://haber_scraper:ŞİFRE@localhost:5432/HaberProjesiDB" \\
  python fix_existing_records.py
"""
from __future__ import annotations
import os
import re
import sys
import time
import logging

# Proje kökünü path'e ekle (haber_etl modülünü bul)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s — %(message)s",
)
log = logging.getLogger("fix_records")

# ── Ortam ayarla (container dışı localhost fallback) ─────────────────────────
_DB_URL = os.environ.get(
    "HABER_DATABASE_URL",
    "postgresql+psycopg2://haber_scraper:change_me@localhost:5432/HaberProjesiDB",
)
os.environ.setdefault("HABER_DATABASE_URL", _DB_URL)
os.environ.setdefault("HABER_DATABASE_FALLBACK_URL", _DB_URL)


# ── DB bağlantısı ─────────────────────────────────────────────────────────────
from sqlalchemy import create_engine, text

engine = create_engine(_DB_URL, pool_pre_ping=True)

# ── HTML temizleyici ──────────────────────────────────────────────────────────
def _strip_html(text: str | None) -> str:
    if not text:
        return text or ""
    cleaned = re.sub(r"<[^>]+>", "", text)         # <tag> kaldır
    cleaned = re.sub(r"&amp;",  "&",   cleaned)
    cleaned = re.sub(r"&lt;",   "<",   cleaned)
    cleaned = re.sub(r"&gt;",   ">",   cleaned)
    cleaned = re.sub(r"&quot;", '"',   cleaned)
    cleaned = re.sub(r"&#39;",  "'",   cleaned)
    cleaned = re.sub(r"\s+",    " ",   cleaned).strip()
    return cleaned


# ── og:image çekici ───────────────────────────────────────────────────────────
_HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) "
        "Chrome/120.0.0.0 Safari/537.36"
    )
}

_SKIP_DOMAINS = ("news.google.com", "amp.google.com", "google.com/amp")


def _fetch_og_image(url: str, timeout: int = 6) -> str | None:
    if any(d in url for d in _SKIP_DOMAINS):
        return None
    try:
        import requests
        r = requests.get(url, timeout=timeout, headers=_HEADERS)
        if r.status_code != 200:
            return None
        html = r.text

        # Önce trafilatura metadata
        try:
            import trafilatura
            meta = trafilatura.extract_metadata(html, default_url=url)
            if meta and meta.image and meta.image.startswith("http"):
                return meta.image.strip()[:2000]
        except Exception:
            pass

        # BeautifulSoup fallback
        try:
            from bs4 import BeautifulSoup
            soup = BeautifulSoup(html, "html.parser")
            for prop in ("og:image", "twitter:image", "og:image:secure_url"):
                tag = soup.find("meta", property=prop) or soup.find("meta", attrs={"name": prop})
                if tag:
                    c = tag.get("content", "").strip()
                    if c.startswith("http"):
                        return c[:2000]
        except Exception:
            pass

    except Exception as exc:
        log.debug(f"og:image fetch failed [{url[:60]}]: {exc}")
    return None


# ── Ana işlem ─────────────────────────────────────────────────────────────────
def fix_html_titles(batch: int = 500) -> None:
    """Başlıklardaki HTML etiketlerini temizler."""
    log.info("=== Adım 1: HTML başlıkları temizleniyor ===")
    with engine.begin() as conn:
        rows = conn.execute(
            text("""
                SELECT id, haber_basligi, haber_basligi_tr
                FROM operator_haberleri
                WHERE haber_basligi LIKE '%<%' OR haber_basligi LIKE '%&amp;%'
                   OR haber_basligi_tr LIKE '%<%' OR haber_basligi_tr LIKE '%&amp;%'
            """)
        ).fetchall()

    log.info(f"HTML içeren kayıt sayısı: {len(rows)}")
    if not rows:
        log.info("Temizlenecek kayıt yok.")
        return

    fixed = 0
    with engine.begin() as conn:
        for row in rows:
            new_baslik    = _strip_html(row.haber_basligi)
            new_baslik_tr = _strip_html(row.haber_basligi_tr) if row.haber_basligi_tr else None
            if new_baslik != row.haber_basligi or new_baslik_tr != row.haber_basligi_tr:
                conn.execute(
                    text("""
                        UPDATE operator_haberleri
                        SET haber_basligi = :b, haber_basligi_tr = :btr
                        WHERE id = :id
                    """),
                    {"b": new_baslik[:255], "btr": new_baslik_tr, "id": row.id},
                )
                fixed += 1

    log.info(f"HTML temizlendi: {fixed} kayıt güncellendi.")


def fix_missing_images(limit: int = 200, delay: float = 0.5) -> None:
    """gorsel_url = NULL olan kayıtlar için og:image çeker."""
    log.info("=== Adım 2: Eksik görseller tamamlanıyor ===")
    with engine.begin() as conn:
        rows = conn.execute(
            text("""
                SELECT id, kaynak_link FROM operator_haberleri
                WHERE gorsel_url IS NULL OR gorsel_url = ''
                ORDER BY yayin_tarihi DESC
                LIMIT :lim
            """),
            {"lim": limit},
        ).fetchall()

    log.info(f"gorsel_url eksik: {len(rows)} kayıt (limit={limit})")
    if not rows:
        log.info("Eksik görsel yok.")
        return

    updated = 0
    for i, row in enumerate(rows, 1):
        img = _fetch_og_image(row.kaynak_link)
        if img:
            with engine.begin() as conn:
                conn.execute(
                    text("UPDATE operator_haberleri SET gorsel_url=:img WHERE id=:id"),
                    {"img": img, "id": row.id},
                )
            updated += 1
            log.info(f"  [{i}/{len(rows)}] ✓ id={row.id} → {img[:60]}")
        else:
            log.info(f"  [{i}/{len(rows)}] – id={row.id} görsel bulunamadı")
        time.sleep(delay)   # sunucuyu yormamak için

    log.info(f"Görsel eklendi: {updated}/{len(rows)} kayıt.")


if __name__ == "__main__":
    log.info(f"DB: {_DB_URL.split('@')[-1]}")
    try:
        with engine.connect() as c:
            c.execute(text("SELECT 1"))
        log.info("DB bağlantısı başarılı.")
    except Exception as e:
        log.error(f"DB bağlanamadı: {e}")
        sys.exit(1)

    fix_html_titles()
    fix_missing_images(limit=200, delay=0.4)
    log.info("=== Tamamlandı ===")
