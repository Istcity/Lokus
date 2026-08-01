// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Premium erişim — Release sürümünde yalnızca doğrulanmış App Store aboneliği.
enum PremiumAccess {
    /// Geliştirme için test bypass. Release sürümünde daima kapalıdır.
    static var bypassEnabled: Bool {
        #if DEBUG
        AppConfiguration.testBypassPremium
        #else
        false
        #endif
    }

    static var inviteUnlocked: Bool {
        #if DEBUG
        InviteCodeUnlock.isUnlocked
        #else
        false
        #endif
    }

    static func hasPremium(isSubscribed: Bool) -> Bool {
        bypassEnabled || inviteUnlocked || isSubscribed
    }

    static func hasFeatureAccess(isSubscribed: Bool, unlockedByAd: Bool) -> Bool {
        bypassEnabled || inviteUnlocked || isSubscribed || unlockedByAd
    }
}
