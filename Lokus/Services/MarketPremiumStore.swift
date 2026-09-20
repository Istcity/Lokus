// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Piyasa prestij referansları — sabit snapshot + makro karışımlı ölçekleme.
///
/// ```
/// growth = 0.60·(TCMB_now/TCMB_ref) + 0.25·(CPI_now/CPI_ref) + 0.15·(USDTRY_now/USDTRY_ref)
/// growth = max(growth, 1.0)   // prestij tabanı aşağı çekilmez
/// currentFloor = referenceFloor × growth
/// finalFloor   = max(currentTCMB, currentFloor)
/// ```
///
/// Ağırlıklar `macroIndex.weights` ile JSON’dan okunur; yoksa yukarıdaki varsayılanlar.
enum MarketPremiumStore {
    private static var index: MarketPremiumIndex? = load()

    static func reloadCache() {
        index = load()
    }

    /// Referans dönem (ör. 2026-Q1).
    static var referencePeriod: String? { index?.referencePeriod ?? index?.macroIndex?.referencePeriod }

    static var dataVersion: String? { index?.version }

    /// Karışımlı büyüme çarpanı (≥ 1).
    static func scaleFactor(provincePlate: Int, currentTCMB: Double?) -> Double {
        let tcmbRatio: Double = {
            guard let currentTCMB, currentTCMB > 0,
                  let ref = referenceTCMB(forPlate: provincePlate),
                  ref > 0 else { return 1 }
            return currentTCMB / ref
        }()
        return blendedGrowth(tcmbRatio: tcmbRatio)
    }

    /// Geriye uyum: `currentTCMB` zorunlu eski imza.
    static func scaleFactor(provincePlate: Int, currentTCMB: Double) -> Double {
        scaleFactor(provincePlate: provincePlate, currentTCMB: Optional(currentTCMB))
    }

    /// İlçe için ölçeklenmiş piyasa tabanı (₺/m²); yoksa nil.
    static func districtFloor(districtId: Int, currentTCMB: Double? = nil) -> Double? {
        guard let row = index?.districtFloors[String(districtId)] else { return nil }
        let plate = row.provincePlate
        let scaled: Double
        if let plate {
            scaled = row.housePerM2 * scaleFactor(provincePlate: plate, currentTCMB: currentTCMB)
        } else if let currentTCMB, let ref = row.referenceTCMB, ref > 0 {
            scaled = row.housePerM2 * blendedGrowth(tcmbRatio: max(currentTCMB / ref, 0))
        } else {
            scaled = row.housePerM2 * blendedGrowth(tcmbRatio: 1)
        }
        return round(scaled / 500) * 500
    }

    /// Mahalle için ölçeklenmiş piyasa tabanı (₺/m²).
    static func neighborhoodFloor(
        settlementName: String,
        provincePlate: Int,
        currentTCMB: Double? = nil
    ) -> Double? {
        guard let raw = rawNeighborhoodReference(settlementName: settlementName) else { return nil }
        let scaled = raw * scaleFactor(provincePlate: provincePlate, currentTCMB: currentTCMB)
        return round(scaled / 500) * 500
    }

    /// TCMB + ölçekli ilçe + ölçekli mahalle tabanlarının en büyüğü.
    static func effectiveHouseFloor(
        districtId: Int,
        settlementName: String,
        provincePlate: Int,
        tcmbHousePerM2: Double?
    ) -> Double {
        var floor = tcmbHousePerM2 ?? 0
        if let district = districtFloor(districtId: districtId, currentTCMB: tcmbHousePerM2) {
            floor = max(floor, district)
        }
        if let neighborhood = neighborhoodFloor(
            settlementName: settlementName,
            provincePlate: provincePlate,
            currentTCMB: tcmbHousePerM2
        ) {
            floor = max(floor, neighborhood)
        }
        return floor > 0 ? round(floor / 500) * 500 : 0
    }

