"""
Türk Telekom tarife aileleri için CSV'de eksik kalan kota bilgilerini tamamlar.

Kaynak: operatör tarife profilleri (Yeni Nesil Prime, Lider, Turbobox, vb.)
"""

from __future__ import annotations

import re
import unicodedata
from decimal import Decimal

K_UNLIMITED = 999999

_TR_ASCII = str.maketrans(
    {
        "ç": "c",
        "ğ": "g",
        "ı": "i",
        "ö": "o",
        "ş": "s",
        "ü": "u",
        "â": "a",
        "î": "i",
        "û": "u",
    }
)


def _fold_name(name: str) -> str:
    """Türkçe karakterleri ASCII'ye indirger; regex eşleştirmesi için."""
    s = unicodedata.normalize("NFKD", name.casefold())
    s = "".join(c for c in s if not unicodedata.combining(c))
    return s.translate(_TR_ASCII)


def _price_key(price: Decimal) -> float:
    return float(price)


def _gb_from_tiers(price: float, tiers: list[tuple[float, float]]) -> float:
    """Fiyat kademelerini doğrusal interpolasyonla GB'ye eşler."""
    tiers = sorted(tiers)
    if not tiers:
        return 0.0
    if price <= tiers[0][0]:
        return tiers[0][1]
    if price >= tiers[-1][0]:
        return tiers[-1][1]
    for i in range(len(tiers) - 1):
        p0, g0 = tiers[i]
        p1, g1 = tiers[i + 1]
        if p0 <= price <= p1:
            if p1 == p0:
                return g1
            ratio = (price - p0) / (p1 - p0)
            return round(g0 + ratio * (g1 - g0), 1)
    return tiers[-1][1]


def _prime_voice() -> tuple[int, int]:
    return K_UNLIMITED, K_UNLIMITED


def _lider_voice() -> tuple[int, int]:
    return 3000, 250


def _segment_voice() -> tuple[int, int]:
    """İçişleri / MEB / Enerji — yüksek dakika."""
    return 5000, 500


def _basic_voice() -> tuple[int, int]:
    """Hit / Ezber Bozan — temel iletişim."""
    return 750, 250


def _youth_voice() -> tuple[int, int]:
    return 1500, 250


def _modem_only() -> tuple[int, int]:
    return 0, 0


def _resolve_prime_nesil(price: float) -> tuple[float | None, bool, int, int]:
    gb = _gb_from_tiers(
        price,
        [(850, 40), (950, 55), (1050, 70), (1250, 100), (1550, 150)],
    )
    if price >= 1250:
        return None, True, *_prime_voice()
    return gb, False, *_prime_voice()


def _resolve_prime_netflix(price: float) -> tuple[float | None, bool, int, int]:
    gb = _gb_from_tiers(price, [(600, 40), (720, 55), (840, 70)])
    return gb, False, *_prime_voice()


def _resolve_ailece_prime(price: float) -> tuple[float | None, bool, int, int]:
    gb = _gb_from_tiers(price, [(575, 40), (695, 55), (1080, 80)])
    return gb, False, *_prime_voice()


def _resolve_yeni_prime_variant(name: str, price: float) -> tuple[float | None, bool, int, int]:
    n = _fold_name(name)
    if "sinirsiz" in n:
        return None, True, *_prime_voice()
    if "ozgur" in n:
        return 70.0, False, *_prime_voice()
    if "sosyal" in n:
        return 60.0, False, *_prime_voice()
    return _resolve_prime_nesil(price)


def _resolve_ailece_baslangic(_price: float) -> tuple[float | None, bool, int, int]:
    return 10.0, False, 500, 100


def _resolve_lider(price: float, *, prime: bool) -> tuple[float | None, bool, int, int]:
    if prime:
        tiers = [(620, 60), (750, 70), (860, 80)]
    else:
        tiers = [(230, 60), (270, 65), (310, 70), (400, 75), (490, 80)]
    gb = _gb_from_tiers(price, tiers)
    return gb, False, *_lider_voice()


def _resolve_modem_family(price: float) -> tuple[float | None, bool, int, int]:
    gb = _gb_from_tiers(
        price,
        [(460, 50), (700, 80), (900, 100), (1200, 150), (1600, 200), (2500, 250), (3500, 300)],
    )
    return gb, False, *_modem_only()


