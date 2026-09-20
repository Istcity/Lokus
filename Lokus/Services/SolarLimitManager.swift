// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus
//
// Solar gölge analizi günlük kullanım limiti yönetimi.
// Ultra-hafif bellek içi takip (UI frame rendering asla bloklanmaz).

import Foundation
import SwiftUI

@MainActor
final class SolarLimitManager: ObservableObject {
    static let shared = SolarLimitManager()

    static let maxFreeDailyChecks = 3

    private let dateKey = "lokus_solar_usage_date"
    private let countKey = "lokus_solar_usage_count"

    @Published private(set) var usedToday: Int = 0
    private var lastCheckedDay: Int = -1

    private init() {
        refreshUsageIfNeeded()
    }

    /// Kullanıcının premium olup olmadığı.
    var isPremium: Bool {
        RevenueCatService.shared.hasPremiumAccess || RewardedUnlockStatus.isActive
    }

    /// Kalan ücretsiz hak sayısı (Bellek içi hızlı okuma — UI bloklamaz).
    var remainingFreeChecks: Int {
        if isPremium { return 999 }
        return max(0, Self.maxFreeDailyChecks - usedToday)
    }

    /// Analiz yapılabilir mi?
    var canPerformSolarCheck: Bool {
        if isPremium { return true }
        return usedToday < Self.maxFreeDailyChecks
    }

    /// Bir solar kontrol kullanımını kaydeder.
    @discardableResult
    func recordSolarCheck() -> Bool {
        if isPremium { return true }
        refreshUsageIfNeeded()
        guard usedToday < Self.maxFreeDailyChecks else { return false }
        usedToday += 1
        saveUsage()
        return true
    }

    /// Reklam izleyerek +1 ek hak tanımlar.
    func grantRewardCheck() {
        refreshUsageIfNeeded()
        if usedToday > 0 {
            usedToday -= 1
            saveUsage()
        }
    }

    /// Gün değişimini kontrol eder (Saniyede binlerce kez DateFormatter oluşturmaz).
    func refreshUsageIfNeeded() {
        let calendar = Calendar.current
        let todayComponents = calendar.dateComponents([.year, .month, .day], from: Date())
        let todayKey = (todayComponents.year ?? 2026) * 10000 + (todayComponents.month ?? 1) * 100 + (todayComponents.day ?? 1)

        if lastCheckedDay != todayKey {
            lastCheckedDay = todayKey
            let savedDay = UserDefaults.standard.integer(forKey: dateKey)
            if savedDay != todayKey {
                // Yeni gün, sayacı sıfırla
                usedToday = 0
                UserDefaults.standard.set(todayKey, forKey: dateKey)
                UserDefaults.standard.set(0, forKey: countKey)
            } else {
                usedToday = UserDefaults.standard.integer(forKey: countKey)
            }
        }
    }

    private func saveUsage() {
        UserDefaults.standard.set(lastCheckedDay, forKey: dateKey)
        UserDefaults.standard.set(usedToday, forKey: countKey)
    }
}
