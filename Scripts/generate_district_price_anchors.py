#!/usr/bin/env python3
"""Generate district_price_anchors.json — nationwide tiered ilçe çapaları."""

import json
import math
import os
import re
import unicodedata
from datetime import date
from typing import Optional

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADMIN_PATH = os.path.join(ROOT, "Lokus/Data/administrative_index.json")
CENTERS_PATH = os.path.join(ROOT, "Lokus/Data/district_centers.json")
OUT_PATH = os.path.join(ROOT, "Lokus/Data/district_price_anchors.json")
TCMB_PATH = os.path.join(ROOT, "Lokus/Data/tcmb_province_prices.json")
RAYIC_PATH = os.path.join(ROOT, "Lokus/Data/municipal_rayic_references.json")

MIN_MULTIPLIER = 0.55
MAX_MULTIPLIER = 2.80

# İlçe adı (normalize) → çarpan. Heuristik/rayiç sonrası uygulanır; lüks ↔ uygun fiyat ayrışması için.
NAMED_DISTRICT_MULTIPLIERS: dict[str, dict[str, float]] = {
    "istanbul": {
        "besiktas": 2.45, "sariyer": 2.35, "kadikoy": 2.15, "sisli": 2.05,
        "bakirkoy": 1.95, "uskudar": 1.85, "atasehir": 1.75, "beyoglu": 1.80,
        "fatih": 1.55, "maltepe": 1.45, "kartal": 1.35, "pendik": 1.20,
        "umraniye": 1.25, "beykoz": 1.70, "adalar": 2.20, "basaksehir": 1.30,
        "bahcelievler": 1.25, "kucukcekmece": 1.15, "avcilar": 1.05,
        "buyukcekmece": 1.00, "beylikduzu": 0.95, "esenyurt": 0.78,
        "sultangazi": 0.82, "sultanbeyli": 0.80, "sancaktepe": 0.88,
        "arnavutkoy": 0.85, "silivri": 0.80, "catalca": 0.72, "sile": 1.10,
        "gaziosmanpasa": 0.95, "eyupsultan": 1.15, "zeytinburnu": 1.20,
        "bagcilar": 0.92, "esenler": 0.85, "bayrampasa": 1.00,
    },
    "ankara": {
        "cankaya": 1.85, "yenimahalle": 1.25, "kecioren": 1.10, "mamak": 0.90,
        "etimesgut": 1.15, "sincan": 0.85, "altindag": 1.05, "pursaklar": 0.88,
        "golbasi": 1.20, "polatli": 0.75, "cubuk": 0.78,
    },
    "izmir": {
        "konak": 1.70, "karsiyaka": 1.75, "bornova": 1.35, "bayrakli": 1.25,
        "karabaglar": 1.05, "buca": 1.00, "cigli": 1.10, "gaziemir": 1.15,
        "balcova": 1.45, "narlidere": 1.55, "guzelbahce": 1.60, "seferihisar": 1.25,
        "urla": 1.70, "cesme": 2.10, "aliaga": 0.90, "bergama": 0.80,
    },
    "antalya": {
        "muratpasa": 1.65, "konyaalti": 1.85, "kepez": 1.05, "aksu": 0.95,
        "dosemealti": 1.15, "kumluca": 1.00, "alanya": 1.45, "manavgat": 1.20,
        "kas": 1.90, "kemer": 1.55,
    },
    "bursa": {
        "nilufer": 1.55, "osmangazi": 1.25, "yildirim": 0.95, "mudanya": 1.40,
        "gemlik": 1.05, "inegol": 0.90,
    },
    "mugla": {
        "bodrum": 2.40, "fethiye": 1.85, "marmaris": 1.90, "datca": 1.75,
        "milas": 1.15, "mentese": 1.20, "koycegiz": 1.25,
    },
    "aydin": {"kusadasi": 1.80, "didim": 1.55, "efeler": 1.15, "soke": 0.95},
    "balikesir": {"edremit": 1.35, "ayvalik": 1.55, "bandirma": 1.10, "erdek": 1.40},
    "tekirdag": {"suleymanpasa": 1.15, "corlu": 1.05, "cerkezkoy": 0.95, "marmaraereglisi": 1.25},
    "kocaeli": {"izmit": 1.25, "gebze": 1.15, "golcuk": 1.10, "basiskele": 1.20, "karamursel": 1.05},
    "adana": {"seyhan": 1.35, "cukurova": 1.45, "yuregir": 0.95, "saricam": 1.05},
    "mersin": {"yenisehir": 1.40, "mezitli": 1.35, "toroslar": 1.05, "akdeniz": 1.10, "erdemli": 1.20},
    "gaziantep": {"sehitkamil": 1.30, "sahinbey": 1.20, "nizip": 0.85},
    "konya": {"selcuklu": 1.25, "meram": 1.20, "karatay": 1.10},
    "eskisehir": {"odunpazari": 1.25, "tepebasi": 1.30},
    "trabzon": {"ortahisar": 1.25, "akcaabat": 1.05, "yomra": 1.10},
    "samsun": {"ilkadin": 1.20, "atakum": 1.30, "canik": 1.00},
}

