"""
News endpoints — reads from HaberProjesiDB (written by haber-etl service).

All responses use the standard envelope:
  { "success": true, "data": {...}, "error": null }

Flutter pagination contract:
  GET /api/v1/news
      ?page=1 &page_size=20
      &operator=Turkcell
      &aktif=true
      &kategori=Altyapı+%265G
      &global_only=true
      &dil=en

  GET /api/v1/news/{id}
  GET /api/v1/news/meta/kategoriler
  GET /api/v1/news/meta/operatorler
  GET /api/v1/news/meta/istatistikler
"""
import math
from fastapi import APIRouter, Depends, Query, HTTPException, Path
from sqlalchemy import func, or_
from sqlalchemy.orm import Session

from app.db.haber_db import get_haber_db
from app.db.models.haber_news import HaberNews

router = APIRouter(prefix="/news", tags=["news"])

# Canonical category list — kept in sync with ai_processor.VALID_CATEGORIES
_VALID_KATEGORILER = [
    "Fiyat & Kampanya",
    "Altyapı & 5G",
    "Global Operatörler",
    "Cihaz & Teknoloji",
    "Regülasyon",
    "Şirket Haberleri",
    "Genel",
]

# Mobil operatör sekmesi: DB'de henüz satır olmasa bile bu isimler her zaman listede kalır.
# - haber_proje ETL → operator_adi "Global"
# - haber_etl (rss_aggregator) → "Global Operatörler" | "5G/Altyapı"
_CANONICAL_OPERATOR_ADLARI: tuple[str, ...] = (
    "Turkcell",
    "Vodafone",
    "Türk Telekom",
    "Global Operatörler",
    "5G/Altyapı",
)

_OPERATOR_ALIASES: dict[str, str] = {
    "Global": "Global Operatörler",
    "T?rk Telekom": "Türk Telekom",
}


def _normalize_operator_name(name: str | None) -> str:
    """Bozuk/legacy operatör adlarını tek kanonik isme indirger."""
    if not name:
        return ""
    cleaned = name.strip()
    return _OPERATOR_ALIASES.get(cleaned, cleaned)


def _normalize_kategori(name: str | None) -> str:
    """Encoding bozuk kategori adlarını kanonik listeye eşler."""
    if not name:
        return ""
    cleaned = name.strip()
    if cleaned in _VALID_KATEGORILER:
        return cleaned
    lower = cleaned.lower()
    if "5g" in lower and "altyap" in lower.replace("?", "i"):
        return "Altyapı & 5G"
    return cleaned


def _merge_operator_filter_list(db_values: set[str]) -> list[str]:
    """Birleşik operatör listesi — alias birleştirme, tekrarsız kanonik sıra."""
    normalized = {_normalize_operator_name(v) for v in db_values if v}
    merged = set(_CANONICAL_OPERATOR_ADLARI) | normalized
    ordered: list[str] = []
    for name in _CANONICAL_OPERATOR_ADLARI:
        if name in merged:
            ordered.append(name)
            merged.discard(name)
    ordered.extend(sorted(merged))
    return ordered


def _merge_kategori_filter_list(db_values: set[str]) -> list[str]:
    """Kategori listesi — kanonik sıra, bozuk encoding tek kayda indirgenir."""
    normalized = {_normalize_kategori(v) for v in db_values if v}
    merged = set(_VALID_KATEGORILER) | normalized
    return [k for k in _VALID_KATEGORILER if k in merged]


def _apply_operator_filter(q, operator: str):
    """Operatör filtresi — legacy 'Global' ve 'T?rk Telekom' kayıtlarını kapsar."""
    canonical = _normalize_operator_name(operator)
    if canonical == "Global Operatörler":
        return q.filter(
            or_(
                HaberNews.operator_adi == "Global",
                HaberNews.operator_adi.ilike("%Global Operatörler%"),
            )
        )
    if canonical == "Türk Telekom":
        return q.filter(
            or_(
                HaberNews.operator_adi.ilike("%Türk Telekom%"),
                HaberNews.operator_adi.ilike("T?rk Telekom"),
            )
        )
    return q.filter(HaberNews.operator_adi.ilike(f"%{canonical}%"))


