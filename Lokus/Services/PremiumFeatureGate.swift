// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Premium abonelik / ödüllü reklam erişim kapıları.
@MainActor
enum PremiumFeatureGate {
    /// Harita analizi, fizibilite ve keşif — tüm kullanıcılara açık (App Store minimum işlevsellik).
    static var hasAnalysisAccess: Bool { true }

    /// PDF, paylaşım, belge çıktısı — yalnızca Premium (veya test bypass).
    static var hasExportAccess: Bool {
        PremiumAccess.hasPremium(isSubscribed: RevenueCatService.shared.isPremium)
    }

    /// Geriye dönük: analiz erişimi.
    static var hasAccess: Bool { hasAnalysisAccess }

    /// Analiz artık ücretsiz; geriye dönük çağrılar doğrudan açar.
    @discardableResult
    static func ensureAnalysisAccess() async -> Bool { true }

    /// PDF / paylaşım için: yalnızca abonelik; reklam açmaz.
    static func ensureExportAccess() async -> Bool {
        hasExportAccess
    }

    static var analysisDenialMessage: String {
        "Bölge analizi ücretsizdir. PDF rapor ve belge çıktısı için Lokus Premium (yıllık) gerekir."
    }

    static var exportDenialMessage: String {
        "PDF rapor, paylaşım ve belge çıktısı yalnızca Lokus Premium (yıllık) ile kullanılabilir."
    }

    /// Geriye dönük isimler.
    static var denialMessage: String { exportDenialMessage }

    @discardableResult
    static func ensureAccess() async -> Bool {
        await ensureAnalysisAccess()
    }
}