    /// Sabit prestij çarpanı: `referenceFloor / referenceTCMB` (zamandan bağımsız).
    /// Güncel tahmin: `currentTCMB × multiplier`.
    static func districtMultiplier(districtId: Int, tcmbHousePerM2: Double) -> Double? {
        guard let row = index?.districtFloors[String(districtId)] else { return nil }

        let refTCMB: Double? = {
            if let explicit = row.referenceTCMB, explicit > 0 { return explicit }
            if let plate = row.provincePlate { return referenceTCMB(forPlate: plate) }
            return nil
        }()

        if let refTCMB, refTCMB > 0 {
            return min(max(row.housePerM2 / refTCMB, 0.55), 4.0)
        }

        guard tcmbHousePerM2 > 0 else { return nil }
        return min(max(row.housePerM2 / tcmbHousePerM2, 0.55), 4.0)
    }

    /// Ham (ölçeksiz) ilçe referansı var mı.
    static func hasDistrictReference(districtId: Int) -> Bool {
        index?.districtFloors[String(districtId)] != nil
    }

    /// Ham (ölçeksiz) mahalle referansı var mı.
    static func hasNeighborhoodReference(settlementName: String) -> Bool {
        rawNeighborhoodReference(settlementName: settlementName) != nil
    }

    /// UI / metodoloji notu için kısa açıklama.
    static func scalingNote(provincePlate: Int, currentTCMB: Double?) -> String? {
        let factor = scaleFactor(provincePlate: provincePlate, currentTCMB: currentTCMB)
        let period = referencePeriod ?? "referans"
        let components = growthComponents(provincePlate: provincePlate, currentTCMB: currentTCMB)
        if abs(factor - 1) < 0.005 {
            return "Prestij \(period) · TCMB+TÜFE+USD ×1,00"
        }
        var note = String(format: "Prestij \(period) · TCMB+TÜFE+USD ×%.2f", factor)
        if let components {
            note += String(
                format: " (T×%.2f · E×%.2f · $×%.2f)",
                components.tcmbRatio,
                components.cpiRatio,
                components.fxRatio
            )
        }
        return note
    }

    // MARK: - Private

    private struct GrowthComponents {
        let tcmbRatio: Double
        let cpiRatio: Double
        let fxRatio: Double
        let growth: Double
    }

    private static func growthComponents(
        provincePlate: Int,
        currentTCMB: Double?
    ) -> GrowthComponents? {
        let tcmbRatio: Double = {
            guard let currentTCMB, currentTCMB > 0,
                  let ref = referenceTCMB(forPlate: provincePlate),
                  ref > 0 else { return 1 }
            return currentTCMB / ref
        }()
        return growthComponents(tcmbRatio: tcmbRatio)
    }

    private static func growthComponents(tcmbRatio: Double) -> GrowthComponents {
        let macro = index?.macroIndex
        let weights = macro?.weights
        var wT = weights?.tcmb ?? 0.60
        var wC = weights?.cpi ?? 0.25
        var wF = weights?.fx ?? 0.15
        let sum = wT + wC + wF
        if sum > 0 {
            wT /= sum
            wC /= sum
            wF /= sum
        }

        let cpiRatio: Double = {
            guard let cpi = macro?.cpiIndex, cpi.reference > 0, cpi.current > 0 else { return 1 }
            return cpi.current / cpi.reference
        }()
        let fxRatio: Double = {
            guard let fx = macro?.usdTry, fx.reference > 0, fx.current > 0 else { return 1 }
            return fx.current / fx.reference
        }()

        let raw = wT * tcmbRatio + wC * cpiRatio + wF * fxRatio
        let growth = max(raw, 1.0)
        return GrowthComponents(
            tcmbRatio: tcmbRatio,
            cpiRatio: cpiRatio,
            fxRatio: fxRatio,
            growth: growth
        )
    }

    private static func blendedGrowth(tcmbRatio: Double) -> Double {
        growthComponents(tcmbRatio: tcmbRatio).growth
    }

