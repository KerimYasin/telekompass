"""
CSV file scraper for telecom plans.
Reads plan data from a local CSV file.
"""
import sys
import os
import re
from typing import List, Dict, Optional
from datetime import datetime, timedelta, UTC
import pandas as pd
import structlog

# Add parent directory to path for imports
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from scrapers.base_scraper import BaseScraper
from schemas.tarife_schema import TarifSchema, PlanType

logger = structlog.get_logger(__name__)


class CsvScraper(BaseScraper):
    """Scraper for telecom plans from a CSV file."""

    def __init__(self, csv_filepath: str):
        super().__init__(operator_name="csv_importer")
        self.csv_filepath = csv_filepath
        self.operator_slug_map = {
            "Turkcell": "turkcell",
            "Türk Telekom": "turk-telekom",
            "Vodafone": "vodafone",
        }

    # Periyoda göre kabul edilebilir minimum fiyat eşikleri (₺)
    MIN_PRICE_BY_PERIOD: dict = {
        "daily": 1.0,
        "weekly": 5.0,
        "monthly": 15.0,
    }
    # Fiyat üst sınırı — bu değerin üzerindeki planlar muhtemelen veri hatası
    MAX_PRICE: float = 5000.0

    @classmethod
    def _validate_price(cls, price: float, billing_period: str, plan_name: str) -> tuple[bool, str]:
        """Fiyatın makul aralıkta olup olmadığını kontrol et.

        Returns:
            (is_valid, reason) — is_valid=False ise plan atlanmalı.
        """
        min_price = cls.MIN_PRICE_BY_PERIOD.get(billing_period, cls.MIN_PRICE_BY_PERIOD["monthly"])
        if price <= 0:
            return False, f"sıfır veya negatif fiyat ({price})"
        if price < min_price:
            return False, (
                f"anormal düşük fiyat {price:.2f} ₺ "
                f"({billing_period} plan için minimum {min_price} ₺)"
            )
        if price > cls.MAX_PRICE:
            return False, f"anormal yüksek fiyat {price:.2f} ₺ (maksimum {cls.MAX_PRICE} ₺)"
        return True, ""

    @staticmethod
    def _detect_billing_period(plan_name: str) -> str:
        """Tarife adından faturalama periyodunu tespit et."""
        name_lower = plan_name.lower()
        if any(kw in name_lower for kw in ("haftalık", "haftalik", "weekly", "7 günlük", "7 gunluk")):
            return "weekly"
        if any(kw in name_lower for kw in ("günlük", "gunluk", "daily", "1 günlük", "1 gunluk")):
            return "daily"
        return "monthly"

    @staticmethod
    def _read_csv_safe(filepath: str) -> "pd.DataFrame":
        """Encoding sorunlarını tolere ederek CSV'yi oku."""
        for enc in ("utf-8-sig", "utf-8", "cp1254", "latin-1"):
            try:
                import pandas as _pd
                df = _pd.read_csv(filepath, encoding=enc)
                # Kolon isimlerini normalize et (boşluk/BOM temizliği)
                df.columns = [c.strip().lstrip("\ufeff") for c in df.columns]
                return df
            except (UnicodeDecodeError, Exception):
                continue
        raise RuntimeError(f"CSV okunamadı (denenen encoding'ler: utf-8-sig, utf-8, cp1254, latin-1): {filepath}")

    async def scrape(self) -> List[TarifSchema]:
        """Scrape plans from the CSV file."""
        if not os.path.exists(self.csv_filepath):
            logger.error("csv_file_not_found", filepath=self.csv_filepath)
            raise FileNotFoundError(f"CSV file not found at {self.csv_filepath}")

        try:
            df = self._read_csv_safe(self.csv_filepath)
            tarifs: List[TarifSchema] = []

            for index, row in df.iterrows():
                try:
                    operator_name = str(row["Operatör"]).strip()
                    operator_slug = self.operator_slug_map.get(operator_name)
                    if not operator_slug:
                        logger.warning(
                            "unknown_operator_in_csv",
                            operator_name=operator_name,
                            row_index=index,
                        )
                        continue

                    plan_name = str(row["Paket_Adı"]).strip()
                    base_price = float(str(row["Fiyat_TL"]).replace(",", "."))

                    # Fiyat geçerlilik kontrolü (billing_period tespitinden önce monthly varsayımıyla)
                    billing_period_early = self._detect_billing_period(plan_name)
                    price_ok, price_reason = self._validate_price(
                        base_price, billing_period_early, plan_name
                    )
                    if not price_ok:
                        logger.warning(
                            "csv_plan_price_anomaly_skipped",
                            plan_name=plan_name,
                            price=base_price,
                            reason=price_reason,
                            row_index=index,
                        )
                        continue

                    # Data GB parsing
                    data_gb: Optional[float] = None
                    is_unlimited_data = False
                    internet_miktari = str(row["İnternet_Miktarı"]).strip()
                    internet_birimi = str(row["İnternet_Birimi"]).strip().upper()

                    if internet_miktari and internet_miktari != 'nan':
                        try:
                            data_val = float(internet_miktari.replace(",", "."))
                            if internet_birimi == "GB":
                                data_gb = data_val
                            elif internet_birimi == "MB":
                                data_gb = data_val / 1024
                            elif internet_birimi == "TB":
                                data_gb = data_val * 1024
                        except ValueError:
                            pass # Handle cases like empty or non-numeric values
                    
                    # Check for unlimited data in details or if data_gb is None
                    details = str(row["Detaylar"]).strip()
                    if "SINIRSIZ" in details and "GB" in details: # Heuristic for unlimited data
                        is_unlimited_data = True
                        data_gb = None # If unlimited, specific GB amount is less relevant
                    elif not internet_miktari and not internet_birimi and "GB" not in details and "TB" not in details:
                        # If no internet amount is specified, it might be a voice/SMS plan, or truly unlimited data not explicitly stated.
                        # For now, assume not unlimited data unless "SINIRSIZ" is explicitly mentioned for data.
                        data_gb = None

                    # Minutes and SMS parsing from 'Detaylar'
                    minutes: Optional[int] = None
                    sms: Optional[int] = None

                    minutes_match = re.search(r"(\d+)\s*DK", details)
                    if minutes_match:
                        minutes = int(minutes_match.group(1))
                    elif "SINIRSIZ DK" in details:
                        minutes = 99999 # Represent unlimited with a large number

                    sms_match = re.search(r"(\d+)\s*SMS", details)
                    if sms_match:
                        sms = int(sms_match.group(1))
                    elif "SINIRSIZ SMS" in details:
                        sms = 99999 # Represent unlimited with a large number

                    # Contract months parsing
                    contract_months = 0
                    taahhut_durumu = str(row["Taahhüt_Durumu"]).strip()
                    taahhut = str(row["Taahhüt"]).strip()

                    if "12 Ay Taahhütlü" in taahhut_durumu or "12 fatura dönemi" in taahhut:
                        contract_months = 12
                    elif "0 Ay Taahhütlü" in taahhut_durumu:
                        contract_months = 0
                    # "Bilinmiyor" also implies 0 contract months

                    # Plan Type mapping
                    urun_tipi = str(row["Ürün_Tipi"]).strip()
                    plan_type_map = {
                        "Ana Tarife": PlanType.postpaid,
                        "Ek Paket/Kampanya": PlanType.campaign,
                        "Kullanım Bazlı/Aşım": PlanType.usage_based,
                        "Yurt Dışı": PlanType.roaming,
                    }
                    plan_type = plan_type_map.get(urun_tipi, PlanType.postpaid)

                    billing_period = billing_period_early

                    tarif = TarifSchema(
                        operator_slug=operator_slug,
                        name=plan_name,
                        plan_type=plan_type,
                        data_gb=data_gb,
                        is_unlimited_data=is_unlimited_data,
                        minutes=minutes,
                        sms=sms,
                        base_price=base_price,
                        first_month_discount=None,  # Not available in CSV
                        contract_months=contract_months,
                        billing_period=billing_period,
                        valid_until=datetime.now(UTC) + timedelta(days=365),
                        source_url=f"csv://{operator_slug}/{plan_name.replace(' ', '-').lower()}",
                    )
                    tarifs.append(tarif)
                    logger.debug("csv_plan_parsed", plan_name=plan_name, operator=operator_name)
                except Exception as e:
                    logger.warning("csv_plan_parse_error", row_data=row.to_dict(), error=str(e))
                    continue

            logger.info("csv_scrape_completed", plans_found=len(tarifs))
            return tarifs
        except Exception as e:
            logger.exception("csv_scrape_error", error=str(e))
            raise

    async def parse_plans(self, html: str) -> List[Dict]:
        """
        Parse HTML and extract plan data.
        Not used for CSV scraper - CSV data is parsed directly in scrape().
        """
        # This method is required by BaseScraper but not used by CsvScraper
        return []