PROVINCE_CAPITALS = {
    1: (37.0000, 35.3213), 2: (37.7648, 38.2786), 3: (38.7507, 30.5567),
    4: (39.7191, 43.0503), 5: (40.6499, 35.8353), 6: (39.9334, 32.8597),
    7: (36.8969, 30.7133), 8: (41.1828, 41.8183), 9: (37.8560, 27.8416),
    10: (39.6484, 27.8826), 11: (40.1501, 29.9831), 12: (38.8853, 40.4983),
    13: (38.4006, 42.1095), 14: (40.7395, 31.6081), 15: (37.7203, 30.2908),
    16: (40.1885, 29.0610), 17: (40.1553, 26.4142), 18: (40.6013, 33.6134),
    19: (40.5506, 34.9556), 20: (37.7765, 29.0864), 21: (37.9144, 40.2306),
    22: (41.6771, 26.5557), 23: (38.6810, 39.2264), 24: (39.7500, 39.5000),
    25: (39.9043, 41.2679), 26: (39.7767, 30.5206), 27: (37.0662, 37.3833),
    28: (40.9128, 38.3895), 29: (40.4603, 39.4814), 30: (37.5744, 43.7408),
    31: (36.4018, 36.3498), 32: (37.7648, 30.5566), 33: (36.8121, 34.6415),
    34: (41.0082, 28.9784), 35: (38.4237, 27.1428), 36: (40.6013, 43.0975),
    37: (41.3887, 33.7827), 38: (38.7312, 35.4787), 39: (41.7333, 27.2167),
    40: (39.1425, 34.1709), 41: (40.8533, 29.8815), 42: (37.8667, 32.4833),
    43: (39.4167, 29.9833), 44: (38.3552, 38.3095), 45: (38.6191, 27.4289),
    46: (37.5858, 36.9371), 47: (37.3212, 40.7245), 48: (37.2153, 28.3636),
    49: (38.7432, 41.5065), 50: (38.6244, 34.7239), 51: (37.9667, 34.6833),
    52: (40.9839, 37.8764), 53: (41.0201, 40.5234), 54: (40.7569, 30.3781),
    55: (41.2867, 36.3300), 56: (37.9333, 41.9500), 57: (42.0267, 35.1550),
    58: (39.7477, 37.0179), 59: (40.9780, 27.5110), 60: (40.3167, 36.5500),
    61: (41.0015, 39.7178), 62: (39.1079, 39.5401), 63: (37.1591, 38.7969),
    64: (38.6823, 29.4082), 65: (38.4891, 43.4089), 66: (39.8181, 34.8147),
    67: (41.4564, 31.7987), 68: (38.3687, 34.0370), 69: (40.2552, 40.2249),
    70: (37.1759, 33.2287), 71: (39.8468, 33.5153), 72: (37.8812, 41.1351),
    73: (37.5164, 42.4611), 74: (41.6344, 32.3375), 75: (41.1105, 42.7022),
    76: (40.9128, 43.8808), 77: (40.6500, 29.2667), 78: (41.2061, 32.6204),
    79: (36.7161, 37.1150), 80: (37.0742, 36.2478), 81: (40.8438, 31.1565),
}

DISTRICT_COORD_OVERRIDES = {
    "istanbul|esenyurt": (41.0300, 28.6750),
    "istanbul|beylikduzu": (41.0020, 28.6420),
    "istanbul|basaksehir": (41.0930, 28.8020),
    "istanbul|buyukcekmece": (41.0212, 28.5850),
    "istanbul|kucukcekmece": (41.0027, 28.7784),
    "istanbul|silivri": (41.0733, 28.2467),
    "istanbul|arnavutkoy": (41.1867, 28.7422),
}


