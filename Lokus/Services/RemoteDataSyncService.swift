// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CryptoKit
import Foundation

/// Haftalık internet tabanlı referans veri senkronizasyonu.
actor RemoteDataSyncService {
    static let shared = RemoteDataSyncService()

    struct SyncResult: Sendable {
        let successCount: Int
        let errors: [String]
        let skipped: Bool
    }

    private let session: URLSession
    private let store = VerifiedDataStore.shared
    private let syncInterval: TimeInterval = 7 * 24 * 3600

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        session = URLSession(configuration: config)
    }

    var baseURL: URL {
        if let custom = AppConfiguration.dataSyncBaseURL {
            return custom
        }
        return URL(string: "https://raw.githubusercontent.com/Istcity/Lokus/main/Lokus/Data")!
    }

    func syncIfNeeded(force: Bool = false) async -> SyncResult {
        if !force, let last = store.lastSyncDate, Date().timeIntervalSince(last) < syncInterval {
            return SyncResult(successCount: 0, errors: [], skipped: true)
        }
        return await sync(force: force)
    }

    @discardableResult
    func sync(force: Bool = false) async -> SyncResult {
        if !force, let last = store.lastSyncDate, Date().timeIntervalSince(last) < syncInterval {
            return SyncResult(successCount: 0, errors: [], skipped: true)
        }

        await MainActor.run { SyncStatusStore.shared.beginSync() }

        let manifest = await fetchManifest()
        let entries = manifest?.files ?? defaultEntries()
        var successCount = 0
        var errors: [String] = []

        for entry in entries {
            switch await download(entry: entry) {
            case .success:
                successCount += 1
            case .failure(let message):
                errors.append("\(entry.key): \(message)")
            }
        }

        // Yalnızca tüm dosyalar hatasız indirildiyse 7 günlük senkron damgasını bas;
        // kısmi hatalarda bir sonraki açılışta eksik dosyalar yeniden denenebilsin.
        if successCount > 0, errors.isEmpty {
            store.markSynced(version: manifest?.version)
        }

        let result = SyncResult(successCount: successCount, errors: errors, skipped: false)
        await MainActor.run { SyncStatusStore.shared.finishSync(result: result) }
        if successCount > 0 {
            await MainActor.run {
                AdministrativeDataStore.shared.invalidateCache()
                RentalYieldAnalyzer.invalidateCache()
                PriceEngine.reloadCache()
                SettlementReferenceStore.reloadCache()
                PublicFacilityReferenceStore.reloadCache()
            }
            SettlementReferenceStore.preloadReferenceIndex()
            SettlementReferenceStore.preloadSearchIndex()
            PublicFacilityReferenceStore.preload()
            await FavoriteNotificationService.evaluateFavoritesAfterDataRefresh()
            await OfflinePrefetchService.prefetchFavoritesAndReferences()
        }
        return result
    }

    private enum DownloadOutcome {
        case success
        case failure(String)
    }

    private func fetchManifest() async -> DataSyncManifest? {
        let url = baseURL.appendingPathComponent("data_sync_manifest.json")
        guard let (data, response) = try? await session.data(from: url),
              let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            return nil
        }
        return try? JSONDecoder().decode(DataSyncManifest.self, from: data)
    }

    private func defaultEntries() -> [DataSyncManifest.SyncFileEntry] {
        [
            .init(key: "fault_lines", path: "fault_lines.json", sha256: nil),
            .init(key: "high_voltage_transmission", path: "high_voltage_transmission.json", sha256: nil),
            .init(key: "turkey_public_facilities", path: "turkey_public_facilities.json", sha256: nil),
            .init(key: "province_climate", path: "province_climate.json", sha256: nil),
            .init(key: "district_price_factors", path: "district_price_factors.json", sha256: nil),
            .init(key: "district_price_anchors", path: "district_price_anchors.json", sha256: nil),
            .init(key: "market_premium_locations", path: "market_premium_locations.json", sha256: nil),
            .init(key: "tcmb_province_prices", path: "tcmb_province_prices.json", sha256: nil),
            .init(key: "municipal_rayic_references", path: "municipal_rayic_references.json", sha256: nil),
            .init(key: "settlement_reference_prices", path: "settlement_reference_prices.json", sha256: nil),
            .init(key: "settlement_search_index", path: "settlement_search_index.json", sha256: nil),
            .init(key: "water_landscape", path: "water_landscape.json", sha256: nil),
            .init(key: "regional_summary", path: "regional_summary.json", sha256: nil),
            .init(key: "administrative_index", path: "administrative_index.json", sha256: nil),
            .init(key: "turkey_geography", path: "turkey_geography.json", sha256: nil),
            .init(key: "district_centers", path: "district_centers.json", sha256: nil),
        ]
    }

    private func download(entry: DataSyncManifest.SyncFileEntry) async -> DownloadOutcome {
        let url = baseURL.appendingPathComponent(entry.path)
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200, !data.isEmpty else {
                return .failure("HTTP \( (response as? HTTPURLResponse)?.statusCode ?? 0)")
            }

            if let expected = entry.sha256, !expected.isEmpty {
                let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
                guard digest.lowercased() == expected.lowercased() else {
                    return .failure("SHA256 uyuşmazlığı")
                }
            }

            try store.saveAtomically(data: data, key: entry.key)
            return .success
        } catch {
            return .failure(error.localizedDescription)
        }
    }
}