def _apply_kategori_filter(q, kategori: str):
    """Kategori filtresi — bozuk 'Altyap? & 5G' satırlarını da yakalar."""
    canonical = _normalize_kategori(kategori)
    if canonical == "Altyapı & 5G":
        return q.filter(
            or_(
                HaberNews.kategori == "Altyapı & 5G",
                HaberNews.kategori.like("Altyap% & 5G"),
            )
        )
    return q.filter(HaberNews.kategori == canonical)


def _ok(data) -> dict:
    return {"success": True, "data": data, "error": None}


def _err(msg: str, status: int = 400):
    raise HTTPException(
        status_code=status,
        detail={"success": False, "data": None, "error": msg},
    )


def _serialize(n: HaberNews) -> dict:
    # Görüntülenecek başlık: Türkçe çeviri varsa onu, yoksa orijinali kullan
    display_title = (n.haber_basligi_tr or "").strip() or (n.haber_basligi or "")
    return {
        "id": n.id,
        "operator_name": n.operator_adi,
        "title": display_title,
        "title_original": n.haber_basligi,
        "image_url": n.gorsel_url,
        # İkisi de gönderilir: Flutter modeli ozet_metin'e önce bakar,
        # geriye dönük uyumluluk için summary da eklendi.
        "ozet_metin": n.ozet_metin,
        "summary": n.ozet_metin,
        "source_url": n.kaynak_link,
        "published_at": n.yayin_tarihi.isoformat() if n.yayin_tarihi else None,
        "is_active": n.haber_durumu,
        "orijinal_dil": n.orijinal_dil,
        "kategori": n.kategori,
        "global_kaynak": n.global_kaynak,
        "ozet_ai": bool(getattr(n, "ozet_ai", False)),
    }


# ── List ───────────────────────────────────────────────────────────────────

@router.get(
    "",
    summary="Haberleri listele (sayfalanmış)",
    description=(
        "Flutter için optimize edilmiş sayfalanmış haber listesi. "
        "Tüm yanıtlar `{success, data, error}` zarfına sarılıdır.\n\n"
        "**Filtre parametreleri:**\n"
        "- `operator` — operatör adı (ilike)\n"
        "- `kategori` — tam kategori adı, ör. `Altyapı & 5G`\n"
        "- `global_only` — `true` ise sadece global kaynaklı haberler\n"
        "- `dil` — ISO 639-1 dil kodu, ör. `en`, `tr`\n"
        "- `aktif` — varsayılan `true`"
    ),
)
def list_news(
    page: int = Query(1, ge=1, description="Sayfa numarası (1'den başlar)"),
    page_size: int = Query(20, ge=1, le=50, description="Sayfa başına kayıt (max 50)"),
    operator: str | None = Query(
        None,
        description="Operatör adına göre filtrele: Turkcell | Vodafone | Türk Telekom | 5G/Altyapı | ...",
    ),
    aktif: bool = Query(True, description="Sadece aktif haberleri getir"),
    kategori: str | None = Query(
        None,
        description="Kategori filtresi — tam eşleşme, ör. 'Altyapı & 5G'",
    ),
    global_only: bool = Query(
        False,
        description="true → sadece global kaynaklı haberler (global_kaynak=true)",
    ),
    dil: str | None = Query(
        None,
        min_length=2,
        max_length=10,
        description="Dil kodu filtresi — ISO 639-1, ör. 'en', 'tr'",
    ),
    db: Session = Depends(get_haber_db),
):
    try:
        q = db.query(HaberNews).filter(HaberNews.haber_durumu == aktif)

        if operator:
            q = _apply_operator_filter(q, operator)
        if kategori:
            q = _apply_kategori_filter(q, kategori)
        if global_only:
            q = q.filter(HaberNews.global_kaynak.is_(True))
        if dil:
            q = q.filter(HaberNews.orijinal_dil == dil.lower())

        total: int = q.count()
        total_pages = max(1, math.ceil(total / page_size))

        if page > total_pages and total > 0:
            _err(f"Sayfa {page} mevcut değil. Toplam sayfa: {total_pages}", 404)

        items = (
            q.order_by(HaberNews.yayin_tarihi.desc())
            .offset((page - 1) * page_size)
            .limit(page_size)
            .all()
        )

        return _ok({
            "items": [_serialize(n) for n in items],
            "pagination": {
                "page": page,
                "page_size": page_size,
                "total": total,
                "total_pages": total_pages,
                "has_next": page < total_pages,
                "has_prev": page > 1,
            },
            "filters_applied": {
                "operator": operator,
                "kategori": kategori,
                "global_only": global_only,
                "dil": dil,
                "aktif": aktif,
            },
        })
    except HTTPException:
        raise
    except Exception as exc:
        _err(f"Sunucu hatası: {exc}", 500)