def normalize(text: str) -> str:
    text = text.lower().strip()
    text = unicodedata.normalize("NFKD", text)
    text = "".join(c for c in text if not unicodedata.combining(c))
    text = text.replace("ı", "i").replace("İ", "i")
    return re.sub(r"[^a-z0-9]+", "", text)


def haversine_km(a, b) -> float:
    lat1, lon1 = math.radians(a[0]), math.radians(a[1])
    lat2, lon2 = math.radians(b[0]), math.radians(b[1])
    dlat, dlon = lat2 - lat1, lon2 - lon1
    h = math.sin(dlat / 2) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon / 2) ** 2
    return 6371.0 * 2 * math.asin(math.sqrt(h))


def round_price(value: float) -> int:
    return int(round(value / 500) * 500)


def land_ratio(district: dict) -> float:
    nh = district.get("neighborhoodCount") or 0
    if nh >= 5:
        return 0.58
    if nh >= 1:
        return 0.45
    return 0.38


def district_distance_km(province: dict, district: dict, centers: dict) -> float:
    cap = PROVINCE_CAPITALS.get(province["plateNumber"])
    if not cap:
        return 35.0
    key = f"{normalize(province['name'])}|{normalize(district['name'])}"
    coord = DISTRICT_COORD_OVERRIDES.get(key)
    if not coord:
        center = centers.get(key)
        if center:
            coord = (center["lat"], center["lng"])
    if not coord:
        return 35.0
    return haversine_km(cap, coord)


def centrality_adjustment(km: float, is_metro: bool) -> float:
    if is_metro:
        if km <= 6:
            return 0.24
        if km <= 12:
            return 0.10
        if km <= 22:
            return 0.0
        if km <= 35:
            return -0.14
        return -0.24
    if km <= 10:
        return 0.16
    if km <= 35:
        return 0.04
    if km <= 70:
        return -0.08
    return -0.16


def district_multiplier(district: dict, province: dict, centers: dict) -> float:
    districts = province["districts"]
    factor = 1.0
    is_metro = bool(province.get("isMetropolitan"))

    total_pop = sum(d.get("population") or 0 for d in districts)
    pop = district.get("population") or 0
    if total_pop > 0 and pop > 0:
        share = pop / total_pop
        factor += min(share * 2.4, 0.28)

    nh = district.get("neighborhoodCount") or 0
    if nh >= 25:
        factor += 0.10
    elif nh >= 15:
        factor += 0.07
    elif nh >= 8:
        factor += 0.04
    elif nh >= 3:
        factor += 0.01
    else:
        factor -= 0.10

    villages = district.get("villageCount") or 0
    if villages > 18 and nh < 3:
        factor -= 0.20

    if is_metro:
        factor += 0.04

    area = district.get("areaKm2")
    if pop > 0 and area and area > 5:
        density = pop / area
        if density > 2_500:
            factor += 0.10
        elif density > 1_000:
            factor += 0.06
        elif density > 400:
            factor += 0.02
        elif density < 60:
            factor -= 0.14
        elif density < 120:
            factor -= 0.06

    km = district_distance_km(province, district, centers)
    factor += centrality_adjustment(km, is_metro)

    ranked = sorted(districts, key=lambda d: d.get("population") or 0, reverse=True)
    rank = next((i for i, d in enumerate(ranked) if d["id"] == district["id"]), len(ranked))
    if rank == 0 and km <= 25:
        factor += 0.06
    elif rank == 1 and km <= 20:
        factor += 0.03
    elif rank >= max(len(ranked) - 2, 1):
        factor -= 0.08

    return min(max(factor, MIN_MULTIPLIER), MAX_MULTIPLIER)


def normalize_multipliers(province: dict, districts: list, raw: dict[int, float]) -> dict[int, float]:
    """Nüfus ağırlıklı il ortalaması = 1.0 — il geneli TCMB ile uyumlu."""
    total_pop = sum(d.get("population") or 0 for d in districts)
    if total_pop <= 0:
        mean = sum(raw.values()) / max(len(raw), 1)
    else:
        mean = sum(raw[d["id"]] * (d.get("population") or 0) for d in districts) / total_pop
    if mean <= 0:
        mean = 1.0
    return {
        district_id: min(max(value / mean, MIN_MULTIPLIER), MAX_MULTIPLIER)
        for district_id, value in raw.items()
    }


