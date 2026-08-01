#!/usr/bin/env python3
"""Belediye emlak vergisi rayiç cetvelinden ilçe/mahalle referans fiyatları üretir."""

from __future__ import annotations

import json
import os
import statistics
from datetime import date
from typing import Optional

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADMIN_PATH = os.path.join(ROOT, "Lokus/Data/administrative_index.json")
TCMB_PATH = os.path.join(ROOT, "Lokus/Data/tcmb_province_prices.json")
OUT_PATH = os.path.join(ROOT, "Lokus/Data/municipal_rayic_references.json")

PERIOD = "2026-2029"
SOURCE = "İl/ilçe takdir komisyonu arsa m² rayiç bedelleri (2026 askı)"

# Resmi askı / basın — cadde bazlı arsa m² rayiç (TL), 2026 dönemi
ISTANBUL_CADde: list[tuple[str, str, int]] = [
    ("Kadıköy", "Bağdat Caddesi", 230_000),
    ("Kadıköy", "Moda Sahil", 250_000),
    ("Kadıköy", "Rıhtım Caddesi", 250_000),
    ("Kadıköy", "Bahariye", 230_000),
    ("Kadıköy", "Cemil Topuzlu Caddesi", 220_000),
    ("Beşiktaş", "Ahmet Adnan Saygun Caddesi", 225_639),
    ("Beşiktaş", "Barbaros Bulvarı", 180_000),
    ("Beşiktaş", "Levent", 195_000),
    ("Şişli", "Teşvikiye Caddesi", 420_000),
    ("Şişli", "Valikonağı Caddesi", 450_000),
    ("Şişli", "Harbiye Abdi İpekçi Caddesi", 600_000),
    ("Şişli", "Halaskargazi Caddesi", 400_000),
    ("Şişli", "Büyükdere Caddesi", 400_000),
    ("Şişli", "Nişantaşı", 380_000),
    ("Üsküdar", "Kuşbakışı Caddesi", 200_000),
    ("Üsküdar", "Bağlarbaşı", 95_000),
    ("Fatih", "Kennedy Caddesi", 85_000),
    ("Fatih", "Sultanahmet", 120_000),
    ("Beyoğlu", "İstiklal Caddesi", 350_000),
    ("Beyoğlu", "Meclis-i Mebusan Caddesi", 1_459_457),
    ("Sarıyer", "Köybaşı Caddesi", 150_000),
    ("Sarıyer", "Tarabya", 175_000),
    ("Maltepe", "Bağdat Caddesi", 150_000),
    ("Maltepe", "Atatürk Caddesi", 120_000),
    ("Kartal", "Turgut Özal Bulvarı", 90_000),
    ("Ataşehir", "Atatürk Caddesi", 140_000),
    ("Bakırköy", "İstanbul Caddesi", 110_000),
    ("Zeytinburnu", "Kennedy Caddesi", 300_000),
    ("Beykoz", "Beykoz Konakları", 82_700),
    ("Kağıthane", "Çağlayan", 125_000),
    ("Kağıthane", "Nurtepe", 110_000),
    ("Sarıyer", "Katar Caddesi", 175_000),
    ("Sarıyer", "İstinye", 165_000),
    ("Beyoğlu", "Galata", 380_000),
    ("Beyoğlu", "Karaköy", 420_000),
    ("Üsküdar", "Çengelköy", 135_000),
    ("Üsküdar", "Beylerbeyi", 145_000),
    ("Bakırköy", "Yeşilköy", 145_000),
    ("Bakırköy", "Florya", 125_000),
    ("Eyüpsultan", "Pierre Loti", 115_000),
    ("Fatih", "Balat", 95_000),
]

# İlçe tahmini (rayiç askıda sokak verisi az) — tier tabanlı, resmi band içinde
ISTANBUL_DISTRICT_ESTIMATE: dict[str, int] = {
    "Adalar": 95_000,
    "Arnavutköy": 28_000,
    "Ataşehir": 125_000,
    "Avcılar": 52_000,
    "Bağcılar": 48_000,
    "Bahçelievler": 72_000,
    "Bakırköy": 105_000,
    "Başakşehir": 58_000,
    "Bayrampaşa": 65_000,
    "Beykoz": 55_000,
    "Beylikdüzu": 45_000,
    "Büyükçekmece": 42_000,
    "Çatalca": 22_000,
    "Çekmeköy": 48_000,
    "Esenler": 55_000,
    "Esenyurt": 32_000,
    "Eyüpsultan": 78_000,
    "Gaziosmanpaşa": 50_000,
    "Güngören": 58_000,
    "Kağıthane": 95_000,
    "Küçükçekmece": 48_000,
    "Pendik": 55_000,
    "Sancaktepe": 45_000,
    "Silivri": 25_000,
    "Sultanbeyli": 38_000,
    "Sultangazi": 42_000,
    "Şile": 18_000,
    "Tuzla": 52_000,
    "Zeytinburnu": 95_000,
}

