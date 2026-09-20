#!/usr/bin/env python3
"""Generate turkey_geography.json, water_landscape.json and district_centers.json."""

import json
import math
import os
import re
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADMIN_PATH = os.path.join(ROOT, "Lokus/Data/administrative_index.json")
GEO_OUT = os.path.join(ROOT, "Lokus/Data/turkey_geography.json")
WATER_OUT = os.path.join(ROOT, "Lokus/Data/water_landscape.json")
DISTRICT_OUT = os.path.join(ROOT, "Lokus/Data/district_centers.json")

FEATURE_ID = 0


def next_id(prefix: str) -> str:
    global FEATURE_ID
    FEATURE_ID += 1
    return f"{prefix}-{FEATURE_ID:04d}"


def normalize(text: str) -> str:
    text = text.lower().strip()
    text = unicodedata.normalize("NFKD", text)
    text = "".join(c for c in text if not unicodedata.combining(c))
    text = text.replace("ı", "i").replace("İ", "i")
    text = re.sub(r"[^a-z0-9]+", "", text)
    return text


def haversine_km(a, b):
    lat1, lon1 = math.radians(a[0]), math.radians(a[1])
    lat2, lon2 = math.radians(b[0]), math.radians(b[1])
    dlat, dlon = lat2 - lat1, lon2 - lon1
    h = math.sin(dlat / 2) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon / 2) ** 2
    return 6371.0 * 2 * math.asin(math.sqrt(h))


def interpolate_path(waypoints, step_km=22, prefix="Kıyı"):
    """Waypoints arasında step_km aralıklı kıyı noktaları üret."""
    points = []
    for i in range(len(waypoints) - 1):
        a, b = waypoints[i], waypoints[i + 1]
        dist = haversine_km(a, b)
        steps = max(1, int(dist / step_km))
        for s in range(steps + 1):
            t = s / steps
            lat = a[0] + (b[0] - a[0]) * t
            lng = a[1] + (b[1] - a[1]) * t
            name = f"{prefix} ({lat:.2f}, {lng:.2f})"
            points.append((name, lat, lng))
    return points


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

DISTRICT_OVERRIDES = {
    "istanbul|catalca": (41.1425, 28.4614),
    "istanbul|buyukcekmece": (41.0212, 28.5850),
    "istanbul|kucukcekmece": (41.0027, 28.7784),
    "istanbul|silivri": (41.0733, 28.2467),
    "istanbul|arnavutkoy": (41.1867, 28.7422),
    "istanbul|kadikoy": (40.9927, 29.0277),
    "istanbul|besiktas": (41.0422, 29.0067),
    "istanbul|uskudar": (41.0224, 29.0153),
    "ankara|cankaya": (39.9208, 32.8541),
    "izmir|konak": (38.4189, 27.1287),
    "izmir|karsiyaka": (38.4618, 27.1181),
    "antalya|muratpasa": (36.8874, 30.7070),
    "bursa|nilufer": (40.2140, 28.9857),
}


def feat(name, category, lat, lng, radius_km, subcategory=None, region=None):
    return {
        "id": next_id(category[:4]),
        "name": name,
        "category": category,
        "lat": round(lat, 5),
        "lng": round(lng, 5),
        "radiusKm": radius_km,
        "subcategory": subcategory,
        "region": region,
    }


