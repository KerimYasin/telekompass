"""Multi-strategy RSS aggregator for Turkish & global telecom news.

Pipeline (her makale için):
  RSS entry parse
    → fetch_article_text()   (trafilatura ile ham metin)
    → process_article()      (AI: çeviri + özet + kategori; fallback otomatik devreye girer)
    → article dict'e yaz
    → _clean() → articles cache'e ekle
"""
import feedparser
import urllib.parse
import logging
from bs4 import BeautifulSoup

from haber_etl.scrapers.base_scraper import BaseScraper
from haber_etl.transform.text_processor import contains_keywords, fetch_article_text, fetch_og_image
from haber_etl.transform.ai_processor import process_article

logger = logging.getLogger(__name__)

# ── Bilinen Türk operatörler ───────────────────────────────────────────────────
_KNOWN_OPERATORS = ["Turkcell", "Vodafone", "Türk Telekom"]

# ── Türkçe yerel kaynaklar ────────────────────────────────────────────────────
LOCAL_TR_FEEDS = [
    "https://shiftdelete.net/feed",
    "https://www.webtekno.com/rss.xml",
    "https://www.haberler.com/rss/teknoloji-haberleri.xml",
    "https://www.donanimhaber.com/rss/",
    "https://www.log.com.tr/feed/",
]

# ── Global telekomünikasyon odaklı kaynaklar (filtre gerekmez) ─────────────────
GLOBAL_TELECOM_FEEDS = [
    "https://www.fiercewireless.com/rss/xml",
    "https://www.rcrwireless.com/feed",
    "https://telecomtalk.info/feed",
    "https://www.telecoms.com/feed",
    "https://www.telecompaper.com/syndication/rss.aspx",
    "https://www.lightreading.com/rss.xml",
    "https://www.fiercetelecom.com/rss.xml",
]

# ── Genel teknoloji kaynakları (telecom filtresi uygulanır) ────────────────────
GLOBAL_TECH_FEEDS = [
    "https://techcrunch.com/feed/",
    "https://feeds.reuters.com/reuters/technologyNews",
    "https://www.theverge.com/rss/index.xml",
    "https://arstechnica.com/feed/",
]

# ── Google News şablonları ─────────────────────────────────────────────────────
_GOOGLE_NEWS_BASE = "https://news.google.com/rss/search?q={query}&hl=tr&gl=TR&ceid=TR:tr"
_GOOGLE_NEWS_TEMPLATES = [
    "{op} tarife fiyat zam indirim",
    "{op} kampanya paket internet GB",
    "{op} 5G abonelik hat yeni",
]

# ── İngilizce telecom anahtar kelimeleri (global tech feed filtresi) ──────────
_EN_TELECOM_KEYWORDS = [
    "5g", "telecom", "wireless", "carrier", "spectrum", "lte", "fiber",
    "broadband", "isp", "cellular", "mobile network", "mvno", "ran",
    "ericsson", "nokia", "qualcomm", "t-mobile", "verizon", "at&t",
    "network slicing", "mmwave", "small cell", "bandwidth", "roaming",
    "operator", "telco", "base station",
]

# ── Türkçe keyword setleri (rule-based filtre için, AI öncesi ön eleme) ────────
_TR_TELECOM_KW = {
    "zam", "indirim", "tarife", "fiyat", "ücret", "paket", "gb", "internet",
    "data", "kampanya", "limitsiz", "kotasız", "hız", "5g", "4.5g", "abonelik",
    "hat", "fiber", "ev interneti", "operatör",
}

# ── Global etiket sınıflandırma kelimeleri ────────────────────────────────────
_5G_INFRA_KW = {
    "5g", "ran", "spectrum", "mmwave", "small cell", "base station",
    "network slicing", "infrastructure", "fiber", "backbone", "tower",
    "antenna", "deployment", "4g", "lte", "6g",
}


