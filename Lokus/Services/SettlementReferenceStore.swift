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
    private static var indexLoadTask: Task<Void, Never>?
    private static let indexLock = NSLock()

    static func reloadCache() {
        indexLock.lock()
        cachedIndex = nil
        indexLoadTask?.cancel()
        indexLoadTask = nil
        indexLock.unlock()

        searchLock.lock()
        searchEntries = nil
        searchBuckets = [:]
        searchLoadTask?.cancel()
        searchLoadTask = nil
        searchLock.unlock()
    }

    /// 24 MB referans fiyat indeksini arka planda (Main Thread'i kilitlemeden) hazırlar.
    static func preloadReferenceIndex() {
        indexLock.lock()
        let ready = cachedIndex != nil
        let loading = indexLoadTask != nil
        indexLock.unlock()
        guard !ready, !loading else { return }

        let task = Task.detached(priority: .utility) {
            _ = Self.decodeAndCacheIndex()
        }
        indexLock.lock()
        indexLoadTask = task
        indexLock.unlock()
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

    struct SearchItem: Identifiable {
        let id: Int
        let name: String
        let isVillage: Bool
        let districtName: String
        let provinceName: String
        let coordinate: CLLocationCoordinate2D
    }

    private struct SearchIndexFile: Codable {
        let version: String
        let count: Int
        let items: [SearchIndexRow]
    }

    private struct SearchIndexRow: Codable {
        let id: Int
        let name: String
        let key: String
        let district: String
        let province: String
        let village: Bool
        let lat: Double
        let lng: Double
    }

    private struct SearchEntry {
        let id: Int
        let name: String
        let key: String
        let isVillage: Bool
        let districtName: String
        let provinceName: String
        let lat: Double
        let lng: Double
    }

    private static var searchEntries: [SearchEntry]?
    private static var searchBuckets: [String: [Int]] = [:]
    private static var searchLoadTask: Task<Void, Never>?
    private static let searchLock = NSLock()

    /// Keşfet açılışında arama indeksini arka planda hazırlar (UI kilidi olmasın).
    static func preloadSearchIndex() {
        searchLock.lock()
        let ready = searchEntries != nil
        let loading = searchLoadTask != nil
        searchLock.unlock()
        guard !ready, !loading else { return }

        let task = Task.detached(priority: .utility) {
            _ = Self.loadSearchCatalog()
        }
        searchLock.lock()
        searchLoadTask = task
        searchLock.unlock()
    }

    /// Mahalle/köy adına göre hafif indeksle ara.
    static func search(query: String, limit: Int = 40) -> [SearchItem] {
        var cleaned = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = GeoUtils.turkishLowercased(cleaned)
        for suffix in [" mahallesi", " mahalle", " mah.", " mh.", " mh", " köyü", " koyu", " köy", " koy"]
        where lower.hasSuffix(suffix) {
            cleaned = String(cleaned.dropLast(suffix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            break
        }
        let key = GeoUtils.normalize(cleaned)
        guard key.count >= 2 else { return [] }

        guard let snapshot = searchSnapshot() else {
            preloadSearchIndex()
            return []
        }
        let catalog = snapshot.entries
        let buckets = snapshot.buckets

        let prefix = String(key.prefix(2))
        let candidateIndices = buckets[prefix] ?? Array(catalog.indices)

        var scored: [(SearchItem, Int)] = []
        scored.reserveCapacity(min(limit * 4, 64))

        for idx in candidateIndices {
            let entry = catalog[idx]
            let score: Int
            if entry.key == key { score = 100 }
            else if entry.key.hasPrefix(key) { score = 80 }
            else if key.count >= 3, entry.key.contains(key) { score = 55 }
            else { continue }

            scored.append((
                SearchItem(
                    id: entry.id,
                    name: entry.name,
                    isVillage: entry.isVillage,
                    districtName: entry.districtName,
                    provinceName: entry.provinceName,
                    coordinate: CLLocationCoordinate2D(latitude: entry.lat, longitude: entry.lng)
                ),
                score
            ))
        }

        scored.sort {
            if $0.1 != $1.1 { return $0.1 > $1.1 }
            let metro0 = Self.metroBoost(province: $0.0.provinceName)
            let metro1 = Self.metroBoost(province: $1.0.provinceName)
            if metro0 != metro1 { return metro0 > metro1 }
            return $0.0.name.count < $1.0.name.count
        }

        var seen = Set<Int>()
        var result: [SearchItem] = []
        for item in scored {
            guard seen.insert(item.0.id).inserted else { continue }
            result.append(item.0)
            if result.count >= limit { break }
        }
        return result
    }

    private static func metroBoost(province: String) -> Int {
        switch GeoUtils.normalize(province) {
        case "istanbul": return 5
        case "ankara", "izmir": return 4
        case "bursa", "antalya", "mugla": return 3
        default: return 0
        }
    }

    private struct SearchSnapshot {
        let entries: [SearchEntry]
        let buckets: [String: [Int]]
    }

    private static func searchSnapshot() -> SearchSnapshot? {
        searchLock.lock()
        defer { searchLock.unlock() }
        guard let ready = searchEntries else { return nil }
        return SearchSnapshot(entries: ready, buckets: searchBuckets)
    }

    @discardableResult
    private static func loadSearchCatalog() -> [SearchEntry]? {
        searchLock.lock()
        if let searchEntries {
            searchLock.unlock()
            return searchEntries
        }
        searchLock.unlock()

        let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "settlement_search_index",
            cacheKey: "settlement_search_index"
        )
        guard let data else { return nil }

        guard let compact = try? JSONDecoder().decode(SearchIndexFile.self, from: data) else {
            return nil
        }
        let entries = compact.items.map {
            SearchEntry(
                id: $0.id,
                name: $0.name,
                key: $0.key,
                isVillage: $0.village,
                districtName: $0.district,
                provinceName: $0.province,
                lat: $0.lat,
                lng: $0.lng
            )
        }

        var buckets: [String: [Int]] = [:]
        buckets.reserveCapacity(512)
        for (idx, entry) in entries.enumerated() {
            let p = String(entry.key.prefix(2))
            guard p.count == 2 else { continue }
            buckets[p, default: []].append(idx)
        }

        searchLock.lock()
        searchEntries = entries
        searchBuckets = buckets
        searchLock.unlock()
        return entries
    }

    private static func loadIndex() -> Index? {
        indexLock.lock()
        if let cachedIndex {
            indexLock.unlock()
            return cachedIndex
        }
        indexLock.unlock()

        if Thread.isMainThread {
            preloadReferenceIndex()
            return nil
        }

        return decodeAndCacheIndex()
    }

    @discardableResult
    private static func decodeAndCacheIndex() -> Index? {
        indexLock.lock()
        if let cachedIndex {
            indexLock.unlock()
            return cachedIndex
        }
        indexLock.unlock()

        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "settlement_reference_prices",
            cacheKey: "settlement_reference_prices"
        ),
              let index = try? JSONDecoder().decode(Index.self, from: data) else {
            return nil
        }
        indexLock.lock()
        cachedIndex = index
        indexLoadTask = nil
        indexLock.unlock()
        return index
    }
}
