// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Favori bölgelere kullanıcı notu — yerel, paylaşımsız.
enum RegionNoteStore {
    private static let storageKey = "region_user_notes"

    static func note(for favoriteId: UUID) -> String {
        load()[favoriteId.uuidString] ?? ""
    }

    static func setNote(_ text: String, for favoriteId: UUID) {
        var map = load()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            map.removeValue(forKey: favoriteId.uuidString)
        } else {
            map[favoriteId.uuidString] = trimmed
        }
        save(map)
    }

    private static func load() -> [String: String] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let map = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return map
    }

    private static func save(_ map: [String: String]) {
        if let data = try? JSONEncoder().encode(map) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