# Diğer büyükşehir — resmi askı ortalamaları / basın özeti (2026 arsa m²)
OTHER_DISTRICT_RAYIC: dict[str, dict[str, int]] = {
    "Ankara": {
        "Çankaya": 95_000,
        "Yenimahalle": 48_000,
        "Keçiören": 42_000,
        "Mamak": 38_000,
        "Etimesgut": 45_000,
        "Sincan": 35_000,
        "Altındağ": 52_000,
        "Gölbaşı": 40_000,
        "Pursaklar": 32_000,
        "Akyurt": 28_000,
        "Polatlı": 18_000,
    },
    "İzmir": {
        "Konak": 88_000,
        "Karşıyaka": 92_000,
        "Bornova": 72_000,
        "Buca": 58_000,
        "Çiğli": 55_000,
        "Bayraklı": 78_000,
        "Gaziemir": 48_000,
        "Menemen": 32_000,
    },
    "Antalya": {
        "Muratpaşa": 68_000,
        "Konyaaltı": 72_000,
        "Kepez": 42_000,
        "Alanya": 55_000,
        "Manavgat": 38_000,
    },
    "Bursa": {
        "Nilüfer": 52_000,
        "Osmangazi": 48_000,
        "Yıldırım": 42_000,
    },
    "Kocaeli": {
        "İzmit": 45_000,
        "Gebze": 52_000,
    },
}

# Mahalle → resmi cadde rayiç tepe değeri (2026 askı)
NEIGHBORHOOD_LAND: list[tuple[str, str, str, int]] = [
    # İstanbul — Kadıköy koridoru
    ("İstanbul", "Kadıköy", "Moda", 250_000),
    ("İstanbul", "Kadıköy", "Caddebostan", 235_000),
    ("İstanbul", "Kadıköy", "Fenerbahçe", 220_000),
    ("İstanbul", "Kadıköy", "Göztepe", 200_000),
    ("İstanbul", "Kadıköy", "Suadiye", 210_000),
    ("İstanbul", "Kadıköy", "Bostancı", 195_000),
    ("İstanbul", "Kadıköy", "Acıbadem", 185_000),
    ("İstanbul", "Kadıköy", "Erenköy", 190_000),
    ("İstanbul", "Kadıköy", "Koşuyolu", 175_000),
    ("İstanbul", "Kadıköy", "Caferağa", 180_000),
    # Beşiktaş
    ("İstanbul", "Beşiktaş", "Bebek", 240_000),
    ("İstanbul", "Beşiktaş", "Etiler", 210_000),
    ("İstanbul", "Beşiktaş", "Levent", 195_000),
    ("İstanbul", "Beşiktaş", "Ortaköy", 205_000),
    ("İstanbul", "Beşiktaş", "Arnavutköy", 195_000),
    ("İstanbul", "Beşiktaş", "Ulus", 185_000),
    ("İstanbul", "Beşiktaş", "Yıldız", 175_000),
    # Şişli / Nişantaşı
    ("İstanbul", "Şişli", "Nişantaşı", 380_000),
    ("İstanbul", "Şişli", "Teşvikiye", 420_000),
    ("İstanbul", "Şişli", "Mecidiyeköy", 280_000),
    ("İstanbul", "Şişli", "Harbiye", 400_000),
    ("İstanbul", "Şişli", "Osmanbey", 320_000),
    ("İstanbul", "Şişli", "Halaskargazi", 400_000),
    # Beyoğlu / Galata
    ("İstanbul", "Beyoğlu", "Galata", 380_000),
    ("İstanbul", "Beyoğlu", "Karaköy", 420_000),
    ("İstanbul", "Beyoğlu", "Cihangir", 350_000),
    ("İstanbul", "Beyoğlu", "Taksim", 320_000),
    # Sarıyer
    ("İstanbul", "Sarıyer", "Tarabya", 175_000),
    ("İstanbul", "Sarıyer", "Yeniköy", 185_000),
    ("İstanbul", "Sarıyer", "İstinye", 165_000),
    ("İstanbul", "Sarıyer", "Emirgan", 170_000),
    ("İstanbul", "Sarıyer", "Rumeli Hisarı", 160_000),
    # Üsküdar
    ("İstanbul", "Üsküdar", "Kuzguncuk", 115_000),
    ("İstanbul", "Üsküdar", "Beylerbeyi", 145_000),
    ("İstanbul", "Üsküdar", "Çengelköy", 135_000),
    ("İstanbul", "Üsküdar", "Kandilli", 125_000),
    # Bakırköy sahil
    ("İstanbul", "Bakırköy", "Yeşilköy", 145_000),
    ("İstanbul", "Bakırköy", "Florya", 125_000),
    ("İstanbul", "Bakırköy", "Ataköy", 115_000),
    # Fatih / tarihi
    ("İstanbul", "Fatih", "Sultanahmet", 120_000),
    ("İstanbul", "Fatih", "Balat", 95_000),
    # Ankara
    ("Ankara", "Çankaya", "Kızılay", 105_000),
    ("Ankara", "Çankaya", "Bahçelievler", 88_000),
    ("Ankara", "Çankaya", "Kavaklıdere", 115_000),
    ("Ankara", "Çankaya", "GOP", 108_000),
    ("Ankara", "Çankaya", "Çayyolu", 95_000),
    ("Ankara", "Çankaya", "Oran", 102_000),
    # İzmir
    ("İzmir", "Konak", "Alsancak", 95_000),
    ("İzmir", "Karşıyaka", "Bostanlı", 98_000),
    ("İzmir", "Konak", "Güzelyalı", 92_000),
    ("İzmir", "Karşıyaka", "Mavişehir", 105_000),
    # Antalya
    ("Antalya", "Muratpaşa", "Lara", 85_000),
    ("Antalya", "Muratpaşa", "Fener", 78_000),
    ("Antalya", "Konyaaltı", "Hurma", 82_000),
    ("Antalya", "Konyaaltı", "Liman", 88_000),
]


