// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Davet kodu ile Premium kilidi (yalnızca DEBUG geliştirme ortamında aktif).
enum InviteCodeUnlock {
    private static let storageKey = "lokus_invite_premium_v1"

    static var isUnlocked: Bool {
        get {
            #if DEBUG
            UserDefaults.standard.bool(forKey: storageKey)
            #else
            false
            #endif
        }
        set {
            #if DEBUG
            UserDefaults.standard.set(newValue, forKey: storageKey)
            #endif
        }
    }

    static func clear() {
        #if DEBUG
        isUnlocked = false
        #endif
    }

    @discardableResult
    static func unlock(with rawCode: String) -> Bool {
        #if DEBUG
        let code = normalize(rawCode)
        guard !code.isEmpty, code == expectedNormalized else { return false }
        isUnlocked = true
        return true
        #else
        return false
        #endif
    }

    #if DEBUG
    private static func normalize(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .replacingOccurrences(of: " ", with: "")
    }

    private static var expectedNormalized: String {
        ["LOKUS", "ALFA", "7291"].joined(separator: "-")
    }
    #endif
}
