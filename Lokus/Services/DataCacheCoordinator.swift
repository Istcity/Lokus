// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Uzak senkron sonrası bellek önbelleklerini temizler.
enum DataCacheCoordinator {
    static func invalidateAllAfterSync() {
        AdministrativeDataStore.shared.invalidateCache()
        PriceCalibrationStore.invalidateCache()
        PriceEngine.reloadCache()
    }
}
