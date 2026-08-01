// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Türkiye geneli mahalle/köy referans fiyatları — ETL'de önceden hesaplanmış 3 referans noktası.
enum SettlementReferenceStore {
    static let comparableCount = 3

    struct ReferencePoint: Codable, Equatable {
        let id: Int
        let name: String
        let distKm: Double
        let housePricePerM2: Double
        let landPricePerM2: Double
    }

    struct SettlementRecord: Codable, Identifiable {
        let id: Int
        let name: String
        let type: String
        let population: Int?
        let lat: Double
        let lng: Double
        let housePricePerM2: Double
        let landPricePerM2: Double
        let references: [ReferencePoint]
        let referenceHousePerM2: Double
        let referenceLandPerM2: Double

        var coordinate: CLLocationCoordinate2D {
            CLLocationCoordinate2D(latitude: lat, longitude: lng)
        }

        var isVillage: Bool { type == "village" }

        var hasPrecomputedReferences: Bool {
            references.count >= SettlementReferenceStore.comparableCount
        }
    }

    struct DistrictBucket: Codable {
        let districtId: Int
        let districtName: String
        let provinceName: String
        let provincePlate: Int
        let settlements: [SettlementRecord]
    }

    private struct Index: Codable {
        let version: String
        let lastUpdated: String
        let comparableCount: Int
        let methodology: String?
        let districts: [String: DistrictBucket]
    }

    struct ComparableSample: Identifiable, Equatable {
        let id: Int
        let name: String
        let distanceKm: Double
        let housePricePerM2: Double
        let landPricePerM2: Double
    }

    struct ReferenceResult: Equatable {
        let housePricePerM2: Double
        let landPricePerM2: Double
        let comparables: [ComparableSample]
        let targetName: String?
        let districtName: String
        let provinceName: String
        let dataVersion: String
        let usedNearestFallback: Bool
    }

    private static var cachedIndex: Index?

    static func reloadCache() {
        cachedIndex = nil
    }

    /// Seçilen yerleşimin önceden hesaplanmış 3 referans ortalaması (veya en yakın kayıt).
    static func reference(
        districtId: Int,
        provincePlate: Int,
        coordinate: CLLocationCoordinate2D?,
        settlementApiId: Int? = nil,
        settlementName: String? = nil
    ) -> ReferenceResult? {
        guard let index = loadIndex() else { return nil }

        if let bucket = index.districts[String(districtId)],
           let result = resolveFromBucket(
               bucket,
               coordinate: coordinate,
               settlementApiId: settlementApiId,
               settlementName: settlementName,
               dataVersion: index.version,
               usedNearestFallback: false
           ) {
            return result
        }

        return resolveFromProvince(
            index: index,
            districtId: districtId,
            provincePlate: provincePlate,
            coordinate: coordinate,
            settlementApiId: settlementApiId,
            settlementName: settlementName
        )
    }

    private static func resolveFromBucket(
        _ bucket: DistrictBucket,
        coordinate: CLLocationCoordinate2D?,
        settlementApiId: Int?,
        settlementName: String?,
        dataVersion: String,
        usedNearestFallback: Bool
    ) -> ReferenceResult? {
        guard !bucket.settlements.isEmpty else { return nil }

        if let target = findSettlement(
            in: bucket.settlements,
            settlementApiId: settlementApiId,
            settlementName: settlementName,
            coordinate: coordinate
        ), target.hasPrecomputedReferences {
            return makeResult(
                from: target,
                bucket: bucket,
                dataVersion: dataVersion,
                usedNearestFallback: usedNearestFallback
            )
        }

        guard let anchor = coordinate ?? resolveAnchorCoordinate(
            pool: bucket.settlements,
            settlementApiId: settlementApiId,
            settlementName: settlementName
        ) else { return nil }

        let nearest = bucket.settlements
            .map { ($0, GeoUtils.haversineDistance(from: anchor, to: $0.coordinate)) }
            .sorted { $0.1 < $1.1 }
            .first?.0

        guard let nearest, nearest.hasPrecomputedReferences else { return nil }

        return makeResult(
            from: nearest,
            bucket: bucket,
            dataVersion: dataVersion,
            usedNearestFallback: true,
            targetName: settlementName
        )
    }

