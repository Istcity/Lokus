// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// İlçe bazlı fiyat kalibrasyon çarpanları.
struct DistrictPriceCalibration: Codable {
    let version: String
    let lastUpdated: String
    let factors: [String: Double]
}

/// `district_price_factors.json` dosyasından kalibrasyon yükler.
enum PriceCalibrationStore {
    private static var cached: DistrictPriceCalibration?

    static func invalidateCache() {
        cached = nil
    }

    static func load() -> DistrictPriceCalibration? {
        if let cached { return cached }
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "district_price_factors",
            cacheKey: "district_price_factors"
        ),
              let calibration = try? JSONDecoder().decode(DistrictPriceCalibration.self, from: data) else {
            return nil
        }
        cached = calibration
        return calibration
    }

    /// İlçe API kimliği için fiyat çarpanı (varsayılan 1.0).
    static func factor(forDistrictId districtId: Int) -> Double {
        guard let calibration = load() else { return 1.0 }
        return calibration.factors[String(districtId)] ?? 1.0
    }

    /// İl plaka numarası için ortalama fiyat kalibrasyonu.
    static func provincePrice(from regionalAvg: Double, plateNumber: Int) -> Double {
        guard let summary = try? DataLoader().loadRegionalSummary() else { return regionalAvg }
        guard let province = summary.provinces.first(where: { $0.plateNumber == plateNumber }) else {
            return regionalAvg
        }
        if regionalAvg <= 0 { return province.avgHousePrice }
        let blend = 0.35
        return regionalAvg * (1 - blend) + province.avgHousePrice * blend
    }

    /// Bölgesel piyasa inşaat maliyeti (₺/m² brüt) — kullanıcı tarafından değiştirilemez.
    static func marketConstructionCostPerM2(province: ProvinceIndex, district: DistrictIndex) -> Double {
        let base = province.avgHousePrice * 0.17
        var multiplier = 1.0
        if province.isMetropolitan == true { multiplier += 0.12 }
        if let population = district.population, population > 100_000 { multiplier += 0.06 }
        let raw = base * multiplier * factor(forDistrictId: district.apiId)
        return (min(max(raw, 14_000), 32_000) / 100).rounded() * 100
    }

    /// Konut m² fiyatından türetilen varsayılan inşaat maliyeti.
    static func marketConstructionCostPerM2(housePricePerM2: Double) -> Double {
        let raw = housePricePerM2 * 0.16
        return (min(max(raw, 14_000), 32_000) / 100).rounded() * 100
    }
}