def coast_features():
    features = []
    # Karadeniz — batıdan doğuya ana hat
    black_sea_path = [
        (41.87, 27.98), (41.78, 28.15), (41.65, 28.35), (41.45, 28.55),
        (41.33, 28.75), (41.25, 29.05), (41.18, 29.45), (41.15, 29.85),
        (41.20, 30.35), (41.28, 31.00), (41.35, 31.55), (41.42, 32.10),
        (41.50, 32.65), (41.58, 33.20), (41.65, 33.75), (41.72, 34.30),
        (41.78, 34.85), (41.85, 35.40), (41.90, 35.95), (41.95, 36.50),
        (41.98, 37.05), (41.95, 37.60), (41.88, 38.15), (41.78, 38.70),
        (41.65, 39.25), (41.50, 39.80), (41.35, 40.35), (41.20, 40.90),
        (41.05, 41.25), (41.39, 41.42),
    ]
    for name, lat, lng in interpolate_path(black_sea_path, 18, "Karadeniz Kıyısı"):
        features.append(feat(name, "coast", lat, lng, 2.5, "black_sea", "Karadeniz"))

    # Marmara — Trakya + Anadolu
    marmara_path = [
        (41.08, 28.05), (41.02, 28.25), (40.98, 28.55), (40.98, 28.79),
        (41.00, 28.95), (41.04, 29.01), (41.02, 29.15), (40.95, 29.35),
        (40.88, 29.55), (40.80, 29.75), (40.77, 29.92), (40.70, 29.75),
        (40.65, 29.55), (40.60, 29.35), (40.55, 29.15), (40.50, 28.95),
        (40.45, 28.75), (40.40, 28.55), (40.35, 28.35), (40.30, 28.15),
        (40.25, 27.95), (40.20, 27.75), (40.15, 27.55), (40.10, 27.35),
        (40.05, 27.15), (40.00, 26.95), (39.95, 26.75), (39.90, 26.55),
        (40.15, 26.41), (40.41, 26.67), (40.65, 26.85), (40.85, 27.05),
        (40.97, 27.55), (40.98, 27.85),
    ]
    for name, lat, lng in interpolate_path(marmara_path, 15, "Marmara Kıyısı"):
        features.append(feat(name, "coast", lat, lng, 2.0, "marmara", "Marmara"))

    # Ege — kuzeyden güneye
    aegean_path = [
        (39.65, 26.20), (39.45, 26.35), (39.25, 26.50), (39.05, 26.65),
        (38.85, 26.80), (38.65, 26.95), (38.45, 27.10), (38.25, 27.20),
        (38.05, 27.25), (37.85, 27.30), (37.65, 27.35), (37.45, 27.40),
        (37.25, 27.45), (37.05, 27.50), (36.85, 27.55), (36.65, 27.65),
        (36.45, 27.80), (36.25, 28.00), (36.05, 28.25), (35.85, 28.55),
        (36.20, 29.00), (36.40, 29.40), (36.55, 29.80), (36.65, 30.05),
    ]
    for name, lat, lng in interpolate_path(aegean_path, 20, "Ege Kıyısı"):
        features.append(feat(name, "coast", lat, lng, 2.5, "aegean", "Ege"))

    # Akdeniz — Antalya → Mersin → Adana → İskenderun → Samandağ
    med_path = [
        (36.88, 30.70), (36.75, 31.10), (36.60, 31.50), (36.45, 31.90),
        (36.30, 32.30), (36.15, 32.70), (36.00, 33.10), (36.05, 33.50),
        (36.15, 33.90), (36.25, 34.30), (36.35, 34.70), (36.45, 35.10),
        (36.55, 35.35), (36.70, 35.45), (36.80, 35.55), (36.85, 35.70),
        (36.88, 35.90), (36.85, 36.05), (36.72, 36.15), (36.60, 36.20),
        (36.50, 36.15), (36.40, 36.10), (36.30, 36.05), (36.20, 36.00),
        (36.12, 35.95), (36.08, 36.17), (36.15, 36.25), (36.25, 36.35),
        (36.40, 36.45), (36.55, 36.55), (36.70, 36.65), (36.85, 36.75),
        (36.95, 36.85), (37.05, 36.95),
    ]
    for name, lat, lng in interpolate_path(med_path, 14, "Akdeniz Kıyısı"):
        features.append(feat(name, "coast", lat, lng, 2.5, "mediterranean", "Akdeniz"))

    # Önemli isimli kıyılar
    named_coasts = [
        ("İstanbul Boğazı", 41.045, 29.01, "marmara"),
        ("Çatalca Karadeniz Kıyısı", 41.33, 28.42, "black_sea"),
        ("Silivri Sahili", 41.07, 28.25, "marmara"),
        ("Büyükçekmece Sahili", 41.02, 28.58, "marmara"),
        ("Kadıköy Sahili", 40.983, 29.028, "marmara"),
        ("Maltepe Sahili", 40.935, 29.130, "marmara"),
        ("Kartal Sahili", 40.888, 29.185, "marmara"),
        ("Tekirdağ Sahili", 40.98, 27.51, "marmara"),
        ("Bandırma Sahili", 40.35, 27.97, "marmara"),
        ("Çeşme Sahili", 38.32, 26.30, "aegean"),
        ("Bodrum Sahili", 37.03, 27.43, "aegean"),
        ("Antalya Sahili", 36.88, 30.70, "mediterranean"),
        ("Mersin Sahili", 36.80, 34.63, "mediterranean"),
        ("Karataş Sahili", 36.57, 35.38, "mediterranean"),
        ("Yumurtalık Sahili", 36.77, 35.79, "mediterranean"),
        ("İskenderun Sahili", 36.58, 36.17, "mediterranean"),
        ("Samandağ Sahili", 36.08, 35.95, "mediterranean"),
        ("Trabzon Sahili", 41.00, 39.72, "black_sea"),
        ("Sinop Sahili", 42.03, 35.15, "black_sea"),
    ]
    for name, lat, lng, sub in named_coasts:
        features.append(feat(name, "coast", lat, lng, 2.0, sub, None))
    return features


