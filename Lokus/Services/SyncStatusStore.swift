// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Veri senkron durumu — kullanıcıya banner/toast ile bildirilir.
@MainActor
final class SyncStatusStore: ObservableObject {
    static let shared = SyncStatusStore()

    @Published var isSyncing = false
    @Published var bannerMessage: String?
    @Published var bannerIsError = false
    @Published private(set) var lastSyncDate: Date?
    @Published private(set) var lastSyncFileCount = 0
    @Published private(set) var lastErrors: [String] = []

    private init() {
        lastSyncDate = VerifiedDataStore.shared.lastSyncDate
    }

    func beginSync() {
        isSyncing = true
        bannerMessage = nil
        bannerIsError = false
    }

    func finishSync(result: RemoteDataSyncService.SyncResult) {
        isSyncing = false
        lastSyncDate = VerifiedDataStore.shared.lastSyncDate
        lastSyncFileCount = result.successCount
        lastErrors = result.errors

        if result.successCount > 0 {
            bannerMessage = "\(result.successCount) veri dosyası güncellendi."
            bannerIsError = false
            DataCacheCoordinator.invalidateAllAfterSync()
        } else if !result.errors.isEmpty {
            bannerMessage = "Veri güncellenemedi: \(result.errors.first ?? "Bilinmeyen hata")"
            bannerIsError = true
        } else if result.skipped {
            bannerMessage = nil
        }
    }

    func dismissBanner() {
        bannerMessage = nil
    }
}
