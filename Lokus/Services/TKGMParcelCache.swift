// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// TKGM parsel sorgu önbelleği — offline tekrar okuma.
enum TKGMParcelCache {
    private static let prefix = "tkgm_parcel_cache_"
    private static let ttl: TimeInterval = 14 * 24 * 3600

    private struct Entry: Codable {
        let result: TKGMParcelResult
        let savedAt: Date
    }

    static func get(for coordinate: CLLocationCoordinate2D) -> TKGMParcelResult? {
        let key = cacheKey(for: coordinate)
        guard let data = UserDefaults.standard.data(forKey: key),
              let entry = try? JSONDecoder().decode(Entry.self, from: data),
              Date().timeIntervalSince(entry.savedAt) < ttl else {
            return nil
        }
        return entry.result
    }

    static func set(_ result: TKGMParcelResult, for coordinate: CLLocationCoordinate2D) {
        let key = cacheKey(for: coordinate)
        let entry = Entry(result: result, savedAt: Date())
        if let data = try? JSONEncoder().encode(entry) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private static func cacheKey(for coordinate: CLLocationCoordinate2D) -> String {
        let lat = (coordinate.latitude * 10_000).rounded() / 10_000
        let lng = (coordinate.longitude * 10_000).rounded() / 10_000
        return "\(prefix)\(lat)_\(lng)"
    }
}
