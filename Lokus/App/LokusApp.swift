// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

@main
struct LokusApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @AppStorage("appThemeMode") private var appThemeMode: AppThemeMode = .system

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(appThemeMode.colorScheme)
                .fullScreenCover(isPresented: Binding(
                    get: { !hasSeenOnboarding },
                    set: { if !$0 { hasSeenOnboarding = true } }
                )) {
                    OnboardingView(hasSeenOnboarding: $hasSeenOnboarding)
                        .preferredColorScheme(appThemeMode.colorScheme)
                }
                .onOpenURL { url in
                    _ = DeepLinkHandler.handle(url: url)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        Task {
                            await PushTokenService.syncStoredTokenIfNeeded()
                        }
                    }
                }
        }
    }
}
