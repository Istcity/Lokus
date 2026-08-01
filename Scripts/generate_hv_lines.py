#!/usr/bin/env python3
"""Generate high_voltage_transmission.json — TEİAŞ ana iletim hatları (yaklaşık)."""

import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Lokus/Data/high_voltage_transmission.json")

LID = 0
CID = 0


def line(name, voltage, start, end, corridor_m=80):
    global LID
    LID += 1
    return {
        "id": f"hv-{LID:03d}",
        "name": name,
        "voltageKv": voltage,
        "startLatitude": start[0],
        "startLongitude": start[1],
        "endLatitude": end[0],
        "endLongitude": end[1],
        "corridorWidthM": corridor_m,
    }


def crossing(name, lat, lng, line_id, note=""):
    global CID
    CID += 1
    return {
        "id": f"x-{CID:03d}",
        "name": name,
        "latitude": lat,
        "longitude": lng,
        "lineId": line_id,
        "note": note,
    }


def chain(name, voltage, points, corridor_m=80):
    lines = []
    for i in range(len(points) - 1):
        lines.append(line(f"{name} ({i + 1})", voltage, points[i], points[i + 1], corridor_m))
    return lines


def main():
    lines = []
    crossings = []

    # 380 kV Marmara–Ankara koridoru
    marmara_ankara = [
        (40.98, 28.72), (40.95, 29.05), (40.88, 29.45), (40.82, 29.85),
        (40.75, 30.25), (40.68, 30.65), (40.58, 31.05), (40.48, 31.45),
        (40.35, 31.85), (40.20, 32.25), (40.05, 32.65), (39.95, 33.05),
        (39.85, 33.45), (39.78, 32.85), (39.72, 32.45),
    ]
    seg = chain("380 kV Marmara–Ankara", 380, marmara_ankara)
    lines += seg
    crossings += [
        crossing("Bakırköy HG geçişi", 40.978, 28.872, seg[0]["id"], "Marmara kıyı bandı"),
        crossing("Kadıköy–Üsküdar koridoru", 41.00, 29.02, seg[1]["id"], "Boğaz güney yaklaşımı"),
        crossing("İzmit HG geçişi", 40.78, 29.95, seg[4]["id"], "KAF yakını — dikkat"),
        crossing("Düzce koridor geçişi", 40.62, 31.55, seg[7]["id"], ""),
        crossing("Bolu dağ geçişi", 40.48, 31.85, seg[8]["id"], ""),
        crossing("Ankara giriş 380 kV", 39.92, 32.85, seg[-1]["id"], "Başkent iletim noktası"),
    ]

    # Trakya 154/380 kV
    thrace = [
        (41.28, 27.95), (41.15, 28.25), (41.02, 28.55), (40.98, 28.85),
    ]
    t_seg = chain("380 kV Trakya–İstanbul", 380, thrace)
    lines += t_seg
    crossings += [
        crossing("Çatalca HG koridoru", 41.14, 28.46, t_seg[1]["id"], "Çatalca bölgesi"),
        crossing("Silivri iletim geçişi", 41.07, 28.25, t_seg[2]["id"], ""),
    ]

    # Ege 380 kV
    aegean = [
        (38.42, 27.14), (38.55, 27.55), (38.68, 27.95), (38.82, 28.35),
        (38.95, 28.75), (39.08, 29.15),
    ]
    a_seg = chain("380 kV İzmir–Manisa", 380, aegean)
    lines += a_seg
    crossings += [
        crossing("İzmir Körfezi geçişi", 38.44, 27.14, a_seg[0]["id"], ""),
        crossing("Manisa sanayi koridoru", 38.62, 27.43, a_seg[1]["id"], ""),
    ]

    # Akdeniz 154 kV
    med = [
        (36.88, 30.70), (36.95, 31.15), (37.05, 31.60), (37.15, 32.05),
    ]
    m_seg = chain("154 kV Antalya–Mersin", 154, med, 60)
    lines += m_seg

    # Karadeniz 154 kV
    black = [
        (41.28, 36.33), (41.15, 36.85), (41.02, 37.35), (40.98, 37.85),
    ]
    lines += chain("154 kV Samsun–Ordu", 154, black, 60)

    # Güneydoğu 380 kV
    southeast = [
        (37.07, 37.38), (37.35, 37.85), (37.65, 38.30), (38.00, 38.75),
    ]
    lines += chain("380 kV Gaziantep–Diyarbakır", 380, southeast)

    # İç Anadolu 380 kV
    central = [
        (39.93, 32.86), (39.75, 33.25), (39.55, 33.65), (39.35, 34.05),
    ]
    c_seg = chain("380 kV Ankara–Kırıkkale", 380, central)
    lines += c_seg
    crossings.append(crossing("Ankara merkez 380 kV", 39.93, 32.86, c_seg[0]["id"], "Başkent ring"))

    payload = {
        "version": "1.0",
        "source": "TEİAŞ ana iletim koridorları (yaklaşık)",
        "lastUpdated": "2026-06",
        "lineCount": len(lines),
        "crossingCount": len(crossings),
        "lines": lines,
        "crossings": crossings,
    }

    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, indent=2)
    print(f"Wrote {OUT} — {len(lines)} lines, {len(crossings)} crossings")


if __name__ == "__main__":
    main()
