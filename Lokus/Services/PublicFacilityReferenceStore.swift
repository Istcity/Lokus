// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Türkiye hastane ve okul statik indeksi.
enum PublicFacilityReferenceStore {
    private static var cachedIndex: TurkeyPublicFacilitiesIndex?
    private static var loadTask: Task<Void, Never>?
    private static let lock = NSLock()

    static func preload() {
        lock.lock()
        let ready = cachedIndex != nil
        let loading = loadTask != nil
        lock.unlock()
        guard !ready, !loading else { return }

        let task = Task.detached(priority: .utility) {
            _ = Self.decodeAndCache()
        }
        lock.lock()
        loadTask = task
        lock.unlock()
    }

    static func reloadCache() {
        lock.lock()
        cachedIndex = nil
        loadTask?.cancel()
        loadTask = nil
        lock.unlock()
    }

    private static var index: TurkeyPublicFacilitiesIndex? {
        lock.lock()
        if let cachedIndex {
            lock.unlock()
            return cachedIndex
        }
        lock.unlock()

        if Thread.isMainThread {
            preload()
            return nil
        }
        return decodeAndCache()
    }

    static var isLoaded: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cachedIndex != nil
    }

    static var hospitalCount: Int { index?.hospitalCount ?? 0 }

    static var schoolCount: Int { index?.schoolCount ?? 0 }

    static var version: String { index?.version ?? "—" }

    static var lastUpdated: String { index?.lastUpdated ?? "—" }

    static func hospitals(inProvince provinceName: String?) -> [PublicFacility] {
        guard let index else { return [] }
        guard let provinceName, !provinceName.isEmpty else { return index.hospitals }
        return index.hospitals.filter {
            guard let p = $0.province else { return false }
            return GeoUtils.namesMatch(p, provinceName)
        }
    }

    static func schools(inProvince provinceName: String?) -> [PublicFacility] {
        guard let index else { return [] }
        guard let provinceName, !provinceName.isEmpty else { return index.schools }
        return index.schools.filter {
            guard let p = $0.province else { return false }
            return GeoUtils.namesMatch(p, provinceName)
        }
    }

    static func allHospitals() -> [PublicFacility] { index?.hospitals ?? [] }

    static func allSchools() -> [PublicFacility] { index?.schools ?? [] }

    @discardableResult
    private static func decodeAndCache() -> TurkeyPublicFacilitiesIndex? {
        lock.lock()
        if let cachedIndex {
            lock.unlock()
            return cachedIndex
        }
        lock.unlock()

        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "turkey_public_facilities",
            cacheKey: "turkey_public_facilities"
        ),
              let decoded = try? JSONDecoder().decode(TurkeyPublicFacilitiesIndex.self, from: data) else {
            return nil
        }
        lock.lock()
        cachedIndex = decoded
        loadTask = nil
        lock.unlock()
        return decoded
    }
}
