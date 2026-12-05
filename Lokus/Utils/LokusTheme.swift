// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Paylaşılan tasarım jetonları — cam kart tutarlılığı.
enum LokusTheme {
    static let cardCornerRadius: CGFloat = 16
    static let sheetCornerRadius: CGFloat = 22
    static let cardPadding: CGFloat = 14
    static let sectionSpacing: CGFloat = 14

    static var cardBackground: some ShapeStyle {
        .ultraThinMaterial
    }

    static func cardBorder(cornerRadius: CGFloat = cardCornerRadius) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .stroke(Color.primary.opacity(0.10), lineWidth: 0.75)
    }
}

extension View {
    func lokusGlassCard(cornerRadius: CGFloat = LokusTheme.cardCornerRadius) -> some View {
        padding(LokusTheme.cardPadding)
            .background(LokusTheme.cardBackground, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(LokusTheme.cardBorder(cornerRadius: cornerRadius))
    }
}

private struct LokusSuppressAdBannerKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var lokusSuppressAdBanner: Bool {
        get { self[LokusSuppressAdBannerKey.self] }
        set { self[LokusSuppressAdBannerKey.self] = newValue }
    }
}

extension View {
    func lokusSuppressAdBanner(_ suppress: Bool = true) -> some View {
        environment(\.lokusSuppressAdBanner, suppress)
    }
}
