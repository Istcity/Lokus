// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// İnternetten indirilen doğrulanmış veri önbelleği.
final class VerifiedDataStore {
    static let shared = VerifiedDataStore()

    private let fileManager = FileManager.default
    private let lastSyncKey = "verified_data_last_sync"
    private let manifestVersionKey = "verified_data_manifest_version"

    private init() {}

    var directory: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let dir = base.appendingPathComponent("VerifiedData", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    var lastSyncDate: Date? {
        let interval = UserDefaults.standard.double(forKey: lastSyncKey)
        guard interval > 0 else { return nil }
        return Date(timeIntervalSince1970: interval)
    }

    var manifestVersion: String? {
        UserDefaults.standard.string(forKey: manifestVersionKey)
    }

    func markSynced(version: String?) {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastSyncKey)
        if let version {
            UserDefaults.standard.set(version, forKey: manifestVersionKey)
        }
    }

    func save(data: Data, key: String) throws {
        try saveAtomically(data: data, key: key)
    }

    /// Geçici dosyaya yazıp atomik taşıma ile kaydeder.
    func saveAtomically(data: Data, key: String) throws {
        let url = directory.appendingPathComponent("\(key).json")
        let temp = directory.appendingPathComponent("\(key).\(UUID().uuidString).tmp")
        try data.write(to: temp, options: .atomic)
        if fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
        try fileManager.moveItem(at: temp, to: url)
    }

    func loadData(key: String) -> Data? {
        let url = directory.appendingPathComponent("\(key).json")
        return try? Data(contentsOf: url)
    }

    func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = loadData(key: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    /// Önbellek varsa onu, yoksa bundle dosyasını döner.
    func dataPreferringCache(bundleResource: String, cacheKey: String) -> Data? {
        if let cached = loadData(key: cacheKey) { return cached }
        guard let url = Bundle.main.url(forResource: bundleResource, withExtension: "json") else {
            return nil
        }
        return try? Data(contentsOf: url)
    }

    /// Senkronize edilebilir dosyaların önbellek durumu.
    func fileStatuses() -> [VerifiedDataFileStatus] {
        let entries: [(key: String, title: String, bundle: String)] = [
            ("fault_lines", "Deprem riski (fay)", "fault_lines"),
            ("high_voltage_transmission", "Yüksek gerilim", "high_voltage_transmission"),
            ("province_climate", "İklim verisi", "province_climate"),
            ("district_price_factors", "Fiyat çarpanları", "district_price_factors"),
            ("district_price_anchors", "Fiyat çapaları", "district_price_anchors"),
            ("market_premium_locations", "Piyasa prestij tabanları", "market_premium_locations"),
            ("tcmb_province_prices", "TCMB il fiyatları", "tcmb_province_prices"),
            ("municipal_rayic_references", "Belediye rayiç cetveli", "municipal_rayic_references"),
            ("settlement_reference_prices", "Yerleşim referans fiyatları", "settlement_reference_prices"),
            ("settlement_search_index", "Mahalle arama indeksi", "settlement_search_index"),
            ("turkey_public_facilities", "Hastane ve okullar", "turkey_public_facilities"),
            ("turkey_geography", "Türkiye coğrafyası", "turkey_geography"),
            ("water_landscape", "Su / manzara", "water_landscape"),
            ("district_centers", "İlçe merkezleri", "district_centers"),
            ("regional_summary", "Bölgesel özet", "regional_summary"),
            ("administrative_index", "İdari indeks", "administrative_index"),
        ]

        return entries.map { entry in
            VerifiedDataFileStatus(
                key: entry.key,
                title: entry.title,
                isCached: loadData(key: entry.key) != nil,
                bundleAvailable: Bundle.main.url(forResource: entry.bundle, withExtension: "json") != nil
            )
        }
    }
}

struct VerifiedDataFileStatus: Identifiable, Equatable {
    let key: String
    let title: String
    let isCached: Bool
    let bundleAvailable: Bool

    var id: String { key }

    var statusLabel: String {
        if isCached { return "Güncel önbellek" }
        if bundleAvailable { return "Paket içi" }
        return "Eksik"
    }

    var statusIcon: String {
        if isCached { return "checkmark.icloud.fill" }
        if bundleAvailable { return "shippingbox.fill" }
        return "exclamationmark.icloud"
    }
}
