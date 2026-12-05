"""TCMB EVDS3 — Konut birim fiyatları (ücretsiz resmi kaynak)."""

from __future__ import annotations

import asyncio
from datetime import datetime, timedelta, timezone
from typing import Any

import httpx

from config import settings

EVDS3_BASE = "https://evds3.tcmb.gov.tr/igmevdsms-dis/"
UNIT_PRICE_GROUP = "bie_birimfiyat"
KFE_GROUP = "bie_kfe"

# Plaka → EVDS alan soneki (TP_BIRIMFIYAT_*)
PLATE_TO_FIELD_SUFFIX: dict[int, str] = {
    1: "ADANA", 2: "ADIYAMAN", 3: "AFYON", 4: "AGRI", 5: "AMASYA", 6: "ANK",
    7: "ANTALYA", 8: "ARTVIN", 9: "AYDIN", 10: "BALIKESIR", 11: "BILECIK",
    12: "BINGOL", 13: "BITLIS", 14: "BOLU", 15: "BURDUR", 16: "BURSA",
    17: "CANAKKALE", 18: "CANKIRI", 19: "CORUM", 20: "DENIZLI", 21: "DIYARBAKIR",
    22: "EDIRNE", 23: "ELAZIG", 24: "ERZINCAN", 25: "ERZURUM", 26: "ESKISEHIR",
    27: "ANTEP", 28: "GIRESUN", 29: "GUMUSHANE", 30: "HAKKARI", 31: "HATAY",
    32: "ISPARTA", 33: "MERSIN", 34: "IST", 35: "IZM", 36: "KARS", 37: "KASTAMONU",
    38: "KAYSERI", 39: "KIRKLARELI", 40: "KIRSEHIR", 41: "KOCAELI", 42: "KONYA",
    43: "KUTAHYA", 44: "MALATYA", 45: "MANISA", 46: "MARAS", 47: "MARDIN",
    48: "MUGLA", 49: "MUS", 50: "NEVSEHIR", 51: "NIGDE", 52: "ORDU", 53: "RIZE",
    54: "SAKARYA", 55: "SAMSUN", 56: "SIIRT", 57: "SINOP", 58: "SIVAS",
    59: "TEKIRDAG", 60: "TOKAT", 61: "TRABZON", 62: "TUNCELI", 63: "URFA",
    64: "USAK", 65: "VAN", 66: "YOZGAT", 67: "ZONGULDAK", 68: "AKSARAY",
    69: "BAYBURT", 70: "KARAMAN", 71: "KIRIKKALE", 72: "BATMAN", 73: "SIRNAK",
    74: "BARTIN", 75: "ARDAHAN", 76: "IGDIR", 77: "YALOVA", 78: "KARABUK",
    79: "KILIS", 80: "OSMANIYE", 81: "DUZCE",
}

PLATE_TO_NAME: dict[int, str] = {
    1: "Adana", 2: "Adıyaman", 3: "Afyonkarahisar", 4: "Ağrı", 5: "Amasya",
    6: "Ankara", 7: "Antalya", 8: "Artvin", 9: "Aydın", 10: "Balıkesir",
    11: "Bilecik", 12: "Bingöl", 13: "Bitlis", 14: "Bolu", 15: "Burdur",
    16: "Bursa", 17: "Çanakkale", 18: "Çankırı", 19: "Çorum", 20: "Denizli",
    21: "Diyarbakır", 22: "Edirne", 23: "Elazığ", 24: "Erzincan", 25: "Erzurum",
    26: "Eskişehir", 27: "Gaziantep", 28: "Giresun", 29: "Gümüşhane", 30: "Hakkâri",
    31: "Hatay", 32: "Isparta", 33: "Mersin", 34: "İstanbul", 35: "İzmir",
    36: "Kars", 37: "Kastamonu", 38: "Kayseri", 39: "Kırklareli", 40: "Kırşehir",
    41: "Kocaeli", 42: "Konya", 43: "Kütahya", 44: "Malatya", 45: "Manisa",
    46: "Kahramanmaraş", 47: "Mardin", 48: "Muğla", 49: "Muş", 50: "Nevşehir",
    51: "Niğde", 52: "Ordu", 53: "Rize", 54: "Sakarya", 55: "Samsun", 56: "Siirt",
    57: "Sinop", 58: "Sivas", 59: "Tekirdağ", 60: "Tokat", 61: "Trabzon",
    62: "Tunceli", 63: "Şanlıurfa", 64: "Uşak", 65: "Van", 66: "Yozgat",
    67: "Zonguldak", 68: "Aksaray", 69: "Bayburt", 70: "Karaman", 71: "Kırıkkale",
    72: "Batman", 73: "Şırnak", 74: "Bartın", 75: "Ardahan", 76: "Iğdır",
    77: "Yalova", 78: "Karabük", 79: "Kilis", 80: "Osmaniye", 81: "Düzce",
}