    private static func rawNeighborhoodReference(settlementName: String) -> Double? {
        let key = GeoUtils.normalize(settlementName)
        guard !key.isEmpty else { return nil }
        if let direct = index?.neighborhoodFloors[key]?.housePerM2 {
            return direct
        }
        let matches = (index?.neighborhoodFloors ?? [:]).compactMap { name, row -> (String, Double)? in
            guard name.count >= 4, key.contains(name) else { return nil }
            return (name, row.housePerM2)
        }
        return matches.max(by: { $0.0.count < $1.0.count })?.1
    }

    private static func referenceTCMB(forPlate plate: Int) -> Double? {
        if let bundled = index?.referenceTCMBByPlate[String(plate)]?.housePricePerM2, bundled > 0 {
            return bundled
        }
        if let row = index?.districtFloors.values.first(where: { $0.provincePlate == plate }),
           let ref = row.referenceTCMB, ref > 0 {
            return ref
        }
        return nil
    }

    private static func load() -> MarketPremiumIndex? {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "market_premium_locations",
            cacheKey: "market_premium_locations"
        ) else { return nil }
        return try? JSONDecoder().decode(MarketPremiumIndex.self, from: data)
    }
}

private struct MarketPremiumIndex: Codable {
    let version: String
    let lastUpdated: String?
    let source: String?
    let notes: String?
    let referencePeriod: String?
    let referenceNationalAverage: Double?
    let referenceTCMBByPlate: [String: MarketReferenceTCMB]
    let districtFloors: [String: MarketDistrictFloor]
    let neighborhoodFloors: [String: MarketNeighborhoodFloor]
    let scalingModel: MarketScalingModel?
    let macroIndex: MarketMacroIndex?
    let listingSamples: [MarketListingSample]?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(String.self, forKey: .version)
        lastUpdated = try c.decodeIfPresent(String.self, forKey: .lastUpdated)
        source = try c.decodeIfPresent(String.self, forKey: .source)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        referencePeriod = try c.decodeIfPresent(String.self, forKey: .referencePeriod)
        referenceNationalAverage = try c.decodeIfPresent(Double.self, forKey: .referenceNationalAverage)
        referenceTCMBByPlate = try c.decodeIfPresent([String: MarketReferenceTCMB].self, forKey: .referenceTCMBByPlate) ?? [:]
        districtFloors = try c.decode([String: MarketDistrictFloor].self, forKey: .districtFloors)
        neighborhoodFloors = try c.decode([String: MarketNeighborhoodFloor].self, forKey: .neighborhoodFloors)
        scalingModel = try c.decodeIfPresent(MarketScalingModel.self, forKey: .scalingModel)
        macroIndex = try c.decodeIfPresent(MarketMacroIndex.self, forKey: .macroIndex)
        listingSamples = try c.decodeIfPresent([MarketListingSample].self, forKey: .listingSamples)
    }
}

private struct MarketReferenceTCMB: Codable {
    let provinceName: String?
    let housePricePerM2: Double
    let period: String?
}

private struct MarketDistrictFloor: Codable {
    let districtName: String?
    let provinceName: String?
    let provincePlate: Int?
    let housePerM2: Double
    let referenceTCMB: Double?
    let referenceMultiple: Double?
    let source: String?
}

private struct MarketNeighborhoodFloor: Codable {
    let housePerM2: Double
    let source: String?
}

private struct MarketScalingModel: Codable {
    let formula: String?
    let description: String?
    let clampMultipleMin: Double?
    let clampMultipleMax: Double?
}

private struct MarketMacroIndex: Codable {
    let referenceDate: String?
    let referencePeriod: String?
    let cpiIndex: MarketMacroSeries?
    let usdTry: MarketMacroSeries?
    let weights: MarketMacroWeights?
    let projectedDriftNote: String?
}

private struct MarketMacroSeries: Codable {
    let reference: Double
    let current: Double
    let source: String?
    let asOf: String?
}

private struct MarketMacroWeights: Codable {
    let tcmb: Double?
    let cpi: Double?
    let fx: Double?
}

private struct MarketListingSample: Codable {
    let region: String
    let count: Int?
    let medianAskPerM2: Double?
    let observed: String?
    let note: String?
}
