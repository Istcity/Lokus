// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Ana sekme navigasyonu — 4 native sekme (sekme state'i ve navigasyon yığını korunur).
struct MainTabView: View {
    @ObservedObject private var router = AppRouter.shared

    var body: some View {
        TabView(selection: $router.selectedTab) {
            MapRadarView()
                .accessibilityIdentifier("screen.explore")
                .tabItem {
                    Label("Keşfet", systemImage: "map.fill")
                }
                .tag(AppTab.explore)

            NavigationStack {
                CompareHubView()
            }
            .accessibilityIdentifier("screen.compare")
            .tabItem {
                Label("Karşılaştır", systemImage: "arrow.left.arrow.right")
            }
            .tag(AppTab.compare)

            NavigationStack {
                ROIAnalysisView()
            }
            .accessibilityIdentifier("screen.roi")
            .tabItem {
                Label("Fizibilite", systemImage: "chart.line.uptrend.xyaxis")
            }
            .tag(AppTab.roi)

            NavigationStack {
                ProfileView()
            }
            .accessibilityIdentifier("screen.profile")
            .tabItem {
                Label("Profil", systemImage: "person.circle")
            }
            .tag(AppTab.profile)
        }
        .tint(Color("AccentOrange"))
    }
}

#Preview {
    MainTabView()
}
