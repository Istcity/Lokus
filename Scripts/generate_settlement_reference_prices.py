#!/usr/bin/env python3
"""
Türkiye mahalle/köy referans fiyatları — TurkiyeAPI + ilçe çapası + resmi rayiç.
Haftalık ETL ile settlement_reference_prices.json üretir.
Her yerleşim için 3 önceden hesaplanmış referans noktası + ortalama konut/arsa m².
"""

from __future__ import annotations

import json
import math
import os
import re
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
from datetime import date
from typing import Any, Optional

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "Lokus/Data")
ADMIN_PATH = os.path.join(DATA, "administrative_index.json")
ANCHORS_PATH = os.path.join(DATA, "district_price_anchors.json")
CENTERS_PATH = os.path.join(DATA, "district_centers.json")
RAYIC_PATH = os.path.join(DATA, "municipal_rayic_references.json")
OUT_PATH = os.path.join(DATA, "settlement_reference_prices.json")

API_BASE = "https://api.turkiyeapi.dev/v2"
COMPARABLE_COUNT = 3
REQUEST_DELAY = 0.12


def normalize(text: str) -> str:
    t = text.lower().strip()
    t = unicodedata.normalize("NFKD", t)
    t = "".join(c for c in t if not unicodedata.combining(c))
    t = t.replace("ı", "i").replace("İ", "i")
    return re.sub(r"[^a-z0-9]+", "", t)


def round_price(v: float) -> int:
    return int(round(v / 500) * 500)


def fetch_json(url: str, retries: int = 3) -> dict[str, Any]:
    for attempt in range(retries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "Lokus-ETL/1.0"})
            with urllib.request.urlopen(req, timeout=45) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError):
            if attempt + 1 == retries:
                raise
            time.sleep(0.5 * (attempt + 1))
    return {}


def fetch_all_settlements(district_id: int, kind: str) -> list[dict[str, Any]]:
    path = "neighborhoods" if kind == "neighborhood" else "villages"
    items: list[dict[str, Any]] = []
    offset = 0
    limit = 100
    while True:
        qs = urllib.parse.urlencode({
            "limit": limit,
            "offset": offset,
            "fields": "id,name,population",
        })
        url = f"{API_BASE}/districts/{district_id}/{path}?{qs}"
        payload = fetch_json(url)
        batch = payload.get("data") or []
        items.extend(batch)
        meta = payload.get("meta") or {}
        total = meta.get("total", len(items))
        offset += limit
        if offset >= total or not batch:
            break
        time.sleep(REQUEST_DELAY)
    return items


def load_rayic_lookup() -> dict[tuple[int, str], tuple[int, int]]:
    """districtId|normName -> (house, land)"""
    if not os.path.exists(RAYIC_PATH):
        return {}
    with open(RAYIC_PATH, encoding="utf-8") as f:
        data = json.load(f)
    out: dict[tuple[int, str], tuple[int, int]] = {}
    for entry in data.get("neighborhoods", {}).values():
        did = int(entry["districtId"])
        key = (did, normalize(entry["neighborhoodName"]))
        out[key] = (
            int(entry["houseEquivalentPerM2"]),
            round_price(entry["houseEquivalentPerM2"] * 0.58),
        )
    return out


def district_center_key(province_name: str, district_name: str) -> str:
    return f"{normalize(province_name)}|{normalize(district_name)}"


def settlement_coordinate(
    center_lat: float,
    center_lng: float,
    index: int,
    total: int,
    settlement_id: int,
) -> tuple[float, float]:
    """İlçe merkezi etrafında deterministik yerleşim noktası (km → derece)."""
    seed = (settlement_id * 2654435761) % 10000
    angle = index * 2.399963229728653 + seed * 0.0001
    radius_km = 0.25 + 4.2 * math.sqrt((index + 1) / max(total, 1))
    dlat = (radius_km / 111.0) * math.cos(angle)
    dlng = (radius_km / (111.0 * max(math.cos(math.radians(center_lat)), 0.25))) * math.sin(angle)
    return round(center_lat + dlat, 5), round(center_lng + dlng, 5)


