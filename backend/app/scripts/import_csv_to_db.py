"""
CSV dosyasındaki tarifeleri PostgreSQL'e aktarır (Plan + Operator).

Varsayılan CSV: monorepo kökündeki
  `tum_operatorler_tarifeler.csv/tum_operatorler_tarifeler.csv`
  (yoksa `--csv` ile verin). Docker backend servisinde aynı dosya genelde
  `/data/tum_operatorler_tarifeler.csv` olarak bağlanır (docker-compose.yml).

İşlem sırası:
  1) tariff_prices, plan_hidden_costs, plans tablolarını temizler (CASCADE sırasına uygun).
  2) CSV'deki benzersiz operatörleri upsert eder.
  3) Tüm satırları Plan olarak ekler ve commit eder.

Kullanım (backend klasöründen):
  python -m app.scripts.import_csv_to_db
  python -m app.scripts.import_csv_to_db --csv "D:\\veri\\tarifeler.csv"
  python -m app.scripts.import_csv_to_db --no-clear   # mevcut planlara ekle (çakışma riski)

Ortam: telekompass/backend/.env içindeki DATABASE_URL (asyncpg) kullanılır.
"""

from __future__ import annotations

import argparse
import asyncio
import csv
import hashlib
import re
from datetime import UTC, datetime, timedelta
from decimal import Decimal, InvalidOperation
from pathlib import Path

from sqlalchemy import delete, select

from app.db.base import async_session
from app.db.models.operator import Operator
from app.db.models.plan import Plan
from app.db.models.plan_hidden_cost import PlanHiddenCost
from app.db.models.tariff_price import TariffPrice
from app.services.plan_service import is_blacklisted_plan
from app.services.plan_data_overrides import apply_tt_plan_data_overrides

# CSV sütun adları (dosya başlığı ile birebir)
COL_PACKAGE = "Paket_Adı"
COL_AMOUNT = "İnternet_Miktarı"
COL_UNIT = "İnternet_Birimi"
COL_PRICE = "Fiyat_TL"
COL_DETAILS = "Detaylar"
COL_TAAHHUT = "Taahhüt"
COL_TAAHHUT_STATUS = "Taahhüt_Durumu"
COL_PRODUCT_TYPE = "Ürün_Tipi"
COL_OPERATOR = "Operatör"

# Repo kökü: backend/app/scripts → parents[3] == monorepo kökü
_REPO_ROOT = Path(__file__).resolve().parents[3]
DEFAULT_CSV = _REPO_ROOT / "tum_operatorler_tarifeler.csv" / "tum_operatorler_tarifeler.csv"

KNOWN_OPERATORS: dict[str, tuple[str, str]] = {
    "Turkcell": ("turkcell", "Turkcell"),
    "Vodafone": ("vodafone", "Vodafone"),
    "Türk Telekom": ("turk-telekom", "Türk Telekom"),
}


def _slugify_fallback(display: str) -> str:
    s = display.strip().lower()
    s = re.sub(r"[^a-z0-9]+", "-", s)
    s = s.strip("-")
    return s or "operator"


def operator_slug_and_name(csv_operator: str) -> tuple[str, str]:
    key = (csv_operator or "").strip()
    if key in KNOWN_OPERATORS:
        return KNOWN_OPERATORS[key]
    slug = _slugify_fallback(key)
    return slug, key


def _clean_str(v: object | None) -> str | None:
    if v is None:
        return None
    s = str(v).strip()
    return s if s else None


def _to_decimal_price(v: object | None) -> Decimal:
    s = _clean_str(v)
    if s is None:
        return Decimal("0")
    s = s.replace(",", ".")
    try:
        return Decimal(s)
    except InvalidOperation:
        return Decimal("0")


