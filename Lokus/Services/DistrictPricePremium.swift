// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Ücretsiz idari veriden ilçe fiyat katsayısı — TCMB il ortalamasına uygulanır.
enum DistrictPricePremium {
    /// İl ortalamasına göre ilçe çarpanı (0.55 – 4.0; lüks ile uygun fiyat ayrışır).
    static func multiplier(district: DistrictIndex, province: ProvinceIndex) -> Double {
        let tcmb = TCMBReferenceStore.resolvedPrice(forPlate: province.plateNumber)?.housePricePerM2
            ?? PriceCalibrationStore.provincePrice(from: province.avgHousePrice, plateNumber: province.plateNumber)

        // Önce uzaktan güncellenebilen piyasa prestij referansı, yoksa yerel isim/çapa çarpanları.
        if let market = MarketPremiumStore.districtMultiplier(districtId: district.apiId, tcmbHousePerM2: tcmb) {
            return clamp(market)
        }

        if let named = namedDistrictMultiplier(districtName: district.name, provinceName: province.name) {
            return named
        }

        if let anchorMultiplier = PriceEngine.anchorMultiplier(forDistrictId: district.apiId) {
            return clamp(anchorMultiplier)
        }

        return clamp(heuristicMultiplier(district: district, province: province))
    }

    private static func clamp(_ value: Double) -> Double {
        min(max(value, 0.55), 4.0)
    }

    /// İsim bazlı prestij / uygun fiyat katmanları — Türkiye geneli.
    private static func namedDistrictMultiplier(districtName: String, provinceName: String) -> Double? {
        let d = GeoUtils.normalize(districtName)
        let p = GeoUtils.normalize(provinceName)

        let prestige: [String: [String: Double]] = [
            "istanbul": [
                "besiktas": 2.45, "sariyer": 2.35, "kadikoy": 2.15, "sisli": 2.05,
                "bakirkoy": 1.95, "uskudar": 1.85, "atasehir": 1.75, "beyoglu": 1.80,
                "fatih": 1.55, "maltepe": 1.45, "kartal": 1.35, "pendik": 1.20,
                "umraniye": 1.25, "beykoz": 1.70, "adalar": 2.20, "basaksehir": 1.30,
                "bahcelievler": 1.25, "kucukcekmece": 1.15, "avcilar": 1.05,
                "buyukcekmece": 1.00, "beylikduzu": 0.95, "esenyurt": 0.78,
                "sultangazi": 0.82, "sultanbeyli": 0.80, "sancaktepe": 0.88,
                "arnavutkoy": 0.85, "silivri": 0.80, "catalca": 0.72, "sile": 1.10,
                "gaziosmanpasa": 0.95, "eyupsultan": 1.15, "zeytinburnu": 1.20,
                "gunesli": 1.05, "bagcilar": 0.92, "esenler": 0.85, "bayrampasa": 1.00,
            ],
            "ankara": [
                "cankaya": 1.85, "yenimahalle": 1.25, "kecioren": 1.10, "mamak": 0.90,
                "etimesgut": 1.15, "sincan": 0.85, "altindag": 1.05, "pursaklar": 0.88,
                "golbasi": 1.20, "polatli": 0.75, "cubuk": 0.78,
            ],
            "izmir": [
                "konak": 1.70, "karsiyaka": 1.75, "bornova": 1.35, "bayrakli": 1.25,
                "karabaglar": 1.05, "buca": 1.00, "cigli": 1.10, "gaziemir": 1.15,
                "balcova": 1.45, "narlidere": 1.55, "guzelbahce": 1.60, "seferihisar": 1.25,
                "urla": 1.70, "cesme": 2.10, "aliaga": 0.90, "bergama": 0.80,
            ],
            "antalya": [
                "muratpasa": 1.65, "konyaalti": 1.85, "kepez": 1.05, "aksu": 0.95,
                "dosemealti": 1.15, "kumluca": 1.00, "alanya": 1.45, "manavgat": 1.20,
                "kas": 1.90, "kemer": 1.55,
            ],
            "bursa": [
                "nilufer": 1.55, "osmangazi": 1.25, "yildirim": 0.95, "mudanya": 1.40,
                "gemlik": 1.05, "inegol": 0.90,
            ],
            "mugla": [
                "bodrum": 2.40, "fethiye": 1.85, "marmaris": 1.90, "datca": 1.75,
                "milas": 1.15, "mentese": 1.20, "koycegiz": 1.25,
            ],
            "aydin": ["kusadasi": 1.80, "didim": 1.55, "efeler": 1.15, "soke": 0.95],
            "balikesir": ["edremit": 1.35, "ayvalik": 1.55, "bandirma": 1.10, "erdek": 1.40],
            "tekirdag": ["suleymanpasa": 1.15, "corlu": 1.05, "cerkezkoy": 0.95, "marmaraereglisi": 1.25],
            "kocaeli": ["izmit": 1.25, "gebze": 1.15, "golcuk": 1.10, "basiskele": 1.20, "karamursel": 1.05],
            "adana": ["seyhan": 1.35, "cukurova": 1.45, "yuregir": 0.95, "saricam": 1.05],
            "mersin": ["yenisehir": 1.40, "mezitli": 1.35, "toroslar": 1.05, "akdeniz": 1.10, "erdemli": 1.20],
            "gaziantep": ["sehitkamil": 1.30, "sahinbey": 1.20, "nizip": 0.85],
            "konya": ["selcuklu": 1.25, "meram": 1.20, "karatay": 1.10],
            "eskisehir": ["odunpazari": 1.25, "tepebasi": 1.30],
            "trabzon": ["ortahisar": 1.25, "akcaabat": 1.05, "yomra": 1.10],
            "samsun": ["ilkadin": 1.20, "atakum": 1.30, "canik": 1.00],
        ]

        return prestige[p]?[d]
    }

