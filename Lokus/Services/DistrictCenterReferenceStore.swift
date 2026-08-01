// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// İlçe merkez koordinatları — komşu ilçe fiyat ortalaması için.
enum DistrictCenterReferenceStore {
    struct Center: Codable {
        let lat: Double
        let lng: Double
        let label: String
    }

    private struct Index: Codable {
        let centers: [String: Center]
    }

    private static let centers: [String: Center] = load()

    /// Koordinata en yakın ilçe merkezlerini döner (mesafe km ile).
    static func nearest(
        to coordinate: CLLocationCoordinate2D,
        limit: Int = 7,
        maxRadiusKm: Double = 45
    ) -> [(key: String, center: Center, distanceKm: Double)] {
        guard !centers.isEmpty else { return [] }

        var ranked: [(key: String, center: Center, distanceKm: Double)] = []
        ranked.reserveCapacity(min(limit * 3, centers.count))

        for (key, center) in centers {
            let point = CLLocationCoordinate2D(latitude: center.lat, longitude: center.lng)
            let km = GeoUtils.haversineDistance(from: coordinate, to: point)
            guard km <= maxRadiusKm else { continue }
            ranked.append((key, center, km))
        }

        ranked.sort { $0.distanceKm < $1.distanceKm }
        if ranked.count > limit {
            ranked = Array(ranked.prefix(limit))
        }
        return ranked
    }

    static func coordinate(forDistrictKey key: String) -> CLLocationCoordinate2D? {
        guard let center = centers[key] else { return nil }
        return CLLocationCoordinate2D(latitude: center.lat, longitude: center.lng)
    }

    private static func load() -> [String: Center] {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "district_centers",
            cacheKey: "district_centers"
        ),
              let index = try? JSONDecoder().decode(Index.self, from: data) else {
            return [:]
        }
        return index.centers
    }
}
