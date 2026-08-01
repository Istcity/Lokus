// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

@main
struct LokusApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false

    var body: some Scene {
        WindowGroup {
            ContentView()
                .fullScreenCover(isPresented: Binding(
                    get: { !hasSeenOnboarding },
                    set: { if !$0 { hasSeenOnboarding = true } }
                )) {
                    OnboardingView(hasSeenOnboarding: $hasSeenOnboarding)
                }
                .onOpenURL { url in
                    _ = DeepLinkHandler.handle(url: url)
                }
        }
    }
}
