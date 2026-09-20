// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Ödüllü reklam ile açılan geçici erişim.
enum RewardedUnlockStatus {
    private static var unlockDurationSeconds: TimeInterval {
        Constants.unlockDurationMinutes * 60
    }

    static var remainingSeconds: TimeInterval? {
        let stored = UserDefaults.standard.double(forKey: Constants.lastUnlockTimestampKey)
        guard stored > 0 else { return nil }
        let elapsed = Date().timeIntervalSince(Date(timeIntervalSince1970: stored))
        let remaining = unlockDurationSeconds - elapsed
        return remaining > 0 ? remaining : nil
    }

    static var isActive: Bool {
        remainingSeconds != nil
    }

    static var formattedRemaining: String? {
        guard let seconds = remainingSeconds else { return nil }
        let totalSeconds = Int(seconds.rounded(.up))
        let minutes = totalSeconds / 60
        let secs = totalSeconds % 60
        if minutes > 0 {
            return secs > 0 ? "\(minutes) dk \(secs) sn" : "\(minutes) dk"
        }
        return "\(max(secs, 1)) sn"
    }

    static func recordUnlock(at date: Date = Date()) {
        UserDefaults.standard.set(date.timeIntervalSince1970, forKey: Constants.lastUnlockTimestampKey)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: Constants.lastUnlockTimestampKey)
    }
}
