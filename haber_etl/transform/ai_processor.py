"""
AI-destekli makale işleme modülü.

Tek API çağrısında üç işlem yapar:
  1. Türkçeye çeviri + özetleme (max 1000 karakter)
  2. Kategori tespiti (sabit listeden seçim)
  3. Orijinal dil tespiti

Öncelik sırası:
  - OPENAI_API_KEY env değişkeni varsa → GPT-4o-mini (çeviri+özet+kategori tek çağrı)
  - Yoksa → langdetect + basit truncate + kural tabanlı kategori (scraper durmasın)
"""
from __future__ import annotations

import json
import os
import re
import time

import structlog

logger = structlog.get_logger("haber_etl.transform.ai_processor")

# ── Sabit kategori listesi ─────────────────────────────────────────────────────
VALID_CATEGORIES = [
    "Fiyat & Kampanya",
    "Altyapı & 5G",
    "Global Operatörler",
    "Cihaz & Teknoloji",
    "Regülasyon",
    "Şirket Haberleri",
    "Genel",
]

_DEFAULT_CATEGORY = "Genel"
_MAX_CHARS = 1000

_TR_NORMALIZE = str.maketrans(
    {"ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ş": "s", "ü": "u", "â": "a", "î": "i", "û": "u"}
)

# Telekom dışı konular — yanlış kategoriye düşmesin
_OFF_TOPIC_KEYWORDS = frozenset({
    "video game", "oyun", "xbox", "playstation", "half-life", "star wars",
    "blockbuster", "movie", "film", "microdrama", "story-rich", "showcase",
    "grand theft auto", "fable launches", "nasa", "space station",
    "international space station", "astronaut",
})

_PRICE_KEYWORDS = frozenset({
    "fiyat", "zam", "indirim", "kampanya", "tarife", "ucret", "tl", "paket",
    "promosyon", "recharge", "prepaid plan", "faturasiz", "faturali", "ucretlendirme",
})

_INFRA_KEYWORDS = frozenset({
    "5g", "fiber", "spectrum", "baz istasyonu", "lte", "open ran", "mmwave",
    "network rollout", "data center", "ai ran", "telco network", "infrastructure",
    "altyapi", "frekans", "autonomous network", "ran ", " mobile network",
})

_GLOBAL_OPS_KEYWORDS = frozenset({
    "verizon", "at&t", "t-mobile", "deutsche telekom", "vodafone idea", "bsnl",
    "jio", "airtel", "telefonica", "orange", "ericsson", "nokia", "mobile operator",
    "telecom operator", "carrier", "vi movies",
})

_DEVICE_KEYWORDS = frozenset({
    "iphone", "samsung galaxy", "pixel", "smartphone", "telefon", "cihaz",
    "router", "modem", "chipset", "smart watch", "tablet", "redmi", "galaxy s",
})

_REGULATION_KEYWORDS = frozenset({
    "regulasyon", "btk", "fcc", "ofcom", "yonetmelik", "kanun", "yasal duzenleme",
    "regulator", "compliance",
})

_COMPANY_KEYWORDS = frozenset({
    "gelir", "kar", "revenue", "earnings", "quarter", "ifrs", "birlesme",
    "merger", "acquisition", "ceo", "hisse", "q1 ", "q2 ", "q3 ", "q4 ",
    "profit", "margin",
})

# ── Sistem promptu ─────────────────────────────────────────────────────────────
_SYSTEM_PROMPT = """\
Sen bir Türk telekomünikasyon haberleri editörüsün.
Verilen haber başlığı ve metnini şu dört adımda işle:

1. Orijinal dili tespit et (ISO 639-1 kodu, ör. "en", "tr", "de").
2. Başlığı TÜRKÇE'ye çevir veya zaten Türkçeyse olduğu gibi bırak. Maksimum 200 karakter.
3. Haberi özetle ve TÜRKÇE yaz. Özet maksimum 1000 karakter olmalı.
   - Haberin İngilizce olması halinde önce Türkçeye çevir, ardından özetle.
   - Teknik terimleri koru (5G, MHz, LTE vb.).
4. Haberin ANA konusuna göre aşağıdaki listeden TAM OLARAK bir kategori seç:
   Fiyat & Kampanya | Altyapı & 5G | Global Operatörler |
   Cihaz & Teknoloji | Regülasyon | Şirket Haberleri | Genel

Kategori kuralları (çok önemli):
- Fiyat & Kampanya: tarife, paket, indirim, zam, kampanya, fatura, recharge plan.
- Altyapı & 5G: 5G rollout, fiber, baz istasyonu, spektrum, ağ altyapısı, Open RAN.
  Oyun, film, uzay (NASA/ISS), genel sosyal medya haberleri BU KATEGORİ DEĞİL.
- Global Operatörler: yurt dışı operatör haberleri (Verizon, AT&T, Jio, Deutsche Telekom vb.).
  Sadece "global" kelimesi veya SpaceX/uzay haberi yeterli DEĞİL.
- Cihaz & Teknoloji: telefon, modem, cihaz lansmanı, uygulama/teknoloji güncellemesi.
- Regülasyon: BTK, FCC, yönetmelik, yasal düzenleme.
- Şirket Haberleri: operatör/telekom şirketinin gelir, kâr, birleşme, CEO haberleri.
  Chrome hız artışı, Tesla renk, OTT film listesi BU KATEGORİ DEĞİL.
- Genel: yukarıdakilerden hiçbirine net uymuyorsa.

Yanıtını YALNIZCA aşağıdaki JSON formatında döndür, başka hiçbir şey yazma:
{
  "haber_basligi_tr": "<Türkçe başlık, max 200 karakter>",
  "ozet_metin": "<Türkçe özet, max 1000 karakter>",
  "kategori": "<kategorilerden biri>",
  "orijinal_dil": "<ISO 639-1 kodu>"
}
"""


