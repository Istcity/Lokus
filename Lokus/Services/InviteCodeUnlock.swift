// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Davet kodu ile Premium kilidi (RevenueCat aboneliği yerine lokal unlock).
enum InviteCodeUnlock {
    private static let storageKey = "lokus_invite_premium_v1"

    static var isUnlocked: Bool {
        get { UserDefaults.standard.bool(forKey: storageKey) }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }

    static func clear() {
        isUnlocked = false
    }

    @discardableResult
    static func unlock(with rawCode: String) -> Bool {
        let code = normalize(rawCode)
        guard !code.isEmpty, code == expectedNormalized else { return false }
        isUnlocked = true
        return true
    }

    private static func normalize(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .replacingOccurrences(of: " ", with: "")
    }

    /// Parçalı saklanır; tek string olarak repoda dikkati çekmesin.
    private static var expectedNormalized: String {
        ["LOKUS", "ALFA", "7291"].joined(separator: "-")
    }
}