    private static func heuristicMultiplier(district: DistrictIndex, province: ProvinceIndex) -> Double {
        var factor = 1.0

        let totalPop = province.districts.compactMap(\.population).reduce(0, +)
        if let pop = district.population, totalPop > 0 {
            let share = Double(pop) / Double(totalPop)
            // Yoğun nüfus her zaman prestij demek değil (Esenyurt vs Beşiktaş).
            factor += min(share * 1.6, 0.18)
        }

        if let neighborhoods = district.neighborhoodCount {
            switch neighborhoods {
            case 25...: factor += 0.10
            case 15..<25: factor += 0.07
            case 8..<15: factor += 0.04
            case 3..<8: factor += 0.01
            default: factor -= 0.10
            }
        }

        if let villages = district.villageCount, villages > 18,
           (district.neighborhoodCount ?? 0) < 3 {
            factor -= 0.16
        }

        if province.isMetropolitan == true {
            factor += 0.03
        }

        if let pop = district.population, let area = district.areaKm2, area > 5 {
            let density = Double(pop) / area
            // Aşırı yoğun banliyö (Esenyurt tipi) prestij sayılmaz.
            if density > 8_000 { factor -= 0.08 }
            else if density > 2_500 { factor += 0.08 }
            else if density > 1_000 { factor += 0.05 }
            else if density > 400 { factor += 0.02 }
            else if density < 60 { factor -= 0.12 }
            else if density < 120 { factor -= 0.06 }
        }

        let ranked = province.districts.sorted {
            ($0.population ?? 0) > ($1.population ?? 0)
        }
        if let rank = ranked.firstIndex(where: { $0.apiId == district.apiId }) {
            switch rank {
            case 0: factor += 0.06
            case 1: factor += 0.03
            default:
                if rank >= max(ranked.count - 2, 1) { factor -= 0.08 }
            }
        }

        return factor
    }
}
