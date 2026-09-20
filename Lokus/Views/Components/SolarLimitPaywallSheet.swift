// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Günlük solar analiz limiti dolduğunda açılan kilit / yükseltme sayfası.
struct SolarLimitPaywallSheet: View {
    @ObservedObject private var limitManager = SolarLimitManager.shared
    @ObservedObject private var revenueCat = RevenueCatService.shared
    @Environment(\.dismiss) private var dismiss
    @State private var isPurchasing = false
    @State private var isWatchingAd = false
    @State private var message = ""
    @State private var showMessage = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Spacer(minLength: 10)

                ZStack {
                    Circle()
                        .fill(Color("AccentOrange").opacity(0.12))
                        .frame(width: 84, height: 84)

                    Image(systemName: "sun.max.trianglebadge.exclamationmark.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(Color("AccentOrange"))
                }

                VStack(spacing: 8) {
                    Text("Günlük Solar Analiz Limiti")
                        .font(.title3.bold())
                        .multilineTextAlignment(.center)

                    Text("Ücretsiz kullanım kapsamında günlük **3 solar kontrol** hakkınız tamamlandı. Sınırsız analiz için Premium'a geçebilir veya reklam izleyerek ek hak alabilirsiniz.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                }

                // Özellik Avantajları
                VStack(alignment: .leading, spacing: 10) {
                    featureRow(icon: "infinity", title: "Sınırsız Solar & Gölge Analizi", desc: "Tüm saat ve mevsimlerde sınırsız inceleme")
                    featureRow(icon: "snowflake", title: "Yaz & Kış Simülasyonu", desc: "21 Haziran ve 21 Aralık dönence açıları")
                    featureRow(icon: "mountain.2.fill", title: "3D Yer Şekilleri & Arazi", desc: "Tepe, vadi ve bina gölgelendirmeleri")
                }
                .padding(14)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal, 16)

                Spacer(minLength: 10)

                VStack(spacing: 10) {
                    // Reklam İzle Butonu
                    Button {
                        watchRewardedAd()
                    } label: {
                        HStack(spacing: 8) {
                            if isWatchingAd {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Image(systemName: "play.rectangle.fill")
                                Text("Reklam İzle (+1 Hak Kazan)")
                                    .fontWeight(.semibold)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color("AccentOrange"))
                    .disabled(isWatchingAd || isPurchasing)

                    // Premium Satın Al Butonu
                    if revenueCat.isConfigured, !revenueCat.hasPremiumAccess {
                        Button {
                            purchasePremium()
                        } label: {
                            HStack {
                                if isPurchasing {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Image(systemName: "crown.fill")
                                    Text("Lokus Premium'a Geç (Sınırsız)")
                                        .fontWeight(.bold)
                                    Spacer()
                                    Text(revenueCat.premiumPriceText ?? "Yıllık")
                                        .font(.subheadline.bold())
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .padding(.horizontal, 16)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color("AccentOrange"))
                        .disabled(isPurchasing || isWatchingAd)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .navigationTitle("Solar Analiz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Kapat") {
                        dismiss()
                    }
                }
            }
            .alert("Bilgi", isPresented: $showMessage) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(message)
            }
        }
    }

    private func featureRow(icon: String, title: String, desc: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.bold())
                .foregroundStyle(Color("AccentOrange"))
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.bold())
                    .foregroundStyle(.primary)
                Text(desc)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func watchRewardedAd() {
        isWatchingAd = true
        Task {
            let success = await AdMobService.shared.showRewardedAd()
            isWatchingAd = false
            if success {
                limitManager.grantRewardCheck()
                message = "Tebrikler! +1 Solar Analiz hakkı tanımlandı."
                showMessage = true
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                dismiss()
            } else {
                message = "Reklam yüklenemedi. Lütfen biraz sonra tekrar deneyin."
                showMessage = true
            }
        }
    }

    private func purchasePremium() {
        isPurchasing = true
        Task {
            do {
                _ = try await revenueCat.purchasePremium()
                isPurchasing = false
                dismiss()
            } catch {
                isPurchasing = false
                message = error.localizedDescription
                showMessage = true
            }
        }
    }
}
