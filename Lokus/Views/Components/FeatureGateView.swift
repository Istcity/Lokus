// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT
// WARRANTY OF ANY KIND.

import SwiftUI

enum FeatureGateMode {
    /// PDF / belge / paylaşım — yalnızca Premium.
    case export
}

/// Premium ile kilidi açılan özellik kapısı (PDF / dışa aktarma).
struct FeatureGateView<Content: View>: View {
    let featureName: String
    let mode: FeatureGateMode
    let content: Content

    @ObservedObject private var revenueCat = RevenueCatService.shared
    @State private var isPurchasing = false
    @State private var showError = false
    @State private var errorText = ""

    private var hasAccess: Bool {
        PremiumAccess.hasFeatureAccess(
            isSubscribed: revenueCat.isPremium,
            unlockedByAd: RewardedUnlockStatus.isActive
        )
    }

    init(
        featureName: String,
        mode: FeatureGateMode = .export,
        @ViewBuilder content: () -> Content
    ) {
        self.featureName = featureName
        self.mode = mode
        self.content = content()
    }

    var body: some View {
        if hasAccess {
            content
        } else {
            VStack(spacing: 16) {
                LokusBrandView(style: .compact)
                Image(systemName: "lock.fill")
                    .font(.largeTitle)
                    .foregroundStyle(Color("AccentOrange"))
                Text("\(featureName) kilitli")
                    .font(.headline)

                Text(PremiumFeatureGate.exportDenialMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button {
                    Task {
                        _ = await PremiumFeatureGate.unlockExportWithRewardedAd()
                    }
                } label: {
                    Label("Reklam İzle (geçici erişim)", systemImage: "play.rectangle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("gate.watchAd")

                if revenueCat.isConfigured, !revenueCat.hasPremiumAccess {
                    Button {
                        purchasePremium()
                    } label: {
                        if isPurchasing {
                            ProgressView()
                        } else {
                            HStack {
                                Text("Lokus Premium (Yıllık)")
                                Spacer()
                                Text(revenueCat.premiumPriceText ?? "App Store")
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color("AccentOrange"))
                    .disabled(isPurchasing)
                }
            }
            .padding()
            .lokusSuppressAdBanner()
            .alert("Bilgi", isPresented: $showError) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(errorText)
            }
        }
    }

    private func purchasePremium() {
        isPurchasing = true
        Task {
            do {
                try await revenueCat.purchasePremium()
                if !revenueCat.hasPremiumAccess {
                    errorText = "Satın alma tamamlanamadı."
                    showError = true
                }
            } catch {
                errorText = error.localizedDescription
                showError = true
            }
            isPurchasing = false
        }
    }
}

#Preview {
    FeatureGateView(featureName: "PDF Raporu") {
        Text("Açık içerik")
    }
}