def population_factor(pop: Optional[int], rank: int, total: int, is_village: bool) -> float:
    if total <= 1:
        percentile = 0.5
    else:
        percentile = 1.0 - (rank / (total - 1))
    factor = 0.90 + percentile * 0.18
    if is_village:
        pop = pop or 0
        village_scale = 0.70 + min(pop / 8000, 1.0) * 0.22
        factor *= village_scale
    return factor


def micro_variation(settlement_id: int, index: int) -> float:
    wave = math.sin((settlement_id % 997) * 0.17 + index * 0.31)
    return 0.97 + 0.06 * ((wave + 1) / 2)


def price_for_settlement(
    *,
    anchor_house: int,
    anchor_land: int,
    land_ratio: float,
    population: Optional[int],
    rank: int,
    total: int,
    is_village: bool,
    settlement_id: int,
    index: int,
    rayic: Optional[tuple[int, int]],
) -> tuple[int, int]:
    if rayic:
        return rayic[0], rayic[1]
    pop_f = population_factor(population, rank, total, is_village)
    micro = micro_variation(settlement_id, index)
    house = round_price(anchor_house * pop_f * micro)
    land = round_price(house * land_ratio if is_village else anchor_land * pop_f * micro)
    return house, land


def haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    rlat1, rlng1 = math.radians(lat1), math.radians(lng1)
    rlat2, rlng2 = math.radians(lat2), math.radians(lng2)
    dlat, dlng = rlat2 - rlat1, rlng2 - rlng1
    h = math.sin(dlat / 2) ** 2 + math.cos(rlat1) * math.cos(rlat2) * math.sin(dlng / 2) ** 2
    return 6371.0 * 2 * math.asin(math.sqrt(h))


def attach_references(
    settlements: list[dict[str, Any]],
    province_pool: list[dict[str, Any]],
) -> None:
    """Her yerleşime 3 en yakın diğer yerleşimi referans olarak ekler."""
    for settlement in settlements:
        sid = settlement["id"]
        ranked: list[tuple[float, dict[str, Any]]] = []

        for other in settlements:
            if other["id"] == sid:
                continue
            km = haversine_km(
                settlement["lat"], settlement["lng"],
                other["lat"], other["lng"],
            )
            ranked.append((km, other))

        if len(ranked) < COMPARABLE_COUNT:
            district_ids = {s["id"] for s in settlements}
            for other in province_pool:
                if other["id"] == sid or other["id"] in district_ids:
                    continue
                km = haversine_km(
                    settlement["lat"], settlement["lng"],
                    other["lat"], other["lng"],
                )
                ranked.append((km, other))

        ranked.sort(key=lambda x: x[0])
        refs = ranked[:COMPARABLE_COUNT]

        if len(refs) < COMPARABLE_COUNT:
            settlement["references"] = []
            settlement["referenceHousePerM2"] = settlement["housePricePerM2"]
            settlement["referenceLandPerM2"] = settlement["landPricePerM2"]
            continue

        settlement["references"] = [
            {
                "id": other["id"],
                "name": other["name"],
                "distKm": round(km, 2),
                "housePricePerM2": other["housePricePerM2"],
                "landPricePerM2": other["landPricePerM2"],
            }
            for km, other in refs
        ]
        house_mean = sum(r["housePricePerM2"] for r in settlement["references"]) / COMPARABLE_COUNT
        land_mean = sum(r["landPricePerM2"] for r in settlement["references"]) / COMPARABLE_COUNT
        settlement["referenceHousePerM2"] = round_price(house_mean)
        settlement["referenceLandPerM2"] = round_price(land_mean)