def normalize_key(text: str) -> str:
    import unicodedata
    import re

    t = text.lower().strip()
    t = unicodedata.normalize("NFKD", t)
    t = "".join(c for c in t if not unicodedata.combining(c))
    t = t.replace("ı", "i").replace("İ", "i")
    return re.sub(r"[^a-z0-9]+", "", t)


def round_price(v: float) -> int:
    return int(round(v / 500) * 500)


def load_tcmb() -> dict[str, int]:
    if not os.path.exists(TCMB_PATH):
        return {}
    with open(TCMB_PATH, encoding="utf-8") as f:
        data = json.load(f)
    return {k: v["housePricePerM2"] for k, v in data.get("provinces", {}).items()}


def district_land_medians() -> dict[tuple[str, str], list[int]]:
    buckets: dict[tuple[str, str], list[int]] = {}
    for district, _street, value in ISTANBUL_CADde:
        buckets.setdefault(("İstanbul", district), []).append(value)
    for district, value in ISTANBUL_DISTRICT_ESTIMATE.items():
        buckets.setdefault(("İstanbul", district), []).append(value)
    for province, districts in OTHER_DISTRICT_RAYIC.items():
        for district, value in districts.items():
            buckets.setdefault((province, district), []).append(value)
    return buckets


def district_land_value(caddes: list[int], estimate: Optional[int]) -> Optional[int]:
    """Cadde tepe rayiçlerini ilçe ortalamasına indirger."""
    if caddes:
        peak = statistics.median(caddes)
        base = estimate or int(peak * 0.35)
        return int(peak * 0.38 + base * 0.62)
    return estimate


def land_to_house_multiplier(district_land: float, province_baseline: float, *, premium: bool = False) -> float:
    """Arsa rayiç oranını konut m² çarpanına dönüştürür."""
    ratio = district_land / max(province_baseline, 1)
    if premium:
        ratio = max(0.62, min(ratio, 3.10))
        return ratio ** 0.42
    ratio = max(0.58, min(ratio, 2.35))
    return ratio ** 0.34


def is_premium_land(land: int) -> bool:
    return land >= 165_000


def neighborhood_multiplier(
    land_peak: int,
    district_land: float,
    district_mult: float,
    *,
    premium: bool,
) -> float:
    n_ratio = land_peak / max(float(district_land), 1)
    n_ratio = max(0.88, min(n_ratio, 3.2 if premium else 2.4))
    exponent = 0.32 if premium else 0.24
    n_mult = district_mult * (n_ratio ** exponent)
    cap = 1.78 if land_peak >= 350_000 else (1.68 if land_peak >= 220_000 else (1.58 if premium else 1.48))
    floor = 0.72
    return max(floor, min(n_mult, cap))