def _parse_data_gb(
    amount_raw: object | None,
    unit_raw: object | None,
    package_name: str,
) -> tuple[float | None, bool]:
    """
    Returns (data_gb, is_unlimited_hint).
    Boş miktar + isimde TB varsa GB'ye çevirir.
    """
    name = package_name or ""
    unit = (_clean_str(unit_raw) or "GB").upper()
    amt_s = _clean_str(amount_raw)

    if amt_s:
        try:
            val = float(amt_s.replace(",", "."))
        except ValueError:
            val = None
        if val is not None:
            if unit == "MB":
                return round(val / 1000.0, 6), False
            if unit == "GB":
                return val, False
            return val, False

    m = re.search(r"(\d+(?:[.,]\d+)?)\s*TB\b", name, re.IGNORECASE)
    if m:
        tb = float(m.group(1).replace(",", "."))
        return round(tb * 1024.0, 4), False

    m = re.search(r"(\d+(?:[.,]\d+)?)\s*GB\b", name, re.IGNORECASE)
    if m:
        return float(m.group(1).replace(",", ".")), False

    if "SINIRSIZ" in name.upper() and ("DATA" in name.upper() or "İNTERNET" in name.upper()):
        return None, True

    return None, False


def _parse_minutes_sms(details: str | None) -> tuple[int | None, int]:
    if not details or details.strip() in ("-", ""):
        return None, 0
    u = details.upper()
    if "SINIRSIZ" in u and "DK" in u:
        sms_m = re.search(r"(\d+)\s*SMS", details, re.IGNORECASE)
        sms = int(sms_m.group(1)) if sms_m else 999999
        return 999999, sms
    dk_m = re.search(r"(\d+)\s*DK", details, re.IGNORECASE)
    minutes = int(dk_m.group(1)) if dk_m else None
    sms_m = re.search(r"(\d+)\s*SMS", details, re.IGNORECASE)
    sms = int(sms_m.group(1)) if sms_m else 0
    return minutes, sms


def _parse_contract_months(taahhut: str | None, taahhut_status: str | None) -> int:
    t = f"{taahhut or ''} {taahhut_status or ''}"
    if re.search(r"12\s*(?:ay|fatura)", t, re.IGNORECASE):
        return 12
    if re.search(r"24\s*ay", t, re.IGNORECASE):
        return 24
    if re.search(r"\b6\s*ay\b", t, re.IGNORECASE):
        return 6
    if "0 Ay" in t or "Taahhütsüz" in t or "TAAHHÜTSÜZ" in t.upper():
        return 0
    return 0


def _plan_type(product_type: str | None) -> str:
    p = (product_type or "").strip()
    if "Ek Paket" in p or "Kampanya" in p:
        return "prepaid"
    return "postpaid"


def _billing_period(package_name: str, details: str | None) -> str:
    n = package_name or ""
    if "Haftalık" in n or "Haftalik" in n:
        return "weekly"
    if "Günlük" in n or "Gunluk" in n:
        return "daily"
    d = details or ""
    if re.search(r"\bhaftalık\b", d, re.IGNORECASE):
        return "weekly"
    return "monthly"


def _source_url(slug: str, row_index: int, name: str, price: Decimal) -> str:
    stem = f"{slug}|{row_index}|{name}|{price}"
    h = hashlib.sha1(stem.encode("utf-8")).hexdigest()[:16]
    u = f"csv-import:{slug}:{row_index}:{h}"
    return u[:500]


def _truncate(s: str, max_len: int) -> str:
    if len(s) <= max_len:
        return s
    return s[:max_len]


async def _clear_plans(session) -> None:
    await session.execute(delete(TariffPrice))
    await session.execute(delete(PlanHiddenCost))
    await session.execute(delete(Plan))


async def _ensure_operators(session, csv_path: Path) -> dict[str, Operator]:
    """slug -> Operator"""
    with csv_path.open(encoding="utf-8-sig", newline="") as f:
        reader = csv.DictReader(f)
        display_names: set[str] = set()
        for row in reader:
            op = _clean_str(row.get(COL_OPERATOR))
            if op:
                display_names.add(op)

    by_slug: dict[str, Operator] = {}
    for display in sorted(display_names):
        slug, canon_name = operator_slug_and_name(display)
        result = await session.execute(select(Operator).where(Operator.slug == slug))
        existing = result.scalar_one_or_none()
        if existing:
            existing.name = canon_name
            existing.is_active = True
            by_slug[slug] = existing
        else:
            op = Operator(slug=slug, name=canon_name, logo_url=None, is_active=True)
            session.add(op)
            by_slug[slug] = op

    await session.flush()
    return by_slug


