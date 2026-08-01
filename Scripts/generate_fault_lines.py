#!/usr/bin/env python3
"""Generate fault_lines.json — Türkiye aktif fay segmentleri."""

import json
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Lokus/Data/fault_lines.json")

FID = 0


def seg(name, system, start, end, magnitude, description, region):
    global FID
    FID += 1
    return {
        "id": f"{system.lower()}-{FID:03d}",
        "name": name,
        "system": system,
        "region": region,
        "isActive": True,
        "startLatitude": round(start[0], 5),
        "startLongitude": round(start[1], 5),
        "endLatitude": round(end[0], 5),
        "endLongitude": round(end[1], 5),
        "magnitude": magnitude,
        "description": description,
    }


def chain(name_prefix, system, points, magnitude, description, region):
    segments = []
    for i in range(len(points) - 1):
        segments.append(
            seg(
                f"{name_prefix} — Segment {i + 1}",
                system,
                points[i],
                points[i + 1],
                magnitude,
                description,
                region,
            )
        )
    return segments


def main():
    faults = []

    # Kuzey Anadolu Fay Hattı (KAF) — Marmara'dan doğuya
    kaf_marmara = [
        (40.72, 28.35), (40.78, 28.75), (40.82, 29.05), (40.85, 29.35),
        (40.88, 29.65), (40.90, 29.95),
    ]
    faults += chain("KAF Marmara", "KAF", kaf_marmara, "7.0–7.4",
                    "Marmara Denizi güneyinde aktif strike-slip segment", "Marmara")

    kaf_izmit = [
        (40.90, 29.95), (40.85, 30.35), (40.78, 30.65), (40.72, 30.95),
    ]
    faults += chain("KAF İzmit", "KAF", kaf_izmit, "7.4",
                    "1999 İzmit depremi segmenti — yüksek aktivite", "Marmara / Kocaeli")

    kaf_duzce = [
        (40.72, 30.95), (40.68, 31.25), (40.62, 31.55), (40.58, 31.85),
    ]
    faults += chain("KAF Düzce", "KAF", kaf_duzce, "7.2",
                    "1999 Düzce depremi bölgesi", "Düzce / Bolu")

    kaf_bolu = [
        (40.58, 31.85), (40.55, 32.25), (40.52, 32.65), (40.48, 33.05),
    ]
    faults += chain("KAF Bolu", "KAF", kaf_bolu, "7.0", "Bolu segmenti", "Bolu")

    kaf_kastamonu = [
        (40.48, 33.05), (40.55, 33.55), (40.62, 34.05), (40.70, 34.55),
    ]
    faults += chain("KAF Kastamonu", "KAF", kaf_kastamonu, "7.0", "Kastamonu koridoru", "Karadeniz")

    kaf_sinop = [
        (40.70, 34.55), (40.85, 35.05), (41.00, 35.55), (41.05, 36.05),
    ]
    faults += chain("KAF Sinop", "KAF", kaf_sinop, "7.0", "Sinop–Samsun arası", "Karadeniz")

    kaf_samsun = [
        (41.05, 36.05), (41.00, 36.55), (40.95, 37.05), (40.88, 37.55),
    ]
    faults += chain("KAF Samsun", "KAF", kaf_samsun, "7.0", "Samsun–Ordu arası", "Karadeniz")

    kaf_trabzon = [
        (40.88, 37.55), (40.82, 38.05), (40.75, 38.55), (40.68, 39.05),
    ]
    faults += chain("KAF Doğu Karadeniz", "KAF", kaf_trabzon, "7.0", "Trabzon–Giresun segmenti", "Karadeniz")

    kaf_erzincan = [
        (40.68, 39.05), (40.55, 39.55), (40.42, 40.05), (40.25, 40.55),
    ]
    faults += chain("KAF Erzincan", "KAF", kaf_erzincan, "7.0", "1939 Erzincan depremi bölgesi", "Doğu Anadolu")

    kaf_erzurum = [
        (40.25, 40.55), (40.05, 41.05), (39.85, 41.55), (39.65, 42.05),
    ]
    faults += chain("KAF Erzurum", "KAF", kaf_erzurum, "7.0", "Erzurum–Kars yaklaşımı", "Doğu Anadolu")

    # Doğu Anadolu Fay Hattı (DAF)
    daf = [
        (36.15, 36.05), (36.45, 36.55), (36.85, 37.05), (37.35, 37.55),
        (37.85, 38.05), (38.35, 38.55), (38.85, 39.05), (39.25, 39.55),
        (39.55, 40.05), (39.85, 40.55), (40.05, 41.05), (40.20, 41.55),
        (40.35, 42.05),
    ]
    faults += chain("Doğu Anadolu Fay Hattı", "DAF", daf, "7.5+",
                    "DAF — Türkiye'nin en uzun aktif faylarından", "Güneydoğu / Doğu")

    # Batı Anadolu grabenleri
    gediz = [(38.15, 26.85), (38.35, 27.35), (38.55, 27.85), (38.75, 28.35)]
    faults += chain("Gediz Graben", "EGE", gediz, "6.5–7.0", "Ege extensional fay", "Ege")

    menderes = [(37.75, 27.35), (37.95, 27.85), (38.05, 28.35), (38.15, 28.85)]
    faults += chain("Büyük Menderes Graben", "EGE", menderes, "6.0–6.8", "Aydın–Denizli grabeni", "Ege")

    simav = [(39.05, 28.85), (39.25, 29.25), (39.45, 29.65)]
    faults += chain("Simav Fay Zonu", "EGE", simav, "6.0", "Kütahya–Simav aktif fayı", "Ege")

    # Akdeniz iç kesim
    burdur = [(37.45, 29.85), (37.65, 30.25), (37.85, 30.65)]
    faults += chain("Burdur Fay Hattı", "AKDENIZ", burdur, "6.0", "Burdur–Isparta fay zonu", "Akdeniz")

    # Ankara fay zonu
    ankara = [(39.65, 32.35), (39.85, 32.75), (40.05, 33.15), (40.20, 33.55)]
    faults += chain("Ankara Fay Zonu", "ICANADOLU", ankara, "6.0–6.5", "Ankara ve çevresi aktif segmentler", "İç Anadolu")

    # Güneydoğu — Ölü Deniz Fayı uzantısı
    dead_sea = [(36.85, 36.05), (37.15, 36.35), (37.45, 36.65)]
    faults += chain("Ölü Deniz Fay Uzantısı", "DAF", dead_sea, "7.0", "Hatay–Kahramanmaraş sınırı", "Güneydoğu")

    payload = {
        "version": "3.0",
        "source": "MTA aktif fay haritası referans — segment yaklaşımı",
        "lastUpdated": "2026-06",
        "segmentCount": len(faults),
        "faultLines": faults,
    }

    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, indent=2)
    print(f"Wrote {OUT} — {len(faults)} segments")


if __name__ == "__main__":
    main()