def _resolve_selfy(price: float) -> tuple[float | None, bool, int, int]:
    """5+5, 10+10 hediye kurguları — toplam GB."""
    gb = _gb_from_tiers(
        price,
        [(270, 10), (360, 15), (450, 20), (535, 25), (620, 30), (680, 35)],
    )
    return gb, False, *_youth_voice()


def _resolve_segment_10_30(price: float) -> tuple[float | None, bool, int, int]:
    gb = _gb_from_tiers(price, [(180, 10), (300, 20), (530, 30)])
    return gb, False, *_segment_voice()


def _resolve_hit_ezber(price: float) -> tuple[float | None, bool, int, int]:
    gb = _gb_from_tiers(price, [(185, 5), (265, 8), (295, 10), (325, 15)])
    return gb, False, *_basic_voice()


def _needs_quota_fill(
    data_gb: float | None,
    minutes: int | None,
    sms: int,
    is_unlimited_data: bool,
) -> bool:
    gb_missing = not is_unlimited_data and (data_gb is None or data_gb <= 0)
    voice_missing = minutes is None or minutes <= 0
    sms_missing = sms <= 0
    return gb_missing or voice_missing or sms_missing


def apply_tt_plan_data_overrides(
    *,
    operator_name: str,
    plan_name: str,
    price: Decimal,
    data_gb: float | None,
    minutes: int | None,
    sms: int,
    is_unlimited_data: bool,
) -> tuple[float | None, int | None, int, bool]:
    """
    Türk Telekom tarife ailesi adı eşleşiyorsa ve kota eksikse profil değerlerini uygular.
    """
    if operator_name.strip() != "Türk Telekom":
        return data_gb, minutes, sms, is_unlimited_data

    if not _needs_quota_fill(data_gb, minutes, sms, is_unlimited_data):
        return data_gb, minutes, sms, is_unlimited_data

    name = plan_name.strip()
    n = _fold_name(name)
    p = _price_key(price)

    resolved: tuple[float | None, bool, int, int] | None = None

    if re.search(r"yeni\s+nesil\s+prime", n):
        resolved = _resolve_prime_nesil(p)
    elif re.search(r"prime\s+netflix", n):
        resolved = _resolve_prime_netflix(p)
    elif re.search(r"ailece\s+prime\s+dusun", n):
        resolved = _resolve_ailece_prime(p)
    elif re.search(r"ailece\s+baslangic", n):
        resolved = _resolve_ailece_baslangic(p)
    elif re.search(r"yeni\s+prime\s+(sosyal|ozgur|sinirsiz)", n):
        resolved = _resolve_yeni_prime_variant(name, p)
    elif re.search(r"yeni\s+lider\s+prime", n):
        resolved = _resolve_lider(p, prime=True)
    elif re.search(r"yeni\s+lider\s+tarif", n):
        resolved = _resolve_lider(p, prime=False)
    elif re.search(r"turbobox|turbo\s*box|5g\s+turbobox", n):
        resolved = _resolve_modem_family(p)
    elif re.search(r"cep\s+magnet|magnet\s+tarif|esnek\s+cep\s+magnet", n):
        resolved = _resolve_modem_family(p)
    elif re.search(r"selfy\s+1art", n):
        resolved = _resolve_selfy(p)
    elif re.search(r"icisleri", n):
        resolved = _resolve_segment_10_30(p)
    elif re.search(r"meb\s+tarif", n):
        resolved = _resolve_segment_10_30(p)
    elif re.search(r"enerji\s+tarif", n):
        resolved = _resolve_segment_10_30(p)
    elif re.search(r"^hit\s+tarifeler$", n):
        resolved = _resolve_hit_ezber(p)
    elif re.search(r"yeni\s+ezber\s+bozan", n):
        resolved = _resolve_hit_ezber(p)
    elif re.search(r"yeni\s+ugurlu\s+tarifeler$", n):
        resolved = _resolve_segment_10_30(p)

    if resolved is None:
        return data_gb, minutes, sms, is_unlimited_data

    new_gb, new_unlimited, new_minutes, new_sms = resolved
    return new_gb, new_minutes, new_sms, new_unlimited