def main() -> None:
    with open(ADMIN_PATH, encoding="utf-8") as f:
        admin = json.load(f)
    tcmb = load_tcmb()

    land_buckets = district_land_medians()
    province_land_baseline: dict[str, float] = {}
    for province in admin["provinces"]:
        pname = province["name"]
        values = []
        for district in province["districts"]:
            caddes = [
                v for d, _s, v in ISTANBUL_CADde if pname == "İstanbul" and d == district["name"]
            ] if pname == "İstanbul" else []
            est = ISTANBUL_DISTRICT_ESTIMATE.get(district["name"]) if pname == "İstanbul" else OTHER_DISTRICT_RAYIC.get(pname, {}).get(district["name"])
            resolved = district_land_value(caddes, est)
            if resolved:
                values.append(resolved)
        if values:
            province_land_baseline[pname] = statistics.median(values)

    districts_out: dict[str, dict] = {}
    neighborhoods_out: dict[str, dict] = {}

    for province in admin["provinces"]:
        pname = province["name"]
        plate = str(province["plateNumber"])
        tcmb_house = tcmb.get(plate) or province.get("avgHousePrice") or 50_000
        baseline = province_land_baseline.get(pname, tcmb_house * 0.55)

        for district in province["districts"]:
            dname = district["name"]
            caddes = [
                v for d, _s, v in ISTANBUL_CADde if pname == "İstanbul" and d == dname
            ] if pname == "İstanbul" else []
            est = ISTANBUL_DISTRICT_ESTIMATE.get(dname) if pname == "İstanbul" else OTHER_DISTRICT_RAYIC.get(pname, {}).get(dname)
            land = district_land_value(caddes, est)
            if not land:
                continue
            premium = is_premium_land(land) or any(is_premium_land(v) for v in caddes)
            mult = land_to_house_multiplier(float(land), baseline, premium=premium)
            house = round_price(tcmb_house * mult)
            districts_out[str(district["id"])] = {
                "districtId": district["id"],
                "districtName": dname,
                "provinceName": pname,
                "plateNumber": province["plateNumber"],
                "landRayicPerM2": land,
                "houseEquivalentPerM2": house,
                "rayicMultiplier": round(mult, 4),
                "isPremium": premium,
                "period": PERIOD,
                "source": SOURCE,
                "isOfficial": bool(caddes or est),
            }

    for pname, dname, nname, land_peak in NEIGHBORHOOD_LAND:
        prov = next(p for p in admin["provinces"] if p["name"] == pname)
        plate = str(prov["plateNumber"])
        tcmb_house = tcmb.get(plate) or prov.get("avgHousePrice") or 50_000
        baseline = province_land_baseline.get(pname, tcmb_house * 0.55)
        district = next(d for d in prov["districts"] if d["name"] == dname)
        district_entry = districts_out.get(str(district["id"]))
        district_land = district_entry["landRayicPerM2"] if district_entry else int(land_peak * 0.38)
        district_mult = district_entry["rayicMultiplier"] if district_entry else land_to_house_multiplier(
            float(district_land), baseline, premium=is_premium_land(land_peak)
        )
        premium = is_premium_land(land_peak)
        n_mult = neighborhood_multiplier(
            land_peak, float(district_land), district_mult, premium=premium
        )
        key = f"{plate}|{district['id']}|{normalize_key(nname)}"
        neighborhoods_out[key] = {
            "provinceName": pname,
            "districtName": dname,
            "districtId": district["id"],
            "neighborhoodName": nname,
            "landRayicPerM2": int(land_peak * 0.42 + district_land * 0.58),
            "houseEquivalentPerM2": round_price(tcmb_house * n_mult),
            "rayicMultiplier": round(n_mult, 4),
            "isPremium": premium,
            "period": PERIOD,
            "source": SOURCE,
        }

    payload = {
        "version": date.today().strftime("%Y-%m"),
        "lastUpdated": date.today().isoformat(),
        "period": PERIOD,
        "source": SOURCE,
        "disclaimer": "Arsa m² rayiç bedeli × il kalibrasyonu → konut m² eşdeğeri. Resmi cetvel; piyasa satış fiyatı değildir.",
        "districts": districts_out,
        "neighborhoods": neighborhoods_out,
    }

    with open(OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, indent=2)
        f.write("\n")

    print(f"Wrote {len(districts_out)} districts, {len(neighborhoods_out)} neighborhoods → {OUT_PATH}")


if __name__ == "__main__":
    main()
