// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import UIKit

/// Uygulama genelinde dokunuş sayar; SwiftUI buton / NavigationLink’i engellemez.
@MainActor
enum InterstitialTapTracker {
    private static var recognizer: UITapGestureRecognizer?
    private static weak var attachedWindow: UIWindow?

    static func installIfNeeded() {
        guard let window = keyWindow else { return }
        if attachedWindow === window, recognizer != nil { return }

        remove()

        let tap = UITapGestureRecognizer(target: Target.shared, action: #selector(Target.handleTap))
        tap.cancelsTouchesInView = false
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        tap.requiresExclusiveTouchType = false
        window.addGestureRecognizer(tap)

        recognizer = tap
        attachedWindow = window
    }

    static func remove() {
        if let window = attachedWindow, let recognizer {
            window.removeGestureRecognizer(recognizer)
        }
        recognizer = nil
        attachedWindow = nil
    }

    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }
    }

    private final class Target: NSObject {
        static let shared = Target()

        @objc func handleTap() {
            Task { @MainActor in
                AdMobService.shared.recordUserInteraction()
            }
        }
    }
}