class RssAggregator(BaseScraper):
    """
    Aggregates news from:
    - 3 targeted Google News queries per Turkish operator  (global_kaynak=False)
    - 5 Turkish local tech/telecom RSS feeds               (global_kaynak=False)
    - 4 global telecom-focused RSS feeds                   (global_kaynak=True)
    - 4 global tech RSS feeds (EN telecom keyword-filtered)(global_kaynak=True)

    Tüm makaleler process_article() üzerinden geçer (AI veya fallback).
    Her makale kendi try/except bloğunda — tekil hata tüm feed'i durdurmaz.
    """

    def __init__(self):
        super().__init__(name="RssAggregator")

    # ── Türk operatör haberleri ────────────────────────────────────────────────
    def scrape_news(self, target_operator: str) -> list[dict]:
        logger.info(f"[{target_operator}] Türkçe RSS çekimi başlıyor…")
        articles: dict[str, dict] = {}

        for template in _GOOGLE_NEWS_TEMPLATES:
            query = template.format(op=target_operator)
            feed_url = _GOOGLE_NEWS_BASE.format(query=urllib.parse.quote_plus(query))
            self._ingest_tr_feed(feed_url, articles, target_operator, require_both=False)

        for feed_url in LOCAL_TR_FEEDS:
            self._ingest_tr_feed(feed_url, articles, target_operator, require_both=False)

        result = list(articles.values())
        logger.info(f"[{target_operator}] Tamamlandı — {len(result)} benzersiz haber.")
        return result

    # ── Global haberler ────────────────────────────────────────────────────────
    def scrape_global(self) -> list[dict]:
        logger.info("Global RSS çekimi başlıyor…")
        articles: dict[str, dict] = {}

        for feed_url in GLOBAL_TELECOM_FEEDS:
            self._ingest_global_feed(feed_url, articles, apply_filter=False)

        for feed_url in GLOBAL_TECH_FEEDS:
            self._ingest_global_feed(feed_url, articles, apply_filter=True)

        result = list(articles.values())
        logger.info(f"Global çekim tamamlandı — {len(result)} benzersiz haber.")
        return result

    # ── Türkçe feed ingestion ──────────────────────────────────────────────────
    def _ingest_tr_feed(
        self,
        feed_url: str,
        articles: dict,
        target_operator: str,
        require_both: bool = False,
    ) -> None:
        try:
            xml = self.make_request(feed_url)
            if not xml:
                return
            entries = feedparser.parse(xml).entries
        except Exception as exc:
            logger.error(f"TR feed fetch error [{feed_url[:70]}]: {exc}")
            return

        for entry in entries:
            try:
                article = self._parse_entry(entry)
                if not article or article["kaynak_link"] in articles:
                    continue

                tl, dl = article["_title_lower"], article["_desc_lower"]
                op_lower = target_operator.lower()
                has_op = op_lower in tl or op_lower in dl
                has_kw = _contains_tr_kw(tl) or _contains_tr_kw(dl)
                passes = (has_op and has_kw) if require_both else (has_op or has_kw)
                if not passes:
                    continue

                detected_op = self._detect_operator(tl, dl)
                article["operator_adi"] = detected_op or target_operator
                article["global_kaynak"] = False

                raw_body = fetch_article_text(article["kaynak_link"]) or article["_clean_desc"] or article["haber_basligi"]
                ai = process_article(article["haber_basligi"], raw_body, source_lang="tr")
                article["haber_basligi_tr"] = ai.get("haber_basligi_tr", article["haber_basligi"])
                article["ozet_metin"]       = ai["ozet_metin"]
                article["kategori"]         = ai["kategori"]
                article["orijinal_dil"]     = ai["orijinal_dil"]
                article["ozet_ai"]          = bool(ai.get("ozet_ai"))

                # RSS'te görsel yoksa makale sayfasından og:image dene
                if not article.get("gorsel_url"):
                    article["gorsel_url"] = fetch_og_image(article["kaynak_link"])

                articles[article["kaynak_link"]] = self._clean(article)

            except Exception as exc:
                link = getattr(entry, "link", "?")[:80]
                logger.warning(f"TR article processing error [{link}]: {exc}")

    # ── Global feed ingestion ──────────────────────────────────────────────────
    def _ingest_global_feed(
        self,
        feed_url: str,
        articles: dict,
        apply_filter: bool = False,
    ) -> None:
        try:
            xml = self.make_request(feed_url)
            if not xml:
                return
            entries = feedparser.parse(xml).entries
        except Exception as exc:
            logger.error(f"Global feed fetch error [{feed_url[:70]}]: {exc}")
            return

        for entry in entries:
            try:
                article = self._parse_entry(entry)
                if not article or article["kaynak_link"] in articles:
                    continue

                tl, dl = article["_title_lower"], article["_desc_lower"]

                if apply_filter and not _contains_en_telecom_kw(tl) and not _contains_en_telecom_kw(dl):
                    continue

                article["operator_adi"] = _assign_global_tag(tl, dl)
                article["global_kaynak"] = True

                raw_body = fetch_article_text(article["kaynak_link"]) or article["_clean_desc"] or article["haber_basligi"]
                ai = process_article(article["haber_basligi"], raw_body, source_lang="en")
                article["haber_basligi_tr"] = ai.get("haber_basligi_tr", article["haber_basligi"])
                article["ozet_metin"]       = ai["ozet_metin"]
                article["kategori"]         = ai["kategori"]
                article["orijinal_dil"]     = ai["orijinal_dil"]
                article["ozet_ai"]          = bool(ai.get("ozet_ai"))

                # RSS'te görsel yoksa makale sayfasından og:image dene
                if not article.get("gorsel_url"):
                    article["gorsel_url"] = fetch_og_image(article["kaynak_link"])

                articles[article["kaynak_link"]] = self._clean(article)

            except Exception as exc:
                link = getattr(entry, "link", "?")[:80]
                logger.warning(f"Global article processing error [{link}]: {exc}")

    # ── Yardımcı metodlar ──────────────────────────────────────────────────────
    @staticmethod
    def _http_image_candidate(url: str) -> str | None:
        """Yalnızca http(s) adreslerini kabul et; feed'lerdeki // ile başlayan URL'leri düzelt."""
        u = (url or "").strip()
        if not u:
            return None
        if u.startswith("//"):
            u = "https:" + u
        if not (u.startswith("http://") or u.startswith("https://")):
            return None
        return u[:2000]

    @staticmethod
    def _rss_media_is_image(mc: dict) -> bool:
        """
        RSS Media RSS / feedparser alanları: type=image/* veya medium=image.
        Uzantı (.jpg) kullanılmaz; content-type veya explicit medium yeterli.
        """
        mtype = (mc.get("type") or "").strip().lower()
        if mtype.startswith("image/"):
            return True
        medium = (mc.get("medium") or "").strip().lower()
        return medium == "image"

    @staticmethod
    def _extract_image_url(entry, desc_html: str) -> str | None:
        """RSS entry'den görsel URL'i çıkar (birden fazla yöntemi dener)."""
        # 1) media:content — önce image/* veya medium=image olanlar; yoksa tipi boş
        #    ama URL http(s) olan ilk öğe (CDN'lerde uzantı/query string olmayabilir).
        media_content = getattr(entry, "media_content", None)
        if media_content and isinstance(media_content, list):
            typed_urls: list[str] = []
            untyped_urls: list[str] = []
            for mc in media_content:
                if not isinstance(mc, dict):
                    continue
                raw = mc.get("url", "") or ""
                norm = RssAggregator._http_image_candidate(raw)
                if not norm:
                    continue
                if RssAggregator._rss_media_is_image(mc):
                    typed_urls.append(norm)
                else:
                    untyped_urls.append(norm)
            if typed_urls:
                return typed_urls[0]
            if untyped_urls:
                return untyped_urls[0]

        # 2) media:thumbnail (çoğu kaynakta doğrudan görsel URL)
        media_thumbnail = getattr(entry, "media_thumbnail", None)
        if media_thumbnail and isinstance(media_thumbnail, list) and media_thumbnail:
            first = media_thumbnail[0]
            if isinstance(first, dict):
                norm = RssAggregator._http_image_candidate(first.get("url", ""))
                if norm:
                    return norm

        # 3) enclosure — yalnızca image/* (podcast ses dosyalarını ele)
        enclosures = getattr(entry, "enclosures", None)
        if enclosures:
            for enc in enclosures:
                if not isinstance(enc, dict):
                    continue
                enc_type = (enc.get("type", "") or "").strip().lower()
                enc_url = enc.get("href") or enc.get("url") or ""
                norm = RssAggregator._http_image_candidate(enc_url)
                if norm and enc_type.startswith("image/"):
                    return norm

        # 4) description içindeki <img src> (HTML içeriği görsel taşıyorsa)
        if desc_html:
            soup = BeautifulSoup(desc_html, "html.parser")
            img = soup.find("img")
            if img:
                src = img.get("src", "") or ""
                norm = RssAggregator._http_image_candidate(src)
                if norm:
                    return norm

        return None

    @staticmethod
    def _parse_entry(entry) -> dict | None:
        # feedparser bazen title'a ham HTML koyar — BeautifulSoup ile temizle
        raw_title = getattr(entry, "title", "") or ""
        title = BeautifulSoup(raw_title, "html.parser").get_text(strip=True)
        link  = getattr(entry, "link", "")  or ""
        desc  = getattr(entry, "description", "") or ""
        if not title or not link:
            return None
        clean_desc  = BeautifulSoup(desc, "html.parser").get_text(strip=True) if desc else ""
        gorsel_url  = RssAggregator._extract_image_url(entry, desc)
        return {
            "haber_basligi":    title[:255],
            "haber_basligi_tr": "",
            "kaynak_link":      link[:2000],
            "gorsel_url":       gorsel_url,
            "_clean_desc":      clean_desc,
            "_title_lower":     title.lower(),
            "_desc_lower":      clean_desc.lower(),
            "operator_adi":     "",
            "ozet_metin":       "",
            "orijinal_dil":     "tr",
            "kategori":         "Genel",
            "global_kaynak":    False,
        }

    @staticmethod
    def _detect_operator(title_lower: str, desc_lower: str) -> str:
        for op in _KNOWN_OPERATORS:
            if op.lower() in title_lower or op.lower() in desc_lower:
                return op
        return ""

    @staticmethod
    def _clean(article: dict) -> dict:
        return {k: v for k, v in article.items() if not k.startswith("_")}


# ── Modül düzeyinde yardımcı fonksiyonlar ─────────────────────────────────────

def _contains_tr_kw(text: str) -> bool:
    return any(kw in text for kw in _TR_TELECOM_KW)


def _contains_en_telecom_kw(text: str) -> bool:
    return any(kw in text for kw in _EN_TELECOM_KEYWORDS)


def _assign_global_tag(title_lower: str, desc_lower: str) -> str:
    """
    Makale içeriğine göre global operatör etiketi atar:
      '5G/Altyapı'         → altyapı / 5G odaklı haberler
      'Global Operatörler' → genel telekomünikasyon operatör haberleri
    """
    text = title_lower + " " + desc_lower
    if any(kw in text for kw in _5G_INFRA_KW):
        return "5G/Altyapı"
    return "Global Operatörler"
