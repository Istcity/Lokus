// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

struct DistrictRentalYield: Identifiable, Equatable {
    let id: Int
    let districtName: String
    let provinceName: String
    let coordinate: CLLocationCoordinate2D
    let yieldPercent: Double
    let impliedMonthlyRentPerM2: Double
    let housePricePerM2: Double

    static func == (lhs: DistrictRentalYield, rhs: DistrictRentalYield) -> Bool {
        lhs.id == rhs.id && lhs.yieldPercent == rhs.yieldPercent
    }
}

/// İlçe bazlı kira getirisi tahmini — harita katmanı için.
enum RentalYieldAnalyzer {
    private static var cached: [DistrictRentalYield]?

    static func invalidateCache() {
        cached = nil
    }

    static func districtYields() -> [DistrictRentalYield] {
        if let cached { return cached }
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "district_price_anchors",
            cacheKey: "district_price_anchors"
        ),
              let index = try? JSONDecoder().decode(DistrictPriceAnchorIndex.self, from: data),
              let admin = try? AdministrativeDataStore.shared.loadIndex() else {
            return []
        }

        var results: [DistrictRentalYield] = []
        for (key, anchor) in index.anchors {
            guard let districtId = Int(key),
                  let center = DistrictCenterReferenceStore.coordinate(forDistrictKey: key) else { continue }

            let house = anchor.housePricePerM2
            let land = anchor.landPricePerM2
            let typicalLand = 500.0
            let investment = typicalLand * land + typicalLand * anchor.landRatio * house
            let monthlyRent = typicalLand * anchor.landRatio * house * 0.004
            let yield = ROIFormulas.rentalYield(monthlyRent: monthlyRent, totalInvestment: investment)

            results.append(
                DistrictRentalYield(
                    id: districtId,
                    districtName: anchor.districtName,
                    provinceName: anchor.provinceName,
                    coordinate: center,
                    yieldPercent: yield,
                    impliedMonthlyRentPerM2: monthlyRent / max(typicalLand * anchor.landRatio, 1),
                    housePricePerM2: house
                )
            )
        }
        _ = admin
        cached = results.sorted { $0.yieldPercent > $1.yieldPercent }
        return cached ?? []
    }

    static func yield(at coordinate: CLLocationCoordinate2D) -> DistrictRentalYield? {
        let yields = districtYields()
        guard !yields.isEmpty else { return nil }
        var best: DistrictRentalYield?
        var bestDist = Double.greatestFiniteMagnitude
        for item in yields {
            let d = GeoUtils.haversineDistance(from: coordinate, to: item.coordinate)
            if d < bestDist {
                bestDist = d
                best = item
            }
        }
        return best
    }

    static func colorBand(for yieldPercent: Double) -> String {
        switch yieldPercent {
        case 6...: "SuccessGreen"
        case 4..<6: "WarningAmber"
        default: "DangerRed"
        }
    }
}