# ── Meta endpoints ─────────────────────────────────────────────────────────
# Tüm /meta/* rotaları /{news_id}'den ÖNCE tanımlanmış olmalı.
# news_id: int olduğu için FastAPI "meta" stringini int'e dönüştüremez ve
# sonraki rotaya geçer — ama bu sıralama kuralına uymak en güvenli yoldur.

@router.get(
    "/meta/kategoriler",
    summary="Mevcut kategoriler",
    description=(
        "Sabit AI kategori listesini döner. "
        "DB'de fiilen kullanılan kategorileri de ekler — her zaman tam liste garantili."
    ),
)
def list_kategoriler(db: Session = Depends(get_haber_db)):
    try:
        db_rows = (
            db.query(HaberNews.kategori)
            .filter(HaberNews.kategori.isnot(None))
            .distinct()
            .order_by(HaberNews.kategori)
            .all()
        )
        db_kategoriler = {r[0] for r in db_rows if r[0]}
        return _ok(_merge_kategori_filter_list(db_kategoriler))
    except Exception as exc:
        _err(f"Sunucu hatası: {exc}", 500)


@router.get(
    "/meta/operatorler",
    summary="Mevcut operatörler",
    description="Veritabanındaki benzersiz operatör isimlerini döner. Flutter filtre ekranı için.",
)
def list_operators(db: Session = Depends(get_haber_db)):
    try:
        rows = (
            db.query(HaberNews.operator_adi)
            .filter(HaberNews.operator_adi.isnot(None))
            .distinct()
            .all()
        )
        db_ops = {r[0] for r in rows if r[0]}
        return _ok(_merge_operator_filter_list(db_ops))
    except Exception as exc:
        _err(f"Sunucu hatası: {exc}", 500)


@router.get(
    "/meta/istatistikler",
    summary="Haber istatistikleri",
    description="Toplam haber sayısı, operatör ve kategori bazlı dağılım.",
)
def get_stats(db: Session = Depends(get_haber_db)):
    try:
        total = db.query(func.count(HaberNews.id)).scalar() or 0

        op_rows = (
            db.query(HaberNews.operator_adi, func.count(HaberNews.id).label("cnt"))
            .filter(HaberNews.operator_adi.isnot(None))
            .group_by(HaberNews.operator_adi)
            .order_by(func.count(HaberNews.id).desc())
            .all()
        )
        kat_rows = (
            db.query(HaberNews.kategori, func.count(HaberNews.id).label("cnt"))
            .filter(HaberNews.kategori.isnot(None))
            .group_by(HaberNews.kategori)
            .order_by(func.count(HaberNews.id).desc())
            .all()
        )
        global_count = (
            db.query(func.count(HaberNews.id))
            .filter(HaberNews.global_kaynak.is_(True))
            .scalar() or 0
        )
        return _ok({
            "toplam_haber": total,
            "global_haber": global_count,
            "yerel_haber": total - global_count,
            "operator_dagilimi": {r.operator_adi: r.cnt for r in op_rows},
            "kategori_dagilimi": {r.kategori: r.cnt for r in kat_rows},
        })
    except Exception as exc:
        _err(f"Sunucu hatası: {exc}", 500)


# ── Detail ─────────────────────────────────────────────────────────────────

@router.get(
    "/{news_id}",
    summary="Haber detayı",
    description="Tekil haber kaydını getirir. Özet (summary) ve kaynak linki içerir.",
)
def get_news(
    news_id: int = Path(..., ge=1, description="Haber ID"),
    db: Session = Depends(get_haber_db),
):
    try:
        haber = db.get(HaberNews, news_id)
        if haber is None:
            _err("Haber bulunamadı", 404)
        return _ok(_serialize(haber))
    except HTTPException:
        raise
    except Exception as exc:
        _err(f"Sunucu hatası: {exc}", 500)
