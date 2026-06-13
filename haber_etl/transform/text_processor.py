"""Text cleaning, keyword detection, and summarization utilities."""
import re
import logging
import requests

logger = logging.getLogger(__name__)

TARGET_KEYWORDS = [
    "zam", "indirim", "tarife", "fiyat", "ücret", "paket",
    "gb", "internet", "data", "konuşma", "sms", "kampanya",
    "fırsat", "hediye", "limitsiz", "kotasız", "hız", "5g", "4.5g",
    "abonelik", "hat", "numara taşıma", "fiber", "ev interneti",
    "yeni tarife", "tarifesi", "ücretlendirme", "operatör",
]

_FETCH_HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) "
        "Chrome/120.0.0.0 Safari/537.36"
    )
}

_SKIP_FETCH_DOMAINS = (
    "news.google.com",
    "amp.google.com",
    "google.com/amp",
)


def clean_text(text: str) -> str:
    if not text:
        return ""
    return re.sub(r"\s+", " ", text).strip()


def contains_keywords(text: str, keywords: list = TARGET_KEYWORDS) -> bool:
    if not text:
        return False
    text_lower = text.lower()
    return any(kw in text_lower for kw in keywords)


def summarize_text(text: str, max_chars: int = 500) -> str:
    text = clean_text(text)
    if not text:
        return ""
    sentences = re.split(r"(?<=[.!?])\s+", text)
    summary = ""
    for sentence in sentences:
        if len(summary) + len(sentence) <= max_chars or not summary:
            summary += sentence + " "
        else:
            break
    summary = summary.strip()
    if len(summary) > max_chars:
        summary = summary[:max_chars].rsplit(" ", 1)[0] + "..."
    return summary


def _is_fetchable(url: str) -> bool:
    return not any(domain in url for domain in _SKIP_FETCH_DOMAINS)


def fetch_article_text(url: str, timeout: int = 5) -> str:
    if not _is_fetchable(url):
        return ""
    try:
        import trafilatura
        response = requests.get(url, timeout=timeout, headers=_FETCH_HEADERS)
        if response.status_code == 200:
            extracted = trafilatura.extract(
                response.text,
                include_comments=False,
                include_tables=False,
                no_fallback=False,
            )
            return clean_text(extracted) if extracted else ""
    except ImportError:
        pass
    except Exception as exc:
        logger.debug(f"fetch_article_text failed [{url[:60]}]: {exc}")
    return ""


def fetch_og_image(url: str, timeout: int = 5) -> str | None:
    """
    Makale sayfasından og:image veya twitter:image URL'ini çeker.

    Önce trafilatura metadata ile dener (hızlı, parsed).
    Başarısız olursa BeautifulSoup ile ham HTML <meta> taglarını tarar.
    Google News / AMP URL'lerinde atlanır.

    Returns:
        Görsel URL (str) veya None.
    """
    if not _is_fetchable(url):
        return None
    try:
        response = requests.get(url, timeout=timeout, headers=_FETCH_HEADERS)
        if response.status_code != 200:
            return None
        html = response.text

        # --- Yöntem 1: trafilatura metadata ---
        try:
            import trafilatura
            meta = trafilatura.extract_metadata(html, default_url=url)
            if meta and meta.image:
                img = meta.image.strip()
                if img.startswith("http"):
                    logger.debug(f"og:image (trafilatura) [{url[:60]}] → {img[:80]}")
                    return img[:2000]
        except Exception:
            pass

        # --- Yöntem 2: BeautifulSoup meta tag taraması ---
        try:
            from bs4 import BeautifulSoup
            soup = BeautifulSoup(html, "html.parser")
            for prop in ("og:image", "twitter:image", "og:image:secure_url"):
                tag = (
                    soup.find("meta", property=prop)
                    or soup.find("meta", attrs={"name": prop})
                )
                if tag:
                    content = tag.get("content", "").strip()
                    if content.startswith("http"):
                        logger.debug(f"og:image (bs4/{prop}) [{url[:60]}] → {content[:80]}")
                        return content[:2000]
        except Exception:
            pass

    except Exception as exc:
        logger.debug(f"fetch_og_image failed [{url[:60]}]: {exc}")
    return None


def fetch_and_summarize(url: str, fallback_text: str = "", max_chars: int = 1000) -> str:
    if len(fallback_text) >= 100 or not _is_fetchable(url):
        return summarize_text(fallback_text, max_chars=max_chars)
    full_text = fetch_article_text(url)
    source = full_text if (full_text and len(full_text) > len(fallback_text)) else fallback_text
    return summarize_text(source, max_chars=max_chars) if source else ""