def lake_features():
    lakes = [
        ("Büyükçekmece Gölü", 41.033, 28.547, 14), ("Küçükçekmece Gölü", 41.002, 28.785, 5),
        ("Terkos (Durusu) Gölü", 41.235, 28.670, 10), ("Sazlıdere Baraj Gölü", 41.105, 28.555, 4),
        ("Ömerli Baraj Gölü", 41.040, 29.380, 8), ("Sapanca Gölü", 40.69, 30.27, 8),
        ("İznik Gölü", 40.43, 29.52, 10), ("Ulubat Gölü", 40.18, 28.67, 8),
        ("Manyas Gölü", 40.2, 27.97, 8), ("Beyşehir Gölü", 37.75, 31.55, 18),
        ("Eğirdir Gölü", 37.88, 30.85, 12), ("Burdur Gölü", 37.72, 30.28, 8),
        ("Salda Gölü", 37.55, 29.68, 5), ("Van Gölü", 38.65, 43.0, 45),
        ("Tuz Gölü", 38.75, 33.5, 25), ("Akşehir Gölü", 38.35, 31.42, 10),
        ("Hazar Gölü", 38.50, 39.42, 8), ("Keban Baraj Gölü", 38.78, 39.02, 20),
        ("Atatürk Baraj Gölü", 37.48, 38.32, 25), ("Abant Gölü", 40.60, 31.28, 3),
        ("Yedigöller", 40.94, 31.77, 5), ("Uzungöl", 40.62, 40.29, 3),
        ("Çıldır Gölü", 41.00, 43.38, 8), ("Gölcük (Isparta)", 37.82, 30.48, 3),
        ("Bafa Gölü", 37.50, 27.52, 6), ("Kuş Gölü", 40.20, 28.05, 5),
        ("Sultan Sazlığı", 38.25, 35.18, 8), ("Narlı Göl", 37.72, 37.92, 4),
    ]
    return [feat(n, "lake", la, ln, r) for n, la, ln, r in lakes]


def river_features():
    rivers = [
        ("Sakarya Nehri", 40.75, 30.35, 4), ("Yeşilırmak", 41.0, 35.5, 4),
        ("Kızılırmak", 40.5, 34.0, 5), ("Fırat Nehri", 38.5, 39.2, 5),
        ("Dicle Nehri", 37.9, 40.2, 4), ("Gediz Nehri", 38.5, 27.1, 3),
        ("Büyük Menderes", 37.85, 27.85, 3), ("Küçük Menderes", 38.08, 27.18, 3),
        ("Meriç Nehri", 41.0, 26.5, 3), ("Çoruh Nehri", 41.02, 41.72, 4),
        ("Aras Nehri", 40.50, 43.65, 4), ("Asi Nehri", 36.20, 36.15, 3),
        ("Manavgat Nehri", 36.78, 31.44, 3), ("Seyhan Nehri", 36.99, 35.32, 3),
        ("Ceyhan Nehri", 37.03, 35.82, 3), ("Ceyhan (Osmaniye)", 37.10, 36.10, 3),
        ("Aksu Çayı (Osmaniye)", 37.05, 36.28, 2),
        ("Susurluk Çayı", 39.90, 28.15, 2), ("Nilüfer Çayı", 40.20, 28.95, 2), ("Melendiz Çayı", 38.35, 34.72, 2),
        ("Tigris-Euphrates Birleşimi", 37.05, 39.05, 4),
    ]
    return [feat(n, "river", la, ln, r) for n, la, ln, r in rivers]