def main() -> None:
    with open(ADMIN_PATH, encoding="utf-8") as f:
        admin = json.load(f)
    with open(ANCHORS_PATH, encoding="utf-8") as f:
        anchors = json.load(f)["anchors"]
    with open(CENTERS_PATH, encoding="utf-8") as f:
        centers = json.load(f).get("centers", {})
    rayic_lookup = load_rayic_lookup()

    districts_out: dict[str, dict] = {}
    province_pools: dict[int, list[dict[str, Any]]] = {}
    total_settlements = 0
    district_count = 0

    for province in admin["provinces"]:
        plate = province["plateNumber"]
        pname = province["name"]
        province_pools.setdefault(plate, [])
        for district in province["districts"]:
            did = district["id"]
            dname = district["name"]
            anchor = anchors.get(str(did))
            if not anchor:
                continue

            center_key = district_center_key(pname, dname)
            center = centers.get(center_key)
            if not center:
                continue

            clat, clng = float(center["lat"]), float(center["lng"])
            anchor_house = int(anchor["housePricePerM2"])
            anchor_land = int(anchor["landPricePerM2"])
            land_ratio = float(anchor.get("landRatio") or 0.45)

            raw_items: list[tuple[str, dict]] = []
            nh_count = district.get("neighborhoodCount") or 0
            v_count = district.get("villageCount") or 0

            try:
                if nh_count > 0:
                    for item in fetch_all_settlements(did, "neighborhood"):
                        raw_items.append(("neighborhood", item))
                    time.sleep(REQUEST_DELAY)
                if v_count > 0:
                    for item in fetch_all_settlements(did, "village"):
                        raw_items.append(("village", item))
                    time.sleep(REQUEST_DELAY)
            except Exception as exc:
                print(f"  ⚠ {pname}/{dname}: API atlandı ({exc})")
                continue

            if not raw_items:
                continue

            raw_items.sort(
                key=lambda x: x[1].get("population") or 0,
                reverse=True,
            )
            total = len(raw_items)
            settlements = []

            for index, (kind, item) in enumerate(raw_items):
                sid = int(item["id"])
                name = item["name"]
                pop = item.get("population")
                is_village = kind == "village"
                lat, lng = settlement_coordinate(clat, clng, index, total, sid)
                rayic = rayic_lookup.get((did, normalize(name)))
                house, land = price_for_settlement(
                    anchor_house=anchor_house,
                    anchor_land=anchor_land,
                    land_ratio=land_ratio,
                    population=pop,
                    rank=index,
                    total=total,
                    is_village=is_village,
                    settlement_id=sid,
                    index=index,
                    rayic=rayic,
                )
                settlements.append({
                    "id": sid,
                    "name": name,
                    "type": kind,
                    "population": pop,
                    "lat": lat,
                    "lng": lng,
                    "housePricePerM2": house,
                    "landPricePerM2": land,
                })

            attach_references(settlements, province_pools[plate])
            province_pools[plate].extend(settlements)

            districts_out[str(did)] = {
                "districtId": did,
                "districtName": dname,
                "provinceName": pname,
                "provincePlate": plate,
                "settlements": settlements,
            }
            total_settlements += len(settlements)
            district_count += 1
            if district_count % 50 == 0:
                print(f"  … {district_count} ilçe, {total_settlements} yerleşim")

    payload = {
        "version": date.today().strftime("%Y-W%V"),
        "lastUpdated": date.today().isoformat(),
        "source": "TurkiyeAPI yerleşim + TCMB/rayiç ilçe çapası + resmi mahalle rayiç",
        "comparableCount": COMPARABLE_COUNT,
        "methodology": (
            f"Her yerleşim için ilçe içinde (yetersizse il genelinde) en yakın {COMPARABLE_COUNT} "
            "diğer yerleşimin konut/arsa m² ortalaması önceden hesaplanır."
        ),
        "districtCount": district_count,
        "settlementCount": total_settlements,
        "districts": districts_out,
    }

    with open(OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, separators=(",", ":"))
        f.write("\n")

    size_mb = os.path.getsize(OUT_PATH) / (1024 * 1024)
    print(f"Wrote {total_settlements} settlements in {district_count} districts → {OUT_PATH} ({size_mb:.1f} MB)")


if __name__ == "__main__":
    main()
