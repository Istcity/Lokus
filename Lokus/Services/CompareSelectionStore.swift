// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Keşfet / Favoriler’den en fazla 3 bölgeyi karşılaştırma slotunda tutar.
@MainActor
final class CompareSelectionStore: ObservableObject {
    static let shared = CompareSelectionStore()
    static let maxCount = 3

    @Published private(set) var slots: [SavedLocation] = []

    private let storageKey = "lokus_compare_slots"
    private let defaults: UserDefaults?

    private init() {
        defaults = UserDefaults(suiteName: Constants.appGroupID) ?? .standard
        load()
    }

    var count: Int { slots.count }
    var isFull: Bool { slots.count >= Self.maxCount }
    var canCompare: Bool { slots.count >= 2 }

    func contains(id: UUID) -> Bool {
        slots.contains { $0.id == id }
    }

    func contains(name: String, district: String) -> Bool {
        slots.contains {
            GeoUtils.normalize($0.name) == GeoUtils.normalize(name) && $0.districtName == district
        }
    }

    @discardableResult
    func add(_ location: SavedLocation) -> Bool {
        if contains(id: location.id) { return true }
        if contains(name: location.name, district: location.districtName) { return true }
        guard !isFull else { return false }
        slots.append(location)
        persist()
        return true
    }

    @discardableResult
    func add(from settlement: ResolvedSettlement, coordinate: CLLocationCoordinate2D) -> Bool {
        let saved = SavedLocation(
            name: settlement.settlementName,
            coordinate: coordinate,
            provinceName: settlement.provinceName,
            districtName: settlement.districtName,
            village: settlement.village
        )
        return add(saved)
    }

    func remove(_ id: UUID) {
        slots.removeAll { $0.id == id }
        persist()
    }

    func toggleFavorite(_ favorite: SavedLocation) {
        if contains(id: favorite.id) || contains(name: favorite.name, district: favorite.districtName) {
            slots.removeAll {
                $0.id == favorite.id
                    || (GeoUtils.normalize($0.name) == GeoUtils.normalize(favorite.name)
                        && $0.districtName == favorite.districtName)
            }
            persist()
        } else {
            _ = add(favorite)
        }
    }

    func clear() {
        slots = []
        persist()
    }

    private func load() {
        guard let data = defaults?.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([SavedLocation].self, from: data) else {
            slots = []
            return
        }
        slots = Array(decoded.prefix(Self.maxCount))
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(slots) else { return }
        defaults?.set(data, forKey: storageKey)
    }
}