async def import_csv(csv_path: Path, *, clear_existing: bool) -> int:
    if not csv_path.is_file():
        raise FileNotFoundError(f"CSV bulunamadi: {csv_path}")

    imported = 0
    async with async_session() as session:
        try:
            if clear_existing:
                await _clear_plans(session)

            operators = await _ensure_operators(session, csv_path)

            with csv_path.open(encoding="utf-8-sig", newline="") as f:
                reader = csv.DictReader(f)
                if not reader.fieldnames:
                    raise ValueError("CSV baslik satiri okunamadi")
                for idx, row in enumerate(reader, start=1):
                    name = _clean_str(row.get(COL_PACKAGE))
                    if not name:
                        continue

                    op_display = _clean_str(row.get(COL_OPERATOR)) or "Bilinmiyor"
                    slug, _ = operator_slug_and_name(op_display)
                    operator = operators.get(slug)
                    if operator is None:
                        result = await session.execute(select(Operator).where(Operator.slug == slug))
                        operator = result.scalar_one_or_none()
                        if operator is None:
                            operator = Operator(
                                slug=slug,
                                name=op_display,
                                logo_url=None,
                                is_active=True,
                            )
                            session.add(operator)
                            await session.flush()
                        operators[slug] = operator

                    data_gb, unlimited_from_name = _parse_data_gb(
                        row.get(COL_AMOUNT),
                        row.get(COL_UNIT),
                        name,
                    )
                    details = _clean_str(row.get(COL_DETAILS))
                    minutes, sms = _parse_minutes_sms(details)
                    price = _to_decimal_price(row.get(COL_PRICE))
                    if is_blacklisted_plan(name, price):
                        continue
                    contract = _parse_contract_months(
                        _clean_str(row.get(COL_TAAHHUT)),
                        _clean_str(row.get(COL_TAAHHUT_STATUS)),
                    )
                    ptype = _plan_type(_clean_str(row.get(COL_PRODUCT_TYPE)))
                    billing = _billing_period(name, details)

                    desc_parts = [
                        p
                        for p in [
                            details,
                            _clean_str(row.get(COL_TAAHHUT)),
                            _clean_str(row.get(COL_PRODUCT_TYPE)),
                        ]
                        if p
                    ]
                    description = " | ".join(desc_parts) if desc_parts else None

                    is_unlimited_data = unlimited_from_name or (
                        details is not None
                        and "SINIRSIZ" in details.upper()
                        and "GB" in details.upper()
                    )

                    data_gb, minutes, sms, is_unlimited_data = apply_tt_plan_data_overrides(
                        operator_name=op_display,
                        plan_name=name,
                        price=price,
                        data_gb=data_gb,
                        minutes=minutes,
                        sms=sms,
                        is_unlimited_data=is_unlimited_data,
                    )

                    plan = Plan(
                        operator_id=operator.id,
                        name=_truncate(name, 255),
                        description=description,
                        plan_type=_truncate(ptype, 20),
                        target_audience="standart",
                        data_gb=data_gb,
                        is_unlimited_data=is_unlimited_data
                        or (data_gb is None and "TB" in name.upper()),
                        minutes=minutes,
                        sms=sms,
                        base_price=price,
                        first_month_discount=Decimal("0"),
                        setup_fee=Decimal("0"),
                        cancellation_fee=Decimal("0"),
                        contract_months=contract,
                        billing_period=_truncate(billing, 10),
                        valid_until=datetime.now(UTC) + timedelta(days=365),
                        source_url=_source_url(slug, idx, name, price),
                        is_active=True,
                    )
                    session.add(plan)
                    imported += 1

            await session.commit()
        except Exception:
            await session.rollback()
            raise

    return imported


async def _async_main() -> int:
    parser = argparse.ArgumentParser(description="CSV tarifelerini veritabanina aktar")
    parser.add_argument(
        "--csv",
        type=Path,
        default=DEFAULT_CSV,
        help=f"CSV dosya yolu (varsayilan: {DEFAULT_CSV})",
    )
    parser.add_argument(
        "--no-clear",
        action="store_true",
        help="Mevcut planlari silmeden ekle (genelde onerilmez; source_url cakismasi riski)",
    )
    args = parser.parse_args()

    n = await import_csv(args.csv.expanduser().resolve(), clear_existing=not args.no_clear)
    print(f"Import tamam: {n} plan yazildi.")
    print(f"Kaynak: {args.csv}")
    return 0


def main() -> None:
    try:
        raise SystemExit(asyncio.run(_async_main()))
    except KeyboardInterrupt:
        raise SystemExit(130) from None


if __name__ == "__main__":
    main()
