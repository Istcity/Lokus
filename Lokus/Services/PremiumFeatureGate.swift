// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Premium abonelik / ödüllü reklam erişim kapıları.
@MainActor
enum PremiumFeatureGate {
    /// Harita analizi, fizibilite ve keşif — tüm kullanıcılara açık (App Store minimum işlevsellik).
    static var hasAnalysisAccess: Bool { true }

    /// PDF, paylaşım, belge çıktısı — Premium veya aktif ödüllü reklam kilidi.
    static var hasExportAccess: Bool {
        PremiumAccess.hasFeatureAccess(
            isSubscribed: RevenueCatService.shared.isPremium,
            unlockedByAd: RewardedUnlockStatus.isActive
        )
    }

    /// Geriye dönük: analiz erişimi.
    static var hasAccess: Bool { hasAnalysisAccess }

    /// Analiz artık ücretsiz; geriye dönük çağrılar doğrudan açar.
    @discardableResult
    static func ensureAnalysisAccess() async -> Bool { true }

    /// PDF / paylaşım için: abonelik veya aktif reklam kilidi.
    static func ensureExportAccess() async -> Bool {
        hasExportAccess
    }

    /// Ödüllü reklam gösterir; ödül kazanılırsa geçici PDF erişimi açar.
    @discardableResult
    static func unlockExportWithRewardedAd() async -> Bool {
        if hasExportAccess { return true }
        let earned = await AdMobService.shared.showRewardedAd()
        guard earned else { return false }
        RewardedUnlockStatus.recordUnlock()
        return true
    }

    static var analysisDenialMessage: String {
        "Bölge analizi ücretsizdir. PDF rapor ve belge çıktısı için Lokus Premium (yıllık) gerekir."
    }

    static var exportDenialMessage: String {
        if let remaining = RewardedUnlockStatus.formattedRemaining {
            return "Geçici reklam erişiminiz açık (\(remaining) kaldı). Süre bitince Premium veya yeni reklam gerekir."
        }
        return "PDF rapor, paylaşım ve belge çıktısı Lokus Premium (yıllık) ile veya kısa süreli ödüllü reklam izleyerek açılabilir."
    }

    /// Geriye dönük isimler.
    static var denialMessage: String { exportDenialMessage }

    @discardableResult
    static func ensureAccess() async -> Bool {
        await ensureAnalysisAccess()
    }
}
