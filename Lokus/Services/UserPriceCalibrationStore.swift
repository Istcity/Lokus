// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Kullanıcı tarafından ilçe bazlı fiyat kalibrasyon çarpanları.
final class UserPriceCalibrationStore: ObservableObject {
    static let shared = UserPriceCalibrationStore()

    private let storageKey = "user_price_calibration_multipliers"
    @Published private(set) var revision = 0

    private init() {}

    func multiplier(forDistrictId districtId: Int) -> Double {
        let map = loadMap()
        let value = map[String(districtId)] ?? 1.0
        return min(max(value, 0.75), 1.35)
    }

    func setMultiplier(_ multiplier: Double, forDistrictId districtId: Int) {
        var map = loadMap()
        map[String(districtId)] = min(max(multiplier, 0.75), 1.35)
        saveMap(map)
        revision += 1
    }

    func reset(forDistrictId districtId: Int) {
        var map = loadMap()
        map.removeValue(forKey: String(districtId))
        saveMap(map)
        revision += 1
    }

    private func loadMap() -> [String: Double] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let map = try? JSONDecoder().decode([String: Double].self, from: data) else {
            return [:]
        }
        return map
    }

    private func saveMap(_ map: [String: Double]) {
        guard let data = try? JSONEncoder().encode(map) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}
