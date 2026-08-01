#!/usr/bin/env python3
"""Generate turkey_public_facilities.json — OSM Overpass (yılda 1 güncelleme)."""

from __future__ import annotations

import json
import math
import os
import re
import time
import unicodedata
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADMIN_PATH = os.path.join(ROOT, "Lokus/Data/administrative_index.json")
DISTRICT_PATH = os.path.join(ROOT, "Lokus/Data/district_centers.json")
OUT_PATH = os.path.join(ROOT, "Lokus/Data/turkey_public_facilities.json")

OVERPASS_URL = "https://overpass-api.de/api/interpreter"

# Türkiye bbox — bölgesel parçalar (Overpass zaman aşımını önler)
TURKEY_CHUNKS = [
    (35.8, 25.8, 37.2, 29.5),
    (35.8, 29.5, 37.2, 33.5),
    (35.8, 33.5, 37.2, 37.5),
    (35.8, 37.5, 37.2, 42.0),
    (37.2, 25.8, 39.2, 29.5),
    (37.2, 29.5, 39.2, 33.5),
    (37.2, 33.5, 39.2, 37.5),
    (37.2, 37.5, 39.2, 42.0),
    (39.2, 25.8, 41.2, 29.5),
    (39.2, 29.5, 41.2, 33.5),
    (39.2, 33.5, 41.2, 37.5),
    (39.2, 37.5, 41.2, 42.0),
    (41.2, 25.8, 42.5, 32.0),
    (41.2, 32.0, 42.5, 37.5),
    (41.2, 37.5, 42.5, 44.5),
]


def normalize(text: str) -> str:
    text = text.lower().strip()
    text = unicodedata.normalize("NFKD", text)
    text = "".join(c for c in text if not unicodedata.combining(c))
    text = text.replace("ı", "i")
    text = re.sub(r"[^a-z0-9]+", "", text)
    return text


def haversine_km(a, b):
    lat1, lon1 = math.radians(a[0]), math.radians(a[1])
    lat2, lon2 = math.radians(b[0]), math.radians(b[1])
    dlat, dlon = lat2 - lat1, lon2 - lon1
    h = math.sin(dlat / 2) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon / 2) ** 2
    return 6371.0 * 2 * math.asin(math.sqrt(h))


def load_district_centers():
    with open(DISTRICT_PATH, encoding="utf-8") as f:
        data = json.load(f)
    centers = []
    for key, item in data.get("centers", {}).items():
        parts = key.split("|", 1)
        if len(parts) != 2:
            continue
        province_key, district_key = parts
        centers.append(
            {
                "province_key": province_key,
                "district_key": district_key,
                "lat": item["lat"],
                "lng": item["lng"],
            }
        )
    return centers


def load_admin_provinces():
    with open(ADMIN_PATH, encoding="utf-8") as f:
        index = json.load(f)
    provinces = {}
    for p in index["provinces"]:
        pk = normalize(p["name"])
        provinces[pk] = p["name"]
        for d in p["districts"]:
            dk = normalize(d["name"])
            provinces.setdefault(f"{pk}|{dk}", (p["name"], d["name"]))
    return provinces


def resolve_location(lat: float, lng: float, district_centers, admin_map):
    best = None
    best_km = 9999.0
    for c in district_centers:
        km = haversine_km((lat, lng), (c["lat"], c["lng"]))
        if km < best_km:
            best_km = km
            best = c
    if not best:
        return None, None
    pk = best["province_key"]
    dk = best["district_key"]
    province = admin_map.get(pk)
    district_tuple = admin_map.get(f"{pk}|{dk}")
    district = district_tuple[1] if isinstance(district_tuple, tuple) else None
    return province, district


def overpass_chunk(south, west, north, east):
    query = f"""
[out:json][timeout:120];
(
  node["amenity"~"hospital|clinic|doctors"]({south},{west},{north},{east});
  way["amenity"~"hospital|clinic|doctors"]({south},{west},{north},{east});
  node["healthcare"~"hospital|clinic|centre"]({south},{west},{north},{east});
  way["healthcare"~"hospital|clinic|centre"]({south},{west},{north},{east});
  node["amenity"~"school|kindergarten|university|college"]({south},{west},{north},{east});
  way["amenity"~"school|kindergarten|university|college"]({south},{west},{north},{east});
);
out center tags;
"""
    req = urllib.request.Request(
        OVERPASS_URL,
        data=query.encode("utf-8"),
        method="POST",
        headers={"User-Agent": "Lokus/1.0 public-facilities-generator"},
    )
    with urllib.request.urlopen(req, timeout=180) as resp:
        return json.load(resp)


def facility_type(tags: dict) -> tuple[str, str]:
    amenity = tags.get("amenity", "")
    healthcare = tags.get("healthcare", "")
    if amenity in {"hospital", "clinic", "doctors"} or healthcare in {"hospital", "clinic", "centre"}:
        kind = "hospital" if amenity == "hospital" or healthcare == "hospital" else "clinic"
        return "hospital", kind
    if amenity == "university" or amenity == "college":
        return "school", "university"
    if amenity == "kindergarten":
        return "school", "kindergarten"
    return "school", "school"


def parse_element(el, district_centers, admin_map, seen):
    tags = el.get("tags") or {}
    name = tags.get("name") or tags.get("brand") or tags.get("operator")
    if not name:
        return None

    lat = el.get("lat")
    lng = el.get("lon")
    if lat is None or lng is None:
        center = el.get("center") or {}
        lat = center.get("lat")
        lng = center.get("lon")
    if lat is None or lng is None:
        return None

    osm_id = f"{el.get('type', 'node')}/{el.get('id')}"
    if osm_id in seen:
        return None
    seen.add(osm_id)

    category, subtype = facility_type(tags)
    province, district = resolve_location(lat, lng, district_centers, admin_map)

    return {
        "id": osm_id.replace("/", "-"),
        "name": name.strip()[:120],
        "category": category,
        "subtype": subtype,
        "lat": round(float(lat), 6),
        "lng": round(float(lng), 6),
        "province": province,
        "district": district,
        "source": "OpenStreetMap",
    }


def main():
    district_centers = load_district_centers()
    admin_map = load_admin_provinces()
    seen = set()
    hospitals = []
    schools = []

    for i, chunk in enumerate(TURKEY_CHUNKS):
        south, west, north, east = chunk
        print(f"Chunk {i + 1}/{len(TURKEY_CHUNKS)} …", flush=True)
        try:
            payload = overpass_chunk(south, west, north, east)
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as exc:
            print(f"  skip chunk: {exc}", flush=True)
            time.sleep(2)
            continue

        for el in payload.get("elements", []):
            item = parse_element(el, district_centers, admin_map, seen)
            if not item:
                continue
            if item["category"] == "hospital":
                hospitals.append(item)
            else:
                schools.append(item)
        time.sleep(1.5)

    hospitals.sort(key=lambda x: (x.get("province") or "", x["name"]))
    schools.sort(key=lambda x: (x.get("province") or "", x["name"]))

    out = {
        "version": "2026.06",
        "lastUpdated": time.strftime("%Y-%m-%d"),
        "source": "OpenStreetMap Overpass — yılda 1 kez güncellenir",
        "hospitalCount": len(hospitals),
        "schoolCount": len(schools),
        "hospitals": hospitals,
        "schools": schools,
    }

    with open(OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=2)

    print(f"Wrote {OUT_PATH}: {len(hospitals)} hospitals, {len(schools)} schools")


if __name__ == "__main__":
    main()
