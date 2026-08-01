// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Belediye emlak vergisi rayiç cetveli — resmi arsa m² + konut eşdeğeri.
enum MunicipalRayicStore {
    struct DistrictReference: Codable {
        let districtId: Int
        let districtName: String
        let provinceName: String
        let plateNumber: Int
        let landRayicPerM2: Double
        let houseEquivalentPerM2: Double
        let rayicMultiplier: Double
        let period: String
        let source: String
        let isOfficial: Bool
        let isPremium: Bool?
    }

    struct NeighborhoodReference: Codable {
        let provinceName: String
        let districtName: String
        let districtId: Int
        let neighborhoodName: String
        let landRayicPerM2: Double
        let houseEquivalentPerM2: Double
        let rayicMultiplier: Double?
        let isPremium: Bool?
        let period: String
        let source: String
    }

    private struct Index: Codable {
        let period: String
        let source: String
        let districts: [String: DistrictReference]
        let neighborhoods: [String: NeighborhoodReference]
    }

    struct ResolvedReference {
        let houseEquivalentPerM2: Double
        let landRayicPerM2: Double
        let period: String
        let source: String
        let scope: String
        let isNeighborhoodScope: Bool
        let isPremiumHotspot: Bool
        let rayicMultiplier: Double
    }

    private static var cachedIndex: Index?

    static func reloadCache() {
        cachedIndex = nil
    }

    static func reference(
        districtId: Int,
        neighborhoodName: String? = nil,
        provinceName: String? = nil,
        districtName: String? = nil
    ) -> ResolvedReference? {
        guard let index = loadIndex() else { return nil }

        if let neighborhoodName,
           let neighborhood = resolveNeighborhood(
               index: index,
               districtId: districtId,
               neighborhoodName: neighborhoodName,
               provinceName: provinceName,
               districtName: districtName
           ) {
            return ResolvedReference(
                houseEquivalentPerM2: neighborhood.houseEquivalentPerM2,
                landRayicPerM2: neighborhood.landRayicPerM2,
                period: neighborhood.period,
                source: neighborhood.source,
                scope: neighborhood.neighborhoodName,
                isNeighborhoodScope: true,
                isPremiumHotspot: neighborhood.isPremium == true,
                rayicMultiplier: neighborhood.rayicMultiplier ?? 1.0
            )
        }

        guard let district = index.districts[String(districtId)] else { return nil }
        return ResolvedReference(
            houseEquivalentPerM2: district.houseEquivalentPerM2,
            landRayicPerM2: district.landRayicPerM2,
            period: district.period,
            source: district.source,
            scope: district.districtName,
            isNeighborhoodScope: false,
            isPremiumHotspot: district.isPremium == true,
            rayicMultiplier: district.rayicMultiplier
        )
    }

    static func multiplier(forDistrictId districtId: Int, provinceTCMB: Double) -> Double? {
        guard provinceTCMB > 0,
              let district = loadIndex()?.districts[String(districtId)] else {
            return nil
        }
        return district.houseEquivalentPerM2 / provinceTCMB
    }

    private static func resolveNeighborhood(
        index: Index,
        districtId: Int,
        neighborhoodName: String,
        provinceName: String?,
        districtName: String?
    ) -> NeighborhoodReference? {
        let key = GeoUtils.normalize(neighborhoodName)
        guard !key.isEmpty else { return nil }

        if let match = index.neighborhoods.values.first(where: {
            $0.districtId == districtId && GeoUtils.namesMatch($0.neighborhoodName, neighborhoodName)
        }) {
            return match
        }

        if let provinceName, let districtName {
            let plateKey = GeoUtils.normalize(provinceName)
            let districtKey = GeoUtils.normalize(districtName)
            let composite = "\(plateKey)|\(districtKey)|\(key)"
            if let match = index.neighborhoods.values.first(where: {
                GeoUtils.normalize($0.provinceName) == plateKey
                    && GeoUtils.normalize($0.districtName) == districtKey
                    && GeoUtils.namesMatch($0.neighborhoodName, neighborhoodName)
            }) {
                return match
            }
            _ = composite
        }

        return index.neighborhoods.values.first {
            $0.districtId == districtId && GeoUtils.normalize($0.neighborhoodName) == key
        }
    }

    private static func loadIndex() -> Index? {
        if let cachedIndex { return cachedIndex }
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "municipal_rayic_references",
            cacheKey: "municipal_rayic_references"
        ),
              let index = try? JSONDecoder().decode(Index.self, from: data) else {
            return nil
        }
        cachedIndex = index
        return index
    }
}