    private static func resolveFromProvince(
        index: Index,
        districtId: Int,
        provincePlate: Int,
        coordinate: CLLocationCoordinate2D?,
        settlementApiId: Int?,
        settlementName: String?
    ) -> ReferenceResult? {
        var pool: [SettlementRecord] = []
        for bucket in index.districts.values where bucket.provincePlate == provincePlate {
            pool.append(contentsOf: bucket.settlements)
        }
        guard !pool.isEmpty else { return nil }

        let primaryBucket = index.districts[String(districtId)]
        let bucket = primaryBucket ?? DistrictBucket(
            districtId: districtId,
            districtName: "—",
            provinceName: pool[0].name,
            provincePlate: provincePlate,
            settlements: pool
        )

        if let target = findSettlement(
            in: pool,
            settlementApiId: settlementApiId,
            settlementName: settlementName,
            coordinate: coordinate
        ), target.hasPrecomputedReferences {
            return makeResult(
                from: target,
                bucket: bucket,
                dataVersion: index.version,
                usedNearestFallback: false
            )
        }

        guard let anchor = coordinate ?? resolveAnchorCoordinate(
            pool: pool,
            settlementApiId: settlementApiId,
            settlementName: settlementName
        ) else { return nil }

        let nearest = pool
            .filter(\.hasPrecomputedReferences)
            .map { ($0, GeoUtils.haversineDistance(from: anchor, to: $0.coordinate)) }
            .sorted { $0.1 < $1.1 }
            .first?.0

        guard let nearest else { return nil }

        return makeResult(
            from: nearest,
            bucket: bucket,
            dataVersion: index.version,
            usedNearestFallback: true,
            targetName: settlementName
        )
    }

    private static func makeResult(
        from settlement: SettlementRecord,
        bucket: DistrictBucket,
        dataVersion: String,
        usedNearestFallback: Bool,
        targetName: String? = nil
    ) -> ReferenceResult {
        let comparables = settlement.references.prefix(comparableCount).map { ref in
            ComparableSample(
                id: ref.id,
                name: ref.name,
                distanceKm: ref.distKm,
                housePricePerM2: ref.housePricePerM2,
                landPricePerM2: ref.landPricePerM2
            )
        }

        return ReferenceResult(
            housePricePerM2: settlement.referenceHousePerM2,
            landPricePerM2: settlement.referenceLandPerM2,
            comparables: Array(comparables),
            targetName: targetName ?? settlement.name,
            districtName: bucket.districtName,
            provinceName: bucket.provinceName,
            dataVersion: dataVersion,
            usedNearestFallback: usedNearestFallback
        )
    }

    private static func findSettlement(
        in pool: [SettlementRecord],
        settlementApiId: Int?,
        settlementName: String?,
        coordinate: CLLocationCoordinate2D?
    ) -> SettlementRecord? {
        if let settlementApiId,
           let match = pool.first(where: { $0.id == settlementApiId }) {
            return match
        }

        if let settlementName, !settlementName.isEmpty,
           let match = pool.first(where: { GeoUtils.namesMatch($0.name, settlementName) }) {
            return match
        }

        if let settlementName, !settlementName.isEmpty {
            let key = GeoUtils.normalize(settlementName)
            if let match = pool.first(where: { GeoUtils.normalize($0.name) == key }) {
                return match
            }
        }

        if let coordinate {
            return pool
                .map { ($0, GeoUtils.haversineDistance(from: coordinate, to: $0.coordinate)) }
                .sorted { $0.1 < $1.1 }
                .first?.0
        }

        return nil
    }

    private static func resolveAnchorCoordinate(
        pool: [SettlementRecord],
        settlementApiId: Int?,
        settlementName: String?
    ) -> CLLocationCoordinate2D? {
        findSettlement(
            in: pool,
            settlementApiId: settlementApiId,
            settlementName: settlementName,
            coordinate: nil
        )?.coordinate
    }

    private static func loadIndex() -> Index? {
        if let cachedIndex { return cachedIndex }
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "settlement_reference_prices",
            cacheKey: "settlement_reference_prices"
        ),
              let index = try? JSONDecoder().decode(Index.self, from: data) else {
            return nil
        }
        cachedIndex = index
        return index
    }
}
