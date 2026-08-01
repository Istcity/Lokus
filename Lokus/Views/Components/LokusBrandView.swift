// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Lokus marka logosu — şeffaf asset + cam kapsül arka plan.
struct LokusBrandView: View {
    enum Style {
        case hero
        case header
        case toolbar
        case compact

        var logoHeight: CGFloat {
            switch self {
            case .hero: 112
            case .header: 56
            case .toolbar: 26
            case .compact: 18
            }
        }

        var horizontalPadding: CGFloat {
            switch self {
            case .hero: 28
            case .header: 18
            case .toolbar: 12
            case .compact: 8
            }
        }

        var verticalPadding: CGFloat {
            switch self {
            case .hero: 16
            case .header: 10
            case .toolbar: 6
            case .compact: 4
            }
        }

        var cornerRadius: CGFloat {
            switch self {
            case .hero: 24
            case .header: 18
            case .toolbar: 12
            case .compact: 8
            }
        }

        var shadowRadius: CGFloat {
            switch self {
            case .hero: 12
            case .header: 8
            case .toolbar: 4
            case .compact: 2
            }
        }
    }

    var style: Style = .header
    /// Uygulama içi cam kapsül; App Store ikonu ayrı asset (`AppIcon`).
    var usesGlassBackground: Bool = true

    var body: some View {
        Image("LokusLogo")
            .resizable()
            .renderingMode(.original)
            .scaledToFit()
            .frame(height: style.logoHeight)
            .padding(.horizontal, style.horizontalPadding)
            .padding(.vertical, style.verticalPadding)
            .background {
                if usesGlassBackground {
                    glassBackground
                }
            }
            .accessibilityLabel("Lokus")
    }

    private var glassBackground: some View {
        RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.primary.opacity(0.12),
                                Color.primary.opacity(0.04),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
            )
            .shadow(color: Color.black.opacity(0.08), radius: style.shadowRadius, y: 2)
    }
}

/// Navigation bar için ortadan hizalı cam logo.
struct LokusNavigationTitle: View {
    var style: LokusBrandView.Style = .toolbar
    var usesGlassBackground: Bool = true

    var body: some View {
        LokusBrandView(style: style, usesGlassBackground: usesGlassBackground)
    }
}

extension View {
    /// Ana sekme navigation bar'ına Lokus logosu ekler.
    /// - Parameters:
    ///   - style: Logo boyutu (Keşfet için `.header` önerilir).
    ///   - usesGlassBackground: Cam kapsül; harita üstünde genelde `false`.
    func lokusNavigationBarLogo(
        style: LokusBrandView.Style = .toolbar,
        usesGlassBackground: Bool = true
    ) -> some View {
        toolbar {
            ToolbarItem(placement: .principal) {
                LokusNavigationTitle(style: style, usesGlassBackground: usesGlassBackground)
            }
        }
    }
}

#Preview("Cam — koyu zemin") {
    ZStack {
        LinearGradient(
            colors: [Color("PrimaryNavy"), Color("AccentOrange").opacity(0.35)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()

        VStack(spacing: 24) {
            LokusBrandView(style: .hero)
            LokusBrandView(style: .header)
            LokusBrandView(style: .toolbar)
            LokusBrandView(style: .compact)
        }
        .padding()
    }
}

#Preview("Cam — açık zemin") {
    ZStack {
        Color("SurfaceWhite").ignoresSafeArea()
        LokusBrandView(style: .header)
    }
}