def _normalize_text(text: str) -> str:
    return (text or "").lower().translate(_TR_NORMALIZE)


def _contains_any(text: str, keywords: frozenset[str]) -> bool:
    return any(kw in text for kw in keywords)


def _is_off_topic(text: str) -> bool:
    return _contains_any(text, _OFF_TOPIC_KEYWORDS)


def _rule_based_category(text: str) -> str:
    """Başlık + body'den kural tabanlı kategori tespit eder."""
    text_norm = _normalize_text(text)

    if _is_off_topic(text_norm):
        if _contains_any(text_norm, _DEVICE_KEYWORDS):
            return "Cihaz & Teknoloji"
        return _DEFAULT_CATEGORY

    if _contains_any(text_norm, _REGULATION_KEYWORDS):
        return "Regülasyon"
    if _contains_any(text_norm, _PRICE_KEYWORDS):
        return "Fiyat & Kampanya"
    if _contains_any(text_norm, _INFRA_KEYWORDS):
        return "Altyapı & 5G"
    if _contains_any(text_norm, _GLOBAL_OPS_KEYWORDS):
        return "Global Operatörler"
    if _contains_any(text_norm, _DEVICE_KEYWORDS):
        return "Cihaz & Teknoloji"
    if _contains_any(text_norm, _COMPANY_KEYWORDS):
        return "Şirket Haberleri"
    return _DEFAULT_CATEGORY


def _refine_category(title: str, body: str, category: str) -> str:
    """LLM veya kural sonucunu telekom odağına göre düzeltir."""
    text = _normalize_text(f"{title} {body}")

    if _is_off_topic(text):
        if _contains_any(text, _DEVICE_KEYWORDS):
            return "Cihaz & Teknoloji"
        return _DEFAULT_CATEGORY

    if category == "Altyapı & 5G" and not _contains_any(text, _INFRA_KEYWORDS):
        rescored = _rule_based_category(f"{title} {body}")
        return rescored if rescored != _DEFAULT_CATEGORY else _DEFAULT_CATEGORY

    if category == "Global Operatörler" and not _contains_any(text, _GLOBAL_OPS_KEYWORDS):
        if _contains_any(text, _PRICE_KEYWORDS):
            return "Fiyat & Kampanya"
        if _contains_any(text, _DEVICE_KEYWORDS):
            return "Cihaz & Teknoloji"
        if _contains_any(text, _INFRA_KEYWORDS):
            return "Altyapı & 5G"
        return _DEFAULT_CATEGORY

    if category == "Şirket Haberleri":
        has_finance = _contains_any(text, _COMPANY_KEYWORDS)
        has_telco = _contains_any(text, _GLOBAL_OPS_KEYWORDS)
        if not has_finance and not has_telco:
            rescored = _rule_based_category(f"{title} {body}")
            return rescored if rescored != _DEFAULT_CATEGORY else _DEFAULT_CATEGORY

    if category == _DEFAULT_CATEGORY:
        rescored = _rule_based_category(f"{title} {body}")
        if rescored != _DEFAULT_CATEGORY:
            return rescored

    return category


# ──────────────────────────────────────────────────────────────────────────────
# Genel giriş noktası
# ──────────────────────────────────────────────────────────────────────────────