def province_base_price(province: dict, tcmb: Optional[dict]) -> float:
    if tcmb:
        entry = tcmb.get("provinces", {}).get(str(province["plateNumber"]))
        if entry:
            return entry["housePricePerM2"]
    return province.get("avgHousePrice") or 30_000


def load_rayic_multipliers() -> dict[int, float]:
    if not os.path.exists(RAYIC_PATH):
        return {}
    with open(RAYIC_PATH, encoding="utf-8") as f:
        data = json.load(f)
    out: dict[int, float] = {}
    for entry in data.get("districts", {}).values():
        out[int(entry["districtId"])] = float(entry["rayicMultiplier"])
    return out


def blend_with_official_rayic(raw: dict[int, float], rayic: dict[int, float]) -> dict[int, float]:
    """Revaçlı ilçelerde resmi rayiç çarpanını tier profiline karıştır."""
    blended = dict(raw)
    for district_id, rayic_mult in rayic.items():
        heuristic = raw.get(district_id, 1.0)
        if rayic_mult >= 1.18:
            blended[district_id] = heuristic * 0.25 + rayic_mult * 0.75
        elif rayic_mult >= 1.08:
            blended[district_id] = heuristic * 0.40 + rayic_mult * 0.60
        elif rayic_mult <= 0.88:
            blended[district_id] = heuristic * 0.55 + rayic_mult * 0.45
    return blended


def apply_named_multipliers(province: dict, raw: dict[int, float]) -> dict[int, float]:
    """İsim bazlı prestij/uygun fiyat katmanlarını uygula (Türkiye geneli)."""
    p = normalize(province["name"])
    named = NAMED_DISTRICT_MULTIPLIERS.get(p)
    if not named:
        return raw
    out = dict(raw)
    for district in province["districts"]:
        key = normalize(district["name"])
        if key in named:
            out[district["id"]] = named[key]
    return out


def main() -> None:
    with open(ADMIN_PATH, encoding="utf-8") as f:
        admin = json.load(f)
    with open(CENTERS_PATH, encoding="utf-8") as f:
        centers = json.load(f).get("centers", {})

    tcmb = None
    if os.path.exists(TCMB_PATH):
        with open(TCMB_PATH, encoding="utf-8") as f:
            tcmb = json.load(f)

    rayic_mults = load_rayic_multipliers()

    anchors = {}
    for province in admin["provinces"]:
        base = province_base_price(province, tcmb)
        districts = province["districts"]
        raw_mults = {
            district["id"]: district_multiplier(district, province, centers)
            for district in districts
        }
        raw_mults = blend_with_official_rayic(raw_mults, rayic_mults)
        # İsim katmanı: normalize sonrası ezilmesin diye doğrudan çarpan olarak yazılır.
        named = apply_named_multipliers(province, {})
        if named:
            # Heuristik normalize + isim override karışımı
            normalized = normalize_multipliers(province, districts, raw_mults)
            for district in districts:
                did = district["id"]
                if did in named:
                    normalized[did] = min(max(named[did], MIN_MULTIPLIER), MAX_MULTIPLIER)
        else:
            normalized = normalize_multipliers(province, districts, raw_mults)

        for district in districts:
            mult = normalized[district["id"]]
            house = round_price(base * mult)
            ratio = land_ratio(district)
            land = round_price(house * ratio)
            anchors[str(district["id"])] = {
                "districtName": district["name"],
                "provinceName": province["name"],
                "housePricePerM2": house,
                "landPricePerM2": land,
                "landRatio": ratio,
                "sourceMultiplier": round(mult, 3),
            }

    payload = {
        "version": date.today().strftime("%Y-%m"),
        "lastUpdated": date.today().isoformat(),
        "source": "Lokus Endeks — TCMB il ort. × prestij katmanı + rayiç (nüfus ort.=1.0)",
        "anchors": anchors,
    }

    with open(OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, indent=2)
        f.write("\n")

    print(f"Wrote {len(anchors)} anchors to {OUT_PATH}")


if __name__ == "__main__":
    main()
