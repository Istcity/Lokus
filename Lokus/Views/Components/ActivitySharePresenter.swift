// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import UIKit

/// SwiftUI `.sheet` içinde UIActivityViewController boş kalabiliyor; kök pencereden sunar.
enum ActivitySharePresenter {
    @MainActor
    static func present(items: [Any], completion: (() -> Void)? = nil) {
        guard let presenter = topViewController() else {
            completion?()
            return
        }

        let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
        activity.completionWithItemsHandler = { _, _, _, _ in
            completion?()
        }

        if let popover = activity.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(
                x: presenter.view.bounds.midX,
                y: presenter.view.bounds.midY,
                width: 1,
                height: 1
            )
            popover.permittedArrowDirections = []
        }

        presenter.present(activity, animated: true)
    }

    @MainActor
    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let keyWindow = scenes
            .flatMap(\.windows)
            .first(where: { $0.isKeyWindow })
        let base = keyWindow?.rootViewController
        return topMost(from: base)
    }

    @MainActor
    private static func topMost(from base: UIViewController?) -> UIViewController? {
        if let nav = base as? UINavigationController {
            return topMost(from: nav.visibleViewController)
        }
        if let tab = base as? UITabBarController {
            return topMost(from: tab.selectedViewController)
        }
        if let presented = base?.presentedViewController {
            return topMost(from: presented)
        }
        return base
    }
}
