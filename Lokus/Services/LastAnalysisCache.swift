// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Son başarılı konum analizi — ağ yokken sheet göstermek için.
struct CachedLocationAnalysis: Codable, Equatable {
    let latitude: Double
    let longitude: Double
    let settlementName: String
    let districtName: String
    let provinceName: String
    let village: Village
    let geoResult: LocationAnalysisResult?
    let housePricePerM2: Double?
    let lokusScoreTotal: Int?
    let lokusGrade: String?
    let nearestFaultKm: Double?
    let savedAt: Date

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

enum LastAnalysisCache {
    private static let storageKey = "lokus_last_successful_analysis"
    private static let nearbyEpsilon = 0.02

    static func save(_ snapshot: CachedLocationAnalysis) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    static func load() -> CachedLocationAnalysis? {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(CachedLocationAnalysis.self, from: data) else {
            return nil
        }
        return decoded
    }

    /// Aynı yaklaşık konum için önbellek varsa döner.
    /// Not: `load()` sonucunu konum kontrolü olmadan UI’ye basma — yanlış ilçe fiyatı gösterir.
    static func loadNearby(coordinate: CLLocationCoordinate2D) -> CachedLocationAnalysis? {
        guard let cached = load() else { return nil }
        let nearby = abs(cached.latitude - coordinate.latitude) < nearbyEpsilon
            && abs(cached.longitude - coordinate.longitude) < nearbyEpsilon
        return nearby ? cached : nil
    }
}