def process_article(
    title: str,
    body: str,
    source_lang: str = "en",
) -> dict:
    """
    Tek seferde çeviri + özetleme + kategorizasyon yapar.

    Döndürür:
        {
            "haber_basligi_tr": str,
            "ozet_metin":   str,  # OpenAI: Türkçe; fallback: orijinal dilde özet
            "kategori":     str,
            "orijinal_dil": str,
            "ozet_ai":      bool,  # True = OpenAI ile çeviri/özet; False = kural/sumy fallback
        }
    """
    api_key = os.environ.get("OPENAI_API_KEY", "").strip()
    if api_key:
        try:
            return _process_with_openai(title, body, api_key)
        except Exception as exc:
            logger.warning(
                "openai_processing_failed",
                error=str(exc),
                title=title[:60],
            )

    try:
        return _process_fallback(title, body, source_lang)
    except Exception as exc:
        logger.exception(
            "fallback_processing_failed",
            error=str(exc),
            title=(title or "")[:60],
        )
        merged = f"{title}\n{body}".strip()
        return {
            "haber_basligi_tr": "",
            "ozet_metin": _simple_summarize(merged, max_chars=_MAX_CHARS)
            if merged
            else "",
            "kategori": _DEFAULT_CATEGORY,
            "orijinal_dil": (source_lang or "en").strip().lower()[:10] or "en",
            "ozet_ai": False,
        }


# ──────────────────────────────────────────────────────────────────────────────
# OpenAI yolu
# ──────────────────────────────────────────────────────────────────────────────

def _process_with_openai(title: str, body: str, api_key: str) -> dict:
    """GPT-4o-mini ile tek çağrıda çeviri + özet + kategori."""
    try:
        from openai import OpenAI  # type: ignore[import-untyped]  # noqa: PLC0415
    except ImportError as exc:
        raise RuntimeError("openai paketi yüklü değil: pip install openai>=1.0.0") from exc

    client = OpenAI(api_key=api_key)

    user_content = f"Başlık: {title}\n\nİçerik:\n{body[:3000]}"

    t0 = time.perf_counter()
    response = client.chat.completions.create(
        model="gpt-4o-mini",
        messages=[
            {"role": "system", "content": _SYSTEM_PROMPT},
            {"role": "user",   "content": user_content},
        ],
        temperature=0.2,
        max_tokens=600,
        response_format={"type": "json_object"},
    )
    elapsed_s = round(time.perf_counter() - t0, 2)

    usage = response.usage
    raw = response.choices[0].message.content or "{}"
    result = _parse_llm_response(raw, title=title, body=body)

    result["ozet_ai"] = True

    logger.info(
        "openai_call_completed",
        title=title[:60],
        model="gpt-4o-mini",
        prompt_tokens=usage.prompt_tokens if usage else None,
        completion_tokens=usage.completion_tokens if usage else None,
        total_tokens=usage.total_tokens if usage else None,
        elapsed_s=elapsed_s,
        kategori=result["kategori"],
        orijinal_dil=result["orijinal_dil"],
        ozet_ai=True,
    )
    return result


def _parse_llm_response(raw: str, title: str = "", body: str = "") -> dict:
    """JSON yanıtını parse eder ve alanları doğrular/düzeltir."""
    try:
        data = json.loads(raw)
    except json.JSONDecodeError:
        match = re.search(r"\{.*\}", raw, re.DOTALL)
        data = json.loads(match.group()) if match else {}

    ozet = str(data.get("ozet_metin", "")).strip()[:_MAX_CHARS]
    baslik_tr = str(data.get("haber_basligi_tr", "")).strip()[:200]
    kat = str(data.get("kategori", _DEFAULT_CATEGORY)).strip()
    lang = str(data.get("orijinal_dil", "en")).strip().lower()[:10]

    if kat not in VALID_CATEGORIES:
        kat = _closest_category(kat)

    refine_title = baslik_tr or title
    refine_body = ozet or body
    kat = _refine_category(refine_title, refine_body, kat)

    return {
        "haber_basligi_tr": baslik_tr,
        "ozet_metin":       ozet,
        "kategori":         kat,
        "orijinal_dil":     lang,
    }


def _closest_category(raw: str) -> str:
    """LLM liste dışı kategori döndürdüğünde en yakın eşleşmeyi bul."""
    raw_lower = raw.lower()
    mapping = {
        "fiyat":      "Fiyat & Kampanya",
        "kampanya":   "Fiyat & Kampanya",
        "altyapı":    "Altyapı & 5G",
        "altyapi":    "Altyapı & 5G",
        "5g":         "Altyapı & 5G",
        "global":     "Global Operatörler",
        "operatör":   "Global Operatörler",
        "operator":   "Global Operatörler",
        "cihaz":      "Cihaz & Teknoloji",
        "teknoloji":  "Cihaz & Teknoloji",
        "regülasyon": "Regülasyon",
        "regulasyon": "Regülasyon",
        "düzenleme":  "Regülasyon",
        "duzenleme":  "Regülasyon",
        "şirket":     "Şirket Haberleri",
        "sirket":     "Şirket Haberleri",
    }
    for keyword, category in mapping.items():
        if keyword in raw_lower:
            return category
    return _DEFAULT_CATEGORY


