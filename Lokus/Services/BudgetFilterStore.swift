// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Haritada bütçe eşiği (₺/m²) — eşik altı ilçeleri vurgular.
enum BudgetFilterStore {
    private static let enabledKey = "lokus_budget_filter_enabled"
    private static let thresholdKey = "lokus_budget_filter_threshold"
    static let defaultThreshold: Double = 80_000
    static let minThreshold: Double = 20_000
    static let maxThreshold: Double = 250_000

    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: enabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    static var thresholdPerM2: Double {
        get {
            let value = UserDefaults.standard.double(forKey: thresholdKey)
            return value > 0 ? value : defaultThreshold
        }
        set {
            let clamped = min(max(newValue, minThreshold), maxThreshold)
            UserDefaults.standard.set(clamped, forKey: thresholdKey)
        }
    }
}
