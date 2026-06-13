"""
Plan listeleme için veri kalitesi filtreleme ve değer skoru sıralama servisi.

Uygulanan kurallar (GET /api/v1/plans ?quality_filter=true):

  1. MB → GB normalizasyonu:
     İçe aktarma betiği (import_csv_to_db.py) MB değerlerini zaten GB'a çevirir.
     Bu servis ek güvenlik katmanı olarak data_gb >= 1 000 olan ve adında "MB"
     geçmeyen kayıtları uyarı logu ile işaretler; ancak skoru sıfıra çeker.

  2. Plan adı temizliği (Python regex, case-insensitive):
     Aşağıdaki desenleri içeren planlar yanıttan çıkarılır:
       - tekrarsız  (tek seferlik kampanyalar)
       - aşım / kullandıkça öde  (aşım paketleri)
       - ön ödemeli / prepaid  (ön ödemeli yükleme)
       - baz tarife  (çıplak hat, internet yok)

     Not: "haftalık / günlük" adındaki planların billing_period alanı zaten
     "weekly" / "daily" olarak işaretlenir. Bunlar SQL katmanında filtrelenir
     (bkz. plans.py endpoint).  "Ek Paket" → plan_type="prepaid" → yine SQL.

  3. Değer skoru (value_score):
     score = (data_gb / base_price) * 100
     - Sınırsız veri planları → sabit 999 999 (listenin tepesi)
     - data_gb veya base_price eksik / sıfır → 0

  4. Sonuç sıralama:
     Skor yüksekten düşüğe (descending). Skor eşitliğinde base_price artan.
"""

from __future__ import annotations

import re
import structlog
from typing import Sequence

from decimal import Decimal
from typing import Literal

from sqlalchemy.sql import Select

from app.db.models.plan import Plan
from app.services.plan_category_rules import (
    force_main_tariff_sql_ilike_patterns,
    is_force_main_tariff_plan,
)

logger = structlog.get_logger(__name__)

# ---------------------------------------------------------------------------
# Sabitler
# ---------------------------------------------------------------------------

PlanPriceCategory = Literal["ana_tarife", "ozel_tarife"]

# Fiyat_TL (base_price) eşiği — Ana Tarife: >450, Özel Tarifeler: <=450
PRICE_CATEGORY_THRESHOLD = Decimal("450")

_UNLIMITED_SCORE: float = 999_999.0

# Tarife adında geçtiğinde planı listeden çıkaracak regex desenleri.
_JUNK_NAME_PATTERNS: list[re.Pattern[str]] = [
    re.compile(p, re.IGNORECASE)
    for p in [
        r"\btekrars[iı]z\b",           # tekrarsız, tekrarsiz
        r"\ba[sş][iı]m\b",             # aşım, asim
        r"\bkulland[iı]k[cç]a\b",      # kullandıkça
        r"\b[oö]n\s*[oö]demeli\b",     # ön ödemeli, on odemeli
        r"\bprepaid\b",
        r"\bbaz\s*tarife\b",           # baz tarife
        r"\bhediye\s+paket",           # hediye paket (ek promosyon paketi)
    ]
]

# Plan adında geçmemesine rağmen MB cinsinden saklanmış olabilecek değerleri
# tespit etmek için eşik değeri. Gerçek GB içerik 1 000 GB'ın üstüne çıkması
# son derece nadirdir; bu durumda kayıt veri hatası olarak değerlendirilir.
_MB_LEAK_THRESHOLD_GB: float = 1_000.0


# ---------------------------------------------------------------------------
# Yardımcı fonksiyonlar
# ---------------------------------------------------------------------------

def _effective_data_gb(plan: Plan) -> float | None:
    """
    Planın gerçek GB değerini döner.

    İçe aktarma scripti MB → GB dönüşümünü zaten yapar (val / 1000).
    Yine de data_gb >= 1 000 ise bu değer muhtemelen MB olarak kaydedilmiştir;
    loglayarak 0.0 döner (bu plan sıralama sonuna düşer, filtrelenmez).
    """
    gb = plan.data_gb
    if gb is None:
        return None
    if gb >= _MB_LEAK_THRESHOLD_GB:
        logger.warning(
            "plan_data_gb_suspiciously_large",
            plan_id=str(plan.id),
            plan_name=plan.name,
            data_gb=gb,
            hint="MB olarak kaydedilmiş olabilir; lütfen import_csv_to_db.py ile yeniden içe aktarın.",
        )
        return 0.0
    return gb


def _compute_value_score(plan: Plan) -> float:
    """
    (data_gb / base_price) * 100 formülüyle GB başına değer skoru hesaplar.

    Sınırsız veri planları sabite bağlanır (listenin tepesi garanti edilir).
    """
    if plan.is_unlimited_data:
        return _UNLIMITED_SCORE

    gb = _effective_data_gb(plan)
    price = float(plan.base_price) if plan.base_price else 0.0

    if gb and gb > 0 and price > 0:
        return round((gb / price) * 100, 4)
    return 0.0


def _has_junk_name(name: str) -> bool:
    """Tarife adında çöp anahtar kelime geçiyorsa True döner."""
    return any(p.search(name) for p in _JUNK_NAME_PATTERNS)