# ──────────────────────────────────────────────────────────────────────────────
# Fallback yolu (API key yok)
# ──────────────────────────────────────────────────────────────────────────────

def _process_fallback(title: str, body: str, source_lang: str) -> dict:
    """
    OpenAI mevcut değilse:
    - langdetect ile dil tespiti (başarısız olursa source_lang kullanılır)
    - sumy (LexRank) ile gerçek içerik özeti; başarısız olursa kural tabanlı özet
    - Kural tabanlı kategori tespiti
    """
    detected_lang = _detect_language(title + " " + body, default=source_lang)
    text_for_summary = body if (body and len(body.strip()) > len(title) * 2) else (body or title)

    ozet = _sumy_summarize(text_for_summary, title=title, max_chars=_MAX_CHARS)
    kategori = _refine_category(title, body[:800], _rule_based_category(title + " " + body[:800]))

    logger.debug(
        "fallback_processed",
        title=title[:60],
        detected_lang=detected_lang,
        kategori=kategori,
    )
    return {
        "haber_basligi_tr": "",
        "ozet_metin":       ozet,
        "kategori":         kategori,
        "orijinal_dil":     detected_lang,
        "ozet_ai":          False,
    }


def _sumy_summarize(text: str, title: str = "", max_chars: int = _MAX_CHARS) -> str:
    """
    sumy kütüphanesi ile LexRank özetleme (ücretsiz, offline).
    sumy kurulu değilse kural tabanlı cümle seçimine düşer.
    """
    text = re.sub(r"\s+", " ", text).strip()
    if not text or len(text) < 100:
        return _simple_summarize(text or title, max_chars=max_chars)

    try:
        from sumy.parsers.plaintext import PlaintextParser  # type: ignore[import-untyped]  # noqa: PLC0415
        from sumy.nlp.tokenizers import Tokenizer  # type: ignore[import-untyped]  # noqa: PLC0415
        from sumy.summarizers.lex_rank import LexRankSummarizer  # type: ignore[import-untyped]  # noqa: PLC0415

        lang = "turkish" if _detect_language(text[:200]) == "tr" else "english"
        parser = PlaintextParser.from_string(text, Tokenizer(lang))
        summarizer = LexRankSummarizer()
        sentences = summarizer(parser.document, sentences_count=4)
        ozet = " ".join(str(s) for s in sentences).strip()

        if ozet and len(ozet) > 30 and ozet.lower()[:50] != title.lower()[:50]:
            return ozet[:max_chars]
    except Exception:
        pass

    return _sentence_pick_summarize(text, title=title, max_chars=max_chars)


def _sentence_pick_summarize(text: str, title: str = "", max_chars: int = _MAX_CHARS) -> str:
    """Başlıkla örtüşmeyen ilk anlamlı cümleleri seçerek özet üretir."""
    sentences = re.split(r"(?<=[.!?])\s+", text)
    title_words = set(re.findall(r"\w+", title.lower()))

    selected: list[str] = []
    total = 0
    for sentence in sentences:
        sentence = sentence.strip()
        if len(sentence) < 20:
            continue
        s_words = set(re.findall(r"\w+", sentence.lower()))
        overlap = len(s_words & title_words) / max(len(s_words), 1)
        if overlap > 0.85 and selected:
            continue
        if total + len(sentence) > max_chars:
            break
        selected.append(sentence)
        total += len(sentence) + 1

    if not selected:
        return _simple_summarize(text, max_chars=max_chars)

    ozet = " ".join(selected).strip()
    return ozet[:max_chars]


def _detect_language(text: str, default: str = "en") -> str:
    try:
        from langdetect import detect  # type: ignore[import-untyped]  # noqa: PLC0415
        return detect(text[:500]) if text.strip() else default
    except Exception:
        return default


def _simple_summarize(text: str, max_chars: int = _MAX_CHARS) -> str:
    text = re.sub(r"\s+", " ", text).strip()
    if len(text) <= max_chars:
        return text
    truncated = text[:max_chars]
    last_space = truncated.rfind(" ")
    return (truncated[:last_space] + "...") if last_space > max_chars // 2 else truncated + "..."
