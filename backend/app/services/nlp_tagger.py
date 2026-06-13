"""
NLP Tagger Servisi
------------------
Tarife başlığı ve açıklamasını Regex / Keyword eşleştirmesiyle analiz ederek
hedef kitleyi ve kullanım tercihlerini otomatik etiketler.
"""

import re
from typing import Literal

TargetAudience = Literal[
    "standart",
    "ogrenci",
    "cocuk",
    "emekli",
    "kamu",
    "yurt_disi",
]

UsagePreference = Literal["sosyal", "prime", "ev_internet", "aile"]

_SPECIFIC_AUDIENCES: tuple[TargetAudience, ...] = (
    "cocuk",
    "ogrenci",
    "emekli",
    "kamu",
    "yurt_disi",
)

# Öncelik sırası: daha spesifik segmentler önce kontrol edilir.
_AUDIENCE_PATTERNS: list[tuple[TargetAudience, list[str]]] = [
    (
        "cocuk",
        [
            r"mutlu\s+[çc]ocuk",
            r"ak[ıi]ll[ıi]\s+[çc]ocuk\s+saati",
            r"[çc]ocuk\s+saati",
            r"\b[çc]ocuk\b",
        ],
    ),
    (
        "ogrenci",
        [
            r"\bgen[cç]\b",
            r"\bgenc\b",
            r"\bgen[cç]\+\b",
            r"\bfreezone\b",
            r"\bfree\s*zone\b",
            r"\b[öo]grenci\b",
            r"\b[öo]ğrenci\b",
            r"\b[üu]niversiteli\b",
            r"\bstudent\b",
            r"\byouth\b",
            r"5g\s+cepte",
            r"(5g\s+)?[iı]lk\s+hatt",
            r"(5g\s+)?[iı]lk\s+turkcell",
            r"5g\s+gen[cç]",
            r"kazand[ıi]ran\+",
        ],
    ),
    (
        "emekli",
        [
            r"emektar",
            r"\bemek\b",
            r"alt[ıi]n\s+ya[şs]",
            r"\b65\+",
        ],
    ),
    (
        "kamu",
        [
            r"\bmeb\b",
            r"\bkamu\b",
            r"[çc]al[ıi][şs]an\s+yak",
            r"el[cç]i\s+yak",
            r"bas[ıi]n\s+star",
            r"i[cç]i[sş]leri",
        ],
    ),
    (
        "yurt_disi",
        [
            r"yurt\s*d[ıi][şs]",
            r"\bglobal\b",
            r"\bturist\b",
            r"avrupa\s+gezgin",
            r"alo\s+avrupa",
            r"ekonomik\s+avrupa",
            r"\bsuudi\b",
            r"avantaj\s+turist",
        ],
    ),
]

_USAGE_PATTERNS: dict[UsagePreference, list[str]] = {
    "sosyal": [
        r"\bsosyal\b",
        r"e[gğ]lence",
        r"\btiktok\b",
        r"sinirsiz\s+sosyal",
        r"sınırsız\s+sosyal",
    ],
    "prime": [
        r"\bprime\b",
        r"\bnetflix\b",
    ],
    "ev_internet": [
        r"turbobox",
        r"superbox",
        r"\bmagnet\b",
        r"\bmodem",
        r"cep\s+magnet",
    ],
    "aile": [
        r"\bselfy\b",
        r"\baile",
        r"1art[ıi]1",
        r"ailece",
    ],
}

_COMPILED_AUDIENCE: list[tuple[TargetAudience, list[re.Pattern[str]]]] = [
    (aud, [re.compile(p, re.IGNORECASE) for p in patterns])
    for aud, patterns in _AUDIENCE_PATTERNS
]

_COMPILED_USAGE: dict[UsagePreference, list[re.Pattern[str]]] = {
    pref: [re.compile(p, re.IGNORECASE) for p in patterns]
    for pref, patterns in _USAGE_PATTERNS.items()
}


def _fold_text(title: str, description: str = "") -> str:
    return f"{title} {description}".strip()


def plan_matches_audience(title: str, audience: TargetAudience, description: str = "") -> bool:
    """Tarife adı verilen hedef kitle segmentine uyuyor mu?"""
    if audience == "standart":
        return True
    text = _fold_text(title, description)
    for aud, patterns in _COMPILED_AUDIENCE:
        if aud == audience:
            return any(p.search(text) for p in patterns)
    return False


def plan_matches_usage_preference(
    title: str,
    preference: UsagePreference,
    description: str = "",
) -> bool:
    """Tarife adı verilen kullanım tercihine uyuyor mu?"""
    text = _fold_text(title, description)
    patterns = _COMPILED_USAGE.get(preference, [])
    return any(p.search(text) for p in patterns)


def tag_target_audience(title: str, description: str = "") -> TargetAudience:
    """
    Tarife başlığı ve açıklamasına bakarak hedef kitleyi döndürür.
    Eşleşme yoksa 'standart'.
    """
    text = _fold_text(title, description)
    for audience, patterns in _COMPILED_AUDIENCE:
        if any(p.search(text) for p in patterns):
            return audience
    return "standart"


def tag_plan_batch(plans: list[dict]) -> list[dict]:
    """Birden fazla tarife kaydını toplu olarak etiketler."""
    result = []
    for plan in plans:
        tagged = dict(plan)
        tagged["target_audience"] = tag_target_audience(
            title=plan.get("name", ""),
            description=plan.get("description", ""),
        )
        result.append(tagged)
    return result
