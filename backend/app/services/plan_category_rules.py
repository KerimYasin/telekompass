"""
Tarife kategori kuralları — fiyat eşiğinin ötesinde Ana / Özel sınıflandırması.

Özel tarifede (<=450₺) olup Ana Tarife sekmesinde gösterilecek premium Turkcell
aileleri burada tanımlıdır.
"""

from __future__ import annotations

import re
import unicodedata

# plan_data_overrides ile aynı normalizasyon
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


def fold_plan_name(name: str) -> str:
    s = unicodedata.normalize("NFKD", (name or "").casefold())
    s = "".join(c for c in s if not unicodedata.combining(c))
    return s.translate(_TR_ASCII)


# ASCII-folded regex — import / API / test ortak kaynak
FORCE_MAIN_TARIFF_REGEX = [
    re.compile(r"mutlu\s+cocuk"),
    re.compile(r"akilli\s+cocuk\s+saati"),
    re.compile(r"rahat\s+efsane\s+mega"),
    re.compile(r"kazandiran\+"),
    re.compile(r"gnc\+\s*ekstra"),
    re.compile(r"prestij\s+firsat"),
    re.compile(r"rahat\s+ol\b"),
    re.compile(r"rahat\s+diji"),
    re.compile(r"rahat\s+super\s+bol"),
    re.compile(r"^firsat\s+\d+\s*gb\b"),
    re.compile(r"firsat\s+\d+\s*gb\s+(ultra|mega|ekstra|ozel|indirim)"),
    re.compile(r"^firsat\s+\d+\s*gb\s+ozel\b"),
    re.compile(r"5g\s+cepte\b"),
    re.compile(r"(5g\s+)?ilk\s+turkcellim"),
    re.compile(r"\bkacmaz\b"),
    re.compile(r"maksi\s+pro\b"),
    re.compile(r"^emek\s+\d+\s*gb\b"),
    re.compile(r"bol\s+star\b"),
    re.compile(
        r"dolu\s+(yildiz|pro|eko|mega|star|ultra|maksi|super|ekstra)\b"
    ),
    re.compile(r"^dolu\s+\d+\s*gb\b"),
]

_FORCE_MAIN_EXCLUDE = (
    re.compile(r"firsat\s+emektar"),
    re.compile(r"firsat\s+1200"),
)


def is_force_main_tariff_plan(name: str) -> bool:
    """Fiyat <=450 olsa bile Ana Tarife sekmesinde gösterilir."""
    n = fold_plan_name(name)
    if any(p.search(n) for p in _FORCE_MAIN_EXCLUDE):
        return False
    return any(p.search(n) for p in FORCE_MAIN_TARIFF_REGEX)


def force_main_tariff_sql_ilike_patterns() -> tuple[str, ...]:
    """PostgreSQL ILIKE için anahtar ifadeler (Turkish CSV ile uyumlu)."""
    return (
        "%Mutlu Çocuk%",
        "%mutlu çocuk%",
        "%Akıllı Çocuk Saati%",
        "%Rahat Efsane Mega%",
        "%Kazandıran+%",
        "%GNÇ+ Ekstra%",
        "%Prestij Fırsat%",
        "%Rahat Ol%",
        "%Rahat Diji%",
        "%Rahat Süper Bol%",
        "%5G Cepte%",
        "%İlk Turkcellim%",
        "%Kaçmaz%",
        "%Maksi Pro%",
        "%Emek %GB%",
        "%Bol Star%",
        "%Dolu Yıldız%",
        "%Dolu Pro%",
        "%Dolu Eko%",
        "%Dolu Mega%",
        "%Dolu Star%",
        "%Dolu Ultra%",
        "%Dolu Maksi%",
        "%Dolu Süper%",
        "%Dolu Ekstra%",
        "%Dolu %GB%",
        "%Fırsat %GB%",
    )