_cache: dict[str, Any] = {}
_cache_expiry: datetime | None = None
_cache_lock = asyncio.Lock()
CACHE_HOURS = 24


def is_configured() -> bool:
    return bool(settings.tcmb_evds_api_key)


def _field_for_plate(plate: int) -> str | None:
    suffix = PLATE_TO_FIELD_SUFFIX.get(plate)
    if not suffix:
        return None
    return f"TP_BIRIMFIYAT_{suffix}"


async def _fetch_datagroup(group: str, months_back: int = 24) -> list[dict[str, Any]]:
    if not settings.tcmb_evds_api_key:
        return []

    end = datetime.now(timezone.utc)
    start = end - timedelta(days=months_back * 31)
    url = (
        f"{EVDS3_BASE}datagroup={group}"
        f"&startDate={start.strftime('%d-%m-%Y')}"
        f"&endDate={end.strftime('%d-%m-%Y')}"
        f"&type=json"
    )
    headers = {"key": settings.tcmb_evds_api_key}

    async with httpx.AsyncClient(timeout=30.0) as client:
        response = await client.get(url, headers=headers)
        response.raise_for_status()
        payload = response.json()

    items = payload.get("items") if isinstance(payload, dict) else None
    return items if isinstance(items, list) else []


async def _load_unit_prices() -> list[dict[str, Any]]:
    global _cache_expiry
    async with _cache_lock:
        now = datetime.now(timezone.utc)
        if _cache.get("unit_prices") and _cache_expiry and now < _cache_expiry:
            return _cache["unit_prices"]

        rows = await _fetch_datagroup(UNIT_PRICE_GROUP)
        _cache["unit_prices"] = rows
        _cache_expiry = now + timedelta(hours=CACHE_HOURS)
        return rows


def _latest_value(rows: list[dict[str, Any]], field: str) -> tuple[float | None, str | None]:
    for row in reversed(rows):
        raw = row.get(field)
        period = row.get("Tarih")
        if raw is None:
            continue
        try:
            value = float(raw)
            if value > 0:
                return value, str(period) if period else None
        except (TypeError, ValueError):
            continue
    return None, None


async def get_province_unit_price(plate: int) -> dict[str, Any] | None:
    field = _field_for_plate(plate)
    if not field:
        return None

    rows = await _load_unit_prices()
    if not rows:
        return None

    value, period = _latest_value(rows, field)
    if value is not None:
        return {
            "plateNumber": plate,
            "provinceName": PLATE_TO_NAME.get(plate, str(plate)),
            "housePricePerM2": round(value),
            "period": period,
            "source": "TCMB EVDS — Konut Birim Fiyatları (ortanca m²)",
            "isOfficial": True,
            "field": field,
            "isInterpolated": False,
        }

    return await _interpolate_province_price(plate, rows, period_hint=period)


async def _interpolate_province_price(
    plate: int,
    rows: list[dict[str, Any]],
    period_hint: str | None,
) -> dict[str, Any] | None:
    """Doğrudan il verisi yoksa yakın iller + TR ortalaması ile tahmin."""
    if not rows:
        return None

    latest = rows[-1]
    period = period_hint or latest.get("Tarih") or "—"

    estimates: list[float] = []

    tr_value, _ = _latest_value(rows, "TP_BIRIMFIYAT_TR")
    if tr_value is not None:
        estimates.append(tr_value)

    target = PROVINCE_CENTROIDS.get(plate)
    if target:
        weighted_sum = 0.0
        weight_total = 0.0
        for other_plate, coord in PROVINCE_CENTROIDS.items():
            if other_plate == plate:
                continue
            suffix = PLATE_TO_FIELD_SUFFIX.get(other_plate)
            if not suffix:
                continue
            other_field = f"TP_BIRIMFIYAT_{suffix}"
            other_value, _ = _latest_value(rows, other_field)
            if other_value is None:
                continue
            dist = _haversine_km(target, coord)
            if dist < 0.5:
                continue
            weight = 1.0 / (dist * dist)
            weighted_sum += other_value * weight
            weight_total += weight
        if weight_total > 0:
            estimates.append(weighted_sum / weight_total)

    if not estimates:
        return None

    blended = sum(estimates) / len(estimates)
    return {
        "plateNumber": plate,
        "provinceName": PLATE_TO_NAME.get(plate, str(plate)),
        "housePricePerM2": round(blended / 500) * 500,
        "period": str(period),
        "source": "Yakın iller + piyasa ortalaması (tahmini)",
        "isOfficial": False,
        "isInterpolated": True,
    }


