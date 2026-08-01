#!/usr/bin/env python3
"""TCMB EVDS il birim fiyatlarını çeker — bundle + idari indeks senkronu."""

from __future__ import annotations

import json
import os
import plistlib
import urllib.request
from datetime import date, datetime, timedelta

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SECRETS = os.path.join(ROOT, "Lokus/Config/Secrets.plist")
TCMB_OUT = os.path.join(ROOT, "Lokus/Data/tcmb_province_prices.json")
REGIONAL = os.path.join(ROOT, "Lokus/Data/regional_summary.json")
ADMIN = os.path.join(ROOT, "Lokus/Data/administrative_index.json")

PLATE_TO_SUFFIX: dict[int, str] = {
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


def load_api_key() -> str:
    if os.environ.get("TCMB_EVDS_API_KEY"):
        return os.environ["TCMB_EVDS_API_KEY"]
    if os.path.exists(SECRETS):
        with open(SECRETS, "rb") as f:
            return plistlib.load(f).get("TCMB_EVDS_API_KEY", "")
    return ""


def fetch_evds(key: str) -> dict:
    end = datetime.now()
    start = end - timedelta(days=540)
    url = (
        "https://evds3.tcmb.gov.tr/igmevdsms-dis/"
        f"datagroup=bie_birimfiyat&startDate={start.strftime('%d-%m-%Y')}"
        f"&endDate={end.strftime('%d-%m-%Y')}&type=json"
    )
    req = urllib.request.Request(url, headers={"key": key})
    with urllib.request.urlopen(req, timeout=45) as resp:
        return json.load(resp)


def main() -> None:
    key = load_api_key()
    if not key:
        raise SystemExit("TCMB_EVDS_API_KEY gerekli (Secrets.plist veya ortam değişkeni)")

    payload = fetch_evds(key)
    items = payload.get("items") or []
    if not items:
        raise SystemExit("EVDS boş yanıt")

    latest = items[-1]
    period = latest.get("Tarih") or date.today().isoformat()
    provinces: dict[str, dict] = {}

    for plate, suffix in PLATE_TO_SUFFIX.items():
        field = f"TP_BIRIMFIYAT_{suffix}"
        raw = latest.get(field)
        if raw in (None, ""):
            continue
        try:
            value = round(float(raw))
        except (TypeError, ValueError):
            continue
        if value <= 0:
            continue
        provinces[str(plate)] = {
            "plateNumber": plate,
            "provinceName": PLATE_TO_NAME[plate],
            "housePricePerM2": value,
            "period": period,
            "source": "TCMB EVDS — Konut Birim Fiyatları",
            "field": field,
        }

    tr_raw = latest.get("TP_BIRIMFIYAT_TR")
    national = round(float(tr_raw)) if tr_raw not in (None, "") else None

    tcmb_doc = {
        "version": date.today().strftime("%Y-%m"),
        "lastUpdated": date.today().isoformat(),
        "period": period,
        "nationalAverage": national,
        "source": "TCMB EVDS datagroup=bie_birimfiyat",
        "provinces": provinces,
    }
    with open(TCMB_OUT, "w", encoding="utf-8") as f:
        json.dump(tcmb_doc, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(f"Wrote {len(provinces)} provinces → {TCMB_OUT}")

    with open(REGIONAL, encoding="utf-8") as f:
        regional = json.load(f)
    for prov in regional.get("provinces", []):
        plate = str(prov.get("plateNumber"))
        if plate in provinces:
            prov["avgHousePrice"] = provinces[plate]["housePricePerM2"]
    regional["lastUpdated"] = date.today().strftime("%Y-%m")
    with open(REGIONAL, "w", encoding="utf-8") as f:
        json.dump(regional, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(f"Updated {REGIONAL}")

    with open(ADMIN, encoding="utf-8") as f:
        admin = json.load(f)
    for prov in admin.get("provinces", []):
        plate = str(prov.get("plateNumber"))
        if plate in provinces:
            prov["avgHousePrice"] = provinces[plate]["housePricePerM2"]
    admin["lastUpdated"] = date.today().strftime("%Y-%m")
    with open(ADMIN, "w", encoding="utf-8") as f:
        json.dump(admin, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(f"Updated {ADMIN}")


if __name__ == "__main__":
    main()
