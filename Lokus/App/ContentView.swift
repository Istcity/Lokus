// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Kök içerik görünümü — uyarı ve ana sekmeler.
struct ContentView: View {
    @AppStorage("disclaimerAccepted") private var disclaimerAccepted = false
    @ObservedObject private var router = AppRouter.shared
    @ObservedObject private var syncStatus = SyncStatusStore.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack(alignment: .top) {
            if disclaimerAccepted {
                MainTabView()
                SyncStatusBanner()
                    .allowsHitTesting(syncStatus.bannerMessage != nil)
            } else {
                DisclaimerView()
            }
        }
        .task {
            // Büyük JSON referans indekslerini Main Thread'i kilitlemeden arka planda ısıt.
            SettlementReferenceStore.preloadReferenceIndex()
            SettlementReferenceStore.preloadSearchIndex()
            PublicFacilityReferenceStore.preload()

            bootstrapSDKs()
            consumeHandoff()
            InterstitialTapTracker.installIfNeeded()
            _ = await RemoteDataSyncService.shared.syncIfNeeded(force: false)
            await TCMBReferenceStore.shared.refreshAllProvinces()
            PriceEngine.reloadCache()
            await OfflinePrefetchService.prefetchFavoritesAndReferences()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                consumeHandoff()
                InterstitialTapTracker.installIfNeeded()
                BackgroundDataRefreshScheduler.runForegroundSyncIfStale()
            }
        }
        .onChange(of: disclaimerAccepted) { _, accepted in
            if accepted {
                InterstitialTapTracker.installIfNeeded()
            }
        }
        .sheet(isPresented: $router.showFavorites) {
            NavigationStack {
                FavoritesView()
            }
        }
        .sheet(isPresented: $router.showTapuGlossary) {
            NavigationStack {
                TapuAssistantView()
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Kapat") { router.showTapuGlossary = false }
                        }
                    }
            }
        }
        .sheet(isPresented: $router.showMarketOverview) {
            NavigationStack {
                MarketOverviewView { province in
                    if let coordinate = ProvinceMapFocus.defaultCoordinate(for: province) {
                        AppRouter.shared.openExplore(at: coordinate)
                    }
                } onSelectSample: { coordinate in
                    AppRouter.shared.openExplore(at: coordinate)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Kapat") { router.showMarketOverview = false }
                    }
                }
            }
        }
        .sheet(isPresented: $router.showDocuments) {
            NavigationStack {
                DocumentBuilderView()
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Kapat") { router.showDocuments = false }
                        }
                    }
            }
        }
    }

    private func bootstrapSDKs() {
        AdMobService.shared.ensureSDKStarted()
        RevenueCatService.shared.configure()
        Task { @MainActor in
            await RevenueCatService.shared.syncAppleIdentityOnLaunch()
            await RevenueCatService.shared.checkPremiumStatus()
            await AdMobService.shared.preloadAds()
        }
    }

    private func consumeHandoff() {
        guard let handoff = AppGroupManager.shared.loadLocationHandoff() else { return }
        let age = Date().timeIntervalSince(handoff.timestamp)
        guard age < 3600 else {
            AppGroupManager.shared.clearLocationHandoff()
            return
        }

        LocationViewModel.shared.update(coordinate: handoff.coordinate, address: handoff.address)
        AppRouter.shared.openExplore(at: handoff.coordinate)
        AppGroupManager.shared.clearLocationHandoff()
    }
}

#Preview {
    ContentView()
}