def _haversine_km(a: tuple[float, float], b: tuple[float, float]) -> float:
    import math

    lat1, lon1 = math.radians(a[0]), math.radians(a[1])
    lat2, lon2 = math.radians(b[0]), math.radians(b[1])
    dlat = lat2 - lat1
    dlon = lon2 - lon1
    h = math.sin(dlat / 2) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon / 2) ** 2
    return 6371.0 * 2 * math.asin(math.sqrt(h))


PROVINCE_CENTROIDS: dict[int, tuple[float, float]] = {
    1: (37.0, 35.32), 2: (37.76, 38.28), 3: (38.75, 30.56), 4: (39.72, 43.05),
    5: (40.65, 35.84), 6: (39.93, 32.86), 7: (36.90, 30.71), 8: (41.18, 41.82),
    9: (37.86, 27.84), 10: (39.65, 27.88), 11: (40.15, 29.98), 12: (38.89, 40.50),
    13: (38.40, 42.11), 14: (40.74, 31.61), 15: (37.72, 30.29), 16: (40.19, 29.06),
    17: (40.16, 26.41), 18: (40.60, 33.61), 19: (40.55, 34.96), 20: (37.78, 29.09),
    21: (37.91, 40.23), 22: (41.68, 26.56), 23: (38.68, 39.23), 24: (39.75, 39.50),
    25: (39.90, 41.27), 26: (39.78, 30.52), 27: (37.07, 37.38), 28: (40.91, 38.39),
    29: (40.46, 39.48), 30: (37.57, 43.74), 31: (36.40, 36.35), 32: (37.76, 30.56),
    33: (36.81, 34.64), 34: (41.01, 28.98), 35: (38.42, 27.14), 36: (40.60, 43.10),
    37: (41.39, 33.78), 38: (38.73, 35.48), 39: (41.73, 27.22), 40: (39.14, 34.17),
    41: (40.85, 29.88), 42: (37.87, 32.48), 43: (39.42, 29.98), 44: (38.36, 38.31),
    45: (38.62, 27.43), 46: (37.59, 36.94), 47: (37.32, 40.72), 48: (37.22, 28.36),
    49: (38.74, 41.51), 50: (38.62, 34.72), 51: (37.97, 34.68), 52: (40.98, 37.88),
    53: (41.02, 40.52), 54: (40.76, 30.38), 55: (41.29, 36.33), 56: (37.93, 41.95),
    57: (42.03, 35.16), 58: (39.75, 37.02), 59: (40.98, 27.51), 60: (40.32, 36.55),
    61: (41.00, 39.72), 62: (39.11, 39.54), 63: (37.16, 38.80), 64: (38.68, 29.41),
    65: (38.49, 43.41), 66: (39.82, 34.81), 67: (41.46, 31.80), 68: (38.37, 34.04),
    69: (40.26, 40.22), 70: (37.18, 33.23), 71: (39.85, 33.52), 72: (37.88, 41.14),
    73: (37.52, 42.46), 74: (41.63, 32.34), 75: (41.11, 42.70), 76: (40.91, 43.88),
    77: (40.65, 29.27), 78: (41.21, 32.62), 79: (36.72, 37.12), 80: (37.07, 36.25),
    81: (40.84, 31.16),
}


_kfe_cache: dict[str, Any] = {"timestamp": 0.0, "data": None}


async def get_national_kfe() -> dict[str, Any] | None:
    now = time.monotonic()
    if _kfe_cache["data"] is not None and (now - _kfe_cache["timestamp"]) < CACHE_TTL_SECONDS:
        return _kfe_cache["data"]

    rows = await _fetch_datagroup(KFE_GROUP, months_back=6)
    if not rows:
        return _kfe_cache["data"]
    value, period = _latest_value(rows, "TP_KFE_TR")
    if value is None:
        return _kfe_cache["data"]
    payload = {
        "indexValue": value,
        "baseYear": 2023,
        "period": period,
        "source": "TCMB EVDS — Konut Fiyat Endeksi (Türkiye)",
    }
    _kfe_cache["timestamp"] = now
    _kfe_cache["data"] = payload
    return payload
