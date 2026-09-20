// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Ana sekme navigasyonu — 6 sekme her zaman görünür (Daha Fazla yok).
struct MainTabView: View {
    @ObservedObject private var router = AppRouter.shared

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                MapRadarView()
                    .accessibilityIdentifier("screen.explore")
                    .opacity(router.selectedTab == .explore ? 1 : 0)
                    .allowsHitTesting(router.selectedTab == .explore)

                if router.selectedTab == .market {
                    NavigationStack {
                        MarketOverviewView { province in
                            if let coordinate = ProvinceMapFocus.defaultCoordinate(for: province) {
                                AppRouter.shared.openExplore(at: coordinate)
                            }
                        } onSelectSample: { coordinate in
                            AppRouter.shared.openExplore(at: coordinate)
                        }
                    }
                    .accessibilityIdentifier("screen.market")
                } else if router.selectedTab == .compare {
                    NavigationStack {
                        CompareHubView()
                    }
                    .accessibilityIdentifier("screen.compare")
                } else if router.selectedTab == .roi {
                    NavigationStack {
                        ROIAnalysisView()
                    }
                    .accessibilityIdentifier("screen.roi")
                } else if router.selectedTab == .documents {
                    NavigationStack {
                        DocumentBuilderView()
                    }
                    .accessibilityIdentifier("screen.documents")
                } else if router.selectedTab == .profile {
                    NavigationStack {
                        ProfileView()
                    }
                    .accessibilityIdentifier("screen.profile")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            LokusTabBar(selection: $router.selectedTab)
        }
        .tint(Color("AccentOrange"))
    }
}

#Preview {
    MainTabView()
}
