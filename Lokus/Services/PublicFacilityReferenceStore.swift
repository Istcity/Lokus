// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Türkiye hastane ve okul statik indeksi.
enum PublicFacilityReferenceStore {
    private static let index: TurkeyPublicFacilitiesIndex? = load()

    static var isLoaded: Bool { index != nil }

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

    private static func load() -> TurkeyPublicFacilitiesIndex? {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "turkey_public_facilities",
            cacheKey: "turkey_public_facilities"
        ) else { return nil }
        return try? JSONDecoder().decode(TurkeyPublicFacilitiesIndex.self, from: data)
    }
}