def is_superbox_plan(name: str) -> bool:
    """Geriye dönük uyumluluk — bkz. is_force_special_tariff_plan."""
    return is_force_special_tariff_plan(name)


def is_force_special_tariff_plan(name: str) -> bool:
    """
    Superbox / Turbobox (ev interneti) tarifeleri fiyatına bakılmaksızın
    Özel Tarife kategorisindedir.
    """
    n = (name or "").lower()
    return "superbox" in n or "turbobox" in n


def is_blacklisted_plan(name: str, base_price: Decimal | float | None = None) -> bool:
    """
    API ve import'tan tamamen çıkarılacak hatalı/istenmeyen tarifeler.
    - Uzaklar 1 GB @ 3900 TL (yurt dışı roaming, mobil listede anlamsız)
    """
    n = (name or "").strip().lower().replace("ı", "i")
    if n == "uzaklar 1 gb":
        return True
    if base_price is not None and float(base_price) == 3900.0:
        if "uzaklar" in n and "1 gb" in n:
            return True
    return False


def apply_blacklist_filter(stmt: Select) -> Select:
    """Kara listedeki tarifeleri SQL sorgusundan çıkarır."""
    from sqlalchemy import and_, not_, or_

    uzaklar_3900 = and_(
        Plan.name.ilike("%uzaklar%"),
        Plan.base_price == Decimal("3900"),
    )
    return stmt.where(not_(or_(Plan.name.ilike("Uzaklar 1 GB"), uzaklar_3900)))


def apply_price_category_filter(
    stmt: Select,
    category: PlanPriceCategory | None,
) -> Select:
    """
    Fiyat odaklı kategori filtresi (Fiyat_TL = Plan.base_price).

    - ana_tarife  → base_price > 450 ve Superbox/Turbobox değil
                     VEYA force-main Turkcell aileleri (<=450 olsa bile)
    - ozel_tarife → base_price <= 450 VEYA Superbox/Turbobox
                     (force-main aileler hariç)
    """
    from sqlalchemy import and_, not_, or_

    force_special = or_(
        Plan.name.ilike("%superbox%"),
        Plan.name.ilike("%turbobox%"),
    )
    force_main = or_(
        *(
            Plan.name.ilike(pattern)
            for pattern in force_main_tariff_sql_ilike_patterns()
        )
    )

    if category == "ana_tarife":
        return stmt.where(
            and_(
                ~force_special,
                or_(
                    Plan.base_price > PRICE_CATEGORY_THRESHOLD,
                    force_main,
                ),
            )
        )
    if category == "ozel_tarife":
        return stmt.where(
            or_(
                force_special,
                and_(
                    Plan.base_price <= PRICE_CATEGORY_THRESHOLD,
                    not_(force_main),
                ),
            )
        )
    return stmt


def plan_matches_category(plan: Plan, category: PlanPriceCategory) -> bool:
    """Python katmanında kategori doğrulaması (test / ek filtre için)."""
    if is_force_special_tariff_plan(plan.name):
        return category == "ozel_tarife"
    if is_force_main_tariff_plan(plan.name):
        return category == "ana_tarife"
    price = plan.base_price or Decimal("0")
    if category == "ana_tarife":
        return price > PRICE_CATEGORY_THRESHOLD
    return price <= PRICE_CATEGORY_THRESHOLD


# ---------------------------------------------------------------------------
# Ana servis fonksiyonu
# ---------------------------------------------------------------------------

def filter_and_sort_plans(plans: Sequence[Plan]) -> list[Plan]:
    """
    DB'den gelen ham plan listesini temizler ve değer skoruna göre sıralar.

    Adımlar:
      1. Plan adında çöp kelime geçenleri eler.
      2. Her plana değer skoru hesaplar.
      3. Azalan skora (en mantıklı tarife önce), eşitlikte artan fiyata göre sıralar.

    Not:
      billing_period (daily/weekly) ve plan_type (prepaid / Ek Paket) filtreleri
      verimlilik için SQL katmanında uygulanır; bu fonksiyona gelmeden elenir.
    """
    kept: list[Plan] = []
    discarded_count = 0

    for plan in plans:
        if is_blacklisted_plan(plan.name, plan.base_price):
            logger.debug(
                "plan_filtered_blacklist",
                plan_id=str(plan.id),
                plan_name=plan.name,
            )
            discarded_count += 1
            continue
        if _has_junk_name(plan.name):
            logger.debug(
                "plan_filtered_junk_name",
                plan_id=str(plan.id),
                plan_name=plan.name,
            )
            discarded_count += 1
            continue
        kept.append(plan)

    if discarded_count:
        logger.info("plans_quality_filter_applied", discarded=discarded_count, kept=len(kept))

    return sorted(
        kept,
        key=lambda p: (_compute_value_score(p), -float(p.base_price)),
        reverse=True,
    )


def get_value_score(plan: Plan) -> float:
    """Tek plan için değer skorunu döner (endpoint JSON yanıtına eklemek için)."""
    return _compute_value_score(plan)
