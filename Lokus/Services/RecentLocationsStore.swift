// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Keşfet'te son analiz edilen konumlar (en fazla 3).
struct RecentAnalyzedLocation: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var districtName: String
    var provinceName: String
    var latitude: Double
    var longitude: Double
    var analyzedAt: Date

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var chipTitle: String {
        name.isEmpty ? districtName : name
    }

    init(
        id: UUID = UUID(),
        name: String,
        districtName: String,
        provinceName: String,
        coordinate: CLLocationCoordinate2D,
        analyzedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.districtName = districtName
        self.provinceName = provinceName
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
        self.analyzedAt = analyzedAt
    }
}

@MainActor
final class RecentLocationsStore: ObservableObject {
    static let shared = RecentLocationsStore()
    static let maxCount = 3

    @Published private(set) var locations: [RecentAnalyzedLocation] = []

    private let storageKey = "lokus_recent_analyzed_locations"
    /// ~1.1 km civarı aynı konum sayılır.
    private let coordinateEpsilon = 0.01

    private init() {
        load()
    }

    func record(
        name: String,
        districtName: String,
        provinceName: String,
        coordinate: CLLocationCoordinate2D
    ) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty || !districtName.isEmpty else { return }

        locations.removeAll { existing in
            isDuplicate(existing, name: trimmedName, district: districtName, coordinate: coordinate)
        }

        let entry = RecentAnalyzedLocation(
            name: trimmedName.isEmpty ? districtName : trimmedName,
            districtName: districtName,
            provinceName: provinceName,
            coordinate: coordinate
        )
        locations.insert(entry, at: 0)
        locations = Array(locations.prefix(Self.maxCount))
        persist()
    }

    func clearAll() {
        locations = []
        persist()
    }

    private func isDuplicate(
        _ existing: RecentAnalyzedLocation,
        name: String,
        district: String,
        coordinate: CLLocationCoordinate2D
    ) -> Bool {
        let sameName = GeoUtils.normalize(existing.name) == GeoUtils.normalize(name)
            && GeoUtils.normalize(existing.districtName) == GeoUtils.normalize(district)
        let nearby = abs(existing.latitude - coordinate.latitude) < coordinateEpsilon
            && abs(existing.longitude - coordinate.longitude) < coordinateEpsilon
        return sameName || nearby
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([RecentAnalyzedLocation].self, from: data) else {
            locations = []
            return
        }
        locations = Array(decoded.prefix(Self.maxCount))
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(locations) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}