def stream_features():
    """Dere / çay — daha küçük yarıçaplı akarsular."""
    streams = [
        ("Sazlıdere", 41.10, 28.55, 1.2), ("Riva Deresi", 41.20, 29.22, 1.0),
        ("Kağıthane Deresi", 41.08, 28.98, 0.8), ("Kurbağalıdere", 40.98, 29.04, 0.8),
        ("Göksu Deresi", 41.02, 29.02, 0.8), ("Elmalı Deresi", 41.05, 29.08, 0.8),
        ("Çatalca Deresi", 41.15, 28.48, 1.0), ("Silivri Deresi", 41.07, 28.30, 1.0),
        ("Menekşe Deresi", 41.00, 28.82, 0.8), ("Ayamama Deresi", 41.02, 28.85, 0.8),
        ("İstinye Deresi", 41.11, 29.05, 0.7), ("Büyükçekmece Deresi", 41.02, 28.60, 1.0),
        ("Ankara Çubuk Deresi", 40.02, 32.85, 1.5), ("Ankara İncesu", 39.95, 32.78, 1.2),
        ("İzmir Gediz Deltası Kanalı", 38.45, 27.08, 1.5), ("Antalya Düden Deresi", 36.88, 30.72, 0.8),
        ("Bursa Nilüfer Deresi", 40.20, 29.05, 1.0), ("Trabzon Değirmendere", 41.00, 39.73, 0.8),
        ("Rize Fırtına Deresi", 41.08, 40.52, 1.2), ("Artvin Çoruh Kolu", 41.18, 41.82, 1.5),
        ("Van Bendimahi Çayı", 38.65, 43.05, 1.5), ("Diyarbakır Dicle Kolu", 37.92, 40.22, 1.5),
        ("Gaziantep Alleben Çayı", 37.07, 37.38, 1.0), ("Adana Seyhan Kolu", 36.99, 35.30, 1.5),
        ("Samsun Mert Irmağı", 41.28, 36.33, 1.2), ("Edirne Tunca", 41.67, 26.55, 1.5),
    ]
    return [feat(n, "stream", la, ln, r) for n, la, ln, r in streams]


def mountain_features():
    mountains = [
        ("Kaçkar Dağları", 40.85, 41.15, 35), ("Toros Dağları", 37.2, 34.5, 80),
        ("Uludağ", 40.12, 29.22, 15), ("Erciyes", 38.53, 35.45, 20),
        ("Ağrı Dağı", 39.7, 44.3, 25), ("Ilgaz Dağları", 41.08, 33.77, 18),
        ("Bolkar Dağları", 37.45, 34.35, 20), ("Honaz Dağı", 37.82, 29.28, 12),
        ("Kaz Dağları", 39.78, 26.85, 15), ("Yıldız Dağları", 41.95, 27.40, 12),
        ("Çatalca Yüksekleri", 41.25, 28.55, 10), ("Süphan Dağı", 38.92, 42.83, 18),
        ("Nemrut Dağı", 38.65, 42.23, 12), ("Beydağları", 36.55, 30.45, 15),
        ("Geyik Dağları", 37.05, 31.55, 12), ("Aladağlar", 37.55, 35.05, 20),
        ("Nur (Amanos) Dağları", 36.85, 36.35, 25), ("Gavur Dağları", 37.15, 36.55, 18),
        ("Mercan Dağları", 39.65, 41.25, 18), ("Kartepe", 40.68, 30.08, 8),
        ("Sarıkamış", 40.33, 42.58, 15), ("Cilo Dağları", 37.45, 44.08, 20),
    ]
    return [feat(n, "mountain", la, ln, r) for n, la, ln, r in mountains]


