// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Ücretsiz idari veriden ilçe fiyat katsayısı — TCMB il ortalamasına uygulanır.
enum DistrictPricePremium {
    /// İl ortalamasına göre ilçe çarpanı (1.0 – 3.5; piyasa tabanı varsa ona göre).
    static func multiplier(district: DistrictIndex, province: ProvinceIndex) -> Double {
        let tcmb = TCMBReferenceStore.resolvedPrice(forPlate: province.plateNumber)?.housePricePerM2
            ?? PriceCalibrationStore.provincePrice(from: province.avgHousePrice, plateNumber: province.plateNumber)

        if let market = MarketPremiumStore.districtMultiplier(districtId: district.apiId, tcmbHousePerM2: tcmb) {
            return market
        }

        if let anchorMultiplier = PriceEngine.anchorMultiplier(forDistrictId: district.apiId) {
            // Prestij / turizm bölgelerinde 1.0 altına düşürmeyi engelle (TCMB tabanı).
            return min(max(anchorMultiplier, 1.0), 3.5)
        }

        return heuristicMultiplier(district: district, province: province)
    }

    private static func heuristicMultiplier(district: DistrictIndex, province: ProvinceIndex) -> Double {
        var factor = 1.0

        let totalPop = province.districts.compactMap(\.population).reduce(0, +)
        if let pop = district.population, totalPop > 0 {
            let share = Double(pop) / Double(totalPop)
            factor += min(share * 4.0, 0.45)
        }

        if let neighborhoods = district.neighborhoodCount {
            switch neighborhoods {
            case 25...: factor += 0.16
            case 15..<25: factor += 0.11
            case 8..<15: factor += 0.06
            case 3..<8: factor += 0.02
            default: factor -= 0.08
            }
        }

        if let villages = district.villageCount, villages > 18,
           (district.neighborhoodCount ?? 0) < 3 {
            factor -= 0.12
        }

        if province.isMetropolitan == true {
            factor += 0.06
        }

        if let pop = district.population, let area = district.areaKm2, area > 5 {
            let density = Double(pop) / area
            if density > 2_500 { factor += 0.18 }
            else if density > 1_000 { factor += 0.11 }
            else if density > 400 { factor += 0.05 }
            else if density < 60 { factor -= 0.08 }
            else if density < 120 { factor -= 0.04 }
        }

        let ranked = province.districts.sorted {
            ($0.population ?? 0) > ($1.population ?? 0)
        }
        if let rank = ranked.firstIndex(where: { $0.apiId == district.apiId }) {
            switch rank {
            case 0: factor += 0.14
            case 1: factor += 0.08
            case 2 where province.isMetropolitan == true: factor += 0.04
            default:
                if rank >= max(ranked.count - 2, 1) { factor -= 0.06 }
            }
        }

        // Hiçbir ilçe TCMB il ortalamasının altına düşmez.
        return min(max(factor, 1.0), 3.5)
    }
}