def forest_features():
    forests = [
        ("Belgrad Ormanı", 41.18, 28.99, 8), ("Çatalca Ormanları", 41.22, 28.48, 15),
        ("Istranca Ormanları", 41.55, 28.05, 25), ("Kaz Dağları Ormanı", 39.78, 26.85, 12),
        ("Yedigöller Ormanı", 40.94, 31.77, 8), ("Olympos Ormanı", 36.40, 30.47, 10),
        ("Kuzey Anadolu Ormanları", 41.30, 32.50, 40), ("Karadeniz Kıyı Ormanları", 41.00, 39.50, 30),
        ("Toros Ormanları", 37.10, 33.80, 35), ("Sarıyer Kilyos Ormanı", 41.25, 29.03, 6),
        ("Atatürk Arboretumu Bölgesi", 41.18, 29.02, 3), ("Polonezköy Ormanı", 41.12, 29.22, 5),
        ("Marmaris Ormanları", 36.85, 28.28, 12), ("Fethiye Çam Ormanları", 36.62, 29.12, 10),
        ("Artvin Ormanları", 41.18, 41.82, 20),
    ]
    return [feat(n, "forest", la, ln, r) for n, la, ln, r in forests]


def generate_turkey_geography():
    features = []
    features.extend(coast_features())
    features.extend(lake_features())
    features.extend(river_features())
    features.extend(stream_features())
    features.extend(mountain_features())
    features.extend(forest_features())
    return {
        "version": "3.1",
        "source": "Lokus static geographic reference — Turkey",
        "lastUpdated": "2026-08",
        "featureCount": len(features),
        "features": features,
    }


def geography_to_water_legacy(geo):
    """Geriye dönük water_landscape.json üret."""
    coast, lakes, rivers, mountains, forests = [], [], [], [], []
    for f in geo["features"]:
        item = {"name": f["name"], "lat": f["lat"], "lng": f["lng"], "radiusKm": f["radiusKm"]}
        cat = f["category"]
        if cat == "coast":
            coast.append(item)
        elif cat == "lake":
            lakes.append(item)
        elif cat in ("river", "stream"):
            rivers.append(item)
        elif cat == "mountain":
            mountains.append(item)
        elif cat == "forest":
            forests.append(item)
    return {
        "version": "2.1",
        "coastlineSamples": coast,
        "lakes": lakes,
        "rivers": rivers,
        "mountainZones": mountains,
        "forestZones": forests,
    }


def generate_district_centers():
    with open(ADMIN_PATH, encoding="utf-8") as f:
        admin = json.load(f)
    centers = {}
    for province in admin["provinces"]:
        plate = province["plateNumber"]
        p_name = normalize(province["name"])
        cap = PROVINCE_CAPITALS.get(plate, (39.0, 35.0))
        for i, district in enumerate(province["districts"]):
            d_name = normalize(district["name"])
            key = f"{p_name}|{d_name}"
            if key in DISTRICT_OVERRIDES:
                lat, lng = DISTRICT_OVERRIDES[key]
            else:
                angle = (district["id"] % 360) * (math.pi / 180)
                ring = 0.04 + (i % 5) * 0.03
                lat = cap[0] + ring * math.sin(angle)
                lng = cap[1] + ring * math.cos(angle) * 1.2
            centers[key] = {
                "lat": round(lat, 5),
                "lng": round(lng, 5),
                "label": f"{district['name']} merkezi",
            }
    return {"version": "2026.06", "source": "administrative_index+overrides", "centers": centers}


def main():
    global FEATURE_ID
    FEATURE_ID = 0
    geo = generate_turkey_geography()
    with open(GEO_OUT, "w", encoding="utf-8") as f:
        json.dump(geo, f, ensure_ascii=False, indent=2)

    water = geography_to_water_legacy(geo)
    with open(WATER_OUT, "w", encoding="utf-8") as f:
        json.dump(water, f, ensure_ascii=False, indent=2)

    districts = generate_district_centers()
    with open(DISTRICT_OUT, "w", encoding="utf-8") as f:
        json.dump(districts, f, ensure_ascii=False, indent=2)

    counts = {}
    for f in geo["features"]:
        counts[f["category"]] = counts.get(f["category"], 0) + 1
    print(f"Wrote {GEO_OUT} — {geo['featureCount']} features: {counts}")
    print(f"Wrote {WATER_OUT} (legacy sync)")
    print(f"Wrote {DISTRICT_OUT} ({len(districts['centers'])} districts)")


if __name__ == "__main__":
    main()
