// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT
// WARRANTY OF ANY KIND.

import CoreLocation
import StoreKit
import SwiftUI
import UIKit

/// Kullanıcı profili ve premium abonelik yönetimi.
struct ProfileView: View {
    @ObservedObject private var revenueCat = RevenueCatService.shared
    @ObservedObject private var appleAuth = AppleAuthService.shared
    @ObservedObject private var adMob = AdMobService.shared
    @AppStorage("appThemeMode") private var appThemeMode: AppThemeMode = .system
    @State private var syncToast: String?
    @State private var isSyncing = false
    @State private var showPurchaseAlert = false
    @State private var purchaseAlertTitle = ""
    @State private var purchaseAlertMessage = ""
    private let verifiedStore = VerifiedDataStore.shared

    var body: some View {
        List {
            Section {
                LokusBrandView(style: .header)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }

            Section("Görünüm & Tema") {
                Picker("Tema", selection: $appThemeMode) {
                    ForEach(AppThemeMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.iconName)
                            .tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
            }

            Section("Uygulama") {
                LabeledContent("Geliştirici", value: LokusLegalRights.publisherName)
                LabeledContent("Sürüm", value: appVersion)
                Text(LokusLegalRights.copyrightLine)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Section("Bildirimler & Anlık İletişim") {
                LabeledContent("Otomatik Bildirimler", value: "Salı & Cuma 10:00")
                LabeledContent("Milli & Dini Bayramlar", value: "Daimi Aktif (2026–2030)")
                #if DEBUG
                if let token = UserDefaults.standard.string(forKey: "lokus_apns_device_token") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Anlık Bildirim (APNs) Cihaz Anahtarı")
                            .font(.caption.bold())
                        Text(token)
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                        Button {
                            UIPasteboard.general.string = token
                            syncToast = "APNs cihaz anahtarı panoya kopyalandı."
                        } label: {
                            Label("Anahtarı Kopyala", systemImage: "doc.on.doc")
                                .font(.caption.bold())
                        }
                    }
                    .padding(.vertical, 2)
                } else {
                    LabeledContent("Anlık Bildirim (APNs)", value: "İzin Verildiğinde Aktif")
                }
                #else
                LabeledContent("Anlık Bildirim (APNs)", value: "İzin Verildiğinde Aktif")
                #endif
            }

            Section("Apple Hesabı") {
                if appleAuth.isSignedIn {
                    Label(appleAuth.accountLabel, systemImage: "person.crop.circle.fill")
                        .foregroundStyle(Color("SuccessGreen"))
                    Text("Premium aboneliğiniz bu Apple kimliğine bağlı. Aynı hesapla diğer iPhone’unuzda veya yeniden kurulumda giriş yapıp “Satın Alımları Geri Yükle” ile devam edebilirsiniz.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Apple oturumunu kapat", role: .destructive) {
                        signOutApple()
                    }
                } else {
                    Text("Premium’u kalıcı tutmak için Apple ile giriş yapın. Satın alma Apple ID’nize bağlanır.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    AppleSignInButton { result in
                        switch result {
                        case .success:
                            purchaseAlertTitle = "Apple hesabı"
                            purchaseAlertMessage = revenueCat.isPremium
                                ? "Giriş başarılı. Premium hesabınıza bağlandı."
                                : "Giriş başarılı. Premium satın aldığınızda bu hesaba kaydedilir."
                            showPurchaseAlert = true
                        case .failure(let error):
                            purchaseAlertTitle = "Apple girişi"
                            purchaseAlertMessage = error.localizedDescription
                            showPurchaseAlert = true
                        }
                    }
                }

                if let appleError = appleAuth.lastError, !appleAuth.isSignedIn {
                    Text(appleError)
                        .font(.caption2)
                        .foregroundStyle(Color("DangerRed"))
                }
            }

            Section("Abonelik") {
                #if DEBUG
                if PremiumAccess.bypassEnabled {
                    Label("Test modu — tüm özellikler açık", systemImage: "checkmark.seal.fill")
                        .foregroundStyle(Color("SuccessGreen"))
                    Text("Ödüllü reklam ve Premium kapıları test aşamasında devre dışı. Secrets.plist → TEST_BYPASS_PREMIUM = false yapın.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if !revenueCat.isConfigured {
                    Label("RevenueCat yapılandırılmamış", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Color("WarningAmber"))
                    Text("Secrets.plist dosyasına RevenueCat public API anahtarınızı ekleyin (appl_...). Dashboard'da yalnızca yıllık ürün (lokus_premium_annual) tanımlayın.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                #endif

                HStack {
                    Text("Durum")
                    Spacer()
                    if revenueCat.hasPremiumAccess {
                        let label: String = {
                            if PremiumAccess.bypassEnabled { return "Test (Premium)" }
                            if PremiumAccess.inviteUnlocked { return "Davet Premium" }
                            return "Premium"
                        }()
                        Label(label, systemImage: "crown.fill")
                            .foregroundStyle(Color("AccentOrange"))
                    } else {
                        Text("Ücretsiz")
                            .foregroundStyle(.secondary)
                    }
                }

                if let expiration = revenueCat.expirationDate, revenueCat.isPremium, !PremiumAccess.bypassEnabled {
                    LabeledContent("Yenileme") {
                        Text(expiration.formatted(date: .abbreviated, time: .omitted))
                    }
                }

                if !revenueCat.hasPremiumAccess, let remaining = RewardedUnlockStatus.formattedRemaining {
                    LabeledContent("Reklam erişimi") {
                        Text("\(remaining) kaldı")
                            .foregroundStyle(Color("WarningAmber"))
                    }
                }

                Text("Harita analizi ve fizibilite ücretsizdir. Yıllık Premium: reklamsız deneyim, PDF rapor ve belge çıktısı. Ödüllü reklam ile kısa süreli PDF erişimi de açılabilir.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if !revenueCat.hasPremiumAccess {
                    LabeledContent(
                        "Lokus Premium Yıllık",
                        value: revenueCat.premiumPriceText ?? "App Store fiyatı"
                    )
                }

                if !revenueCat.hasPremiumAccess, revenueCat.isConfigured {
                    Button {
                        purchasePremium()
                    } label: {
                        HStack {
                            if revenueCat.isLoading {
                                ProgressView()
                            }
                            Text("Yıllık Premium Satın Al")
                            Spacer()
                            Text(revenueCat.premiumPriceText ?? "App Store")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .disabled(revenueCat.isLoading)
                }

                Button("Satın Alımları Geri Yükle") {
                    restorePurchases()
                }
                .disabled(revenueCat.isLoading || !revenueCat.isConfigured)

                if revenueCat.isPremium, !PremiumAccess.bypassEnabled {
                    Button("Aboneliği Yönet") {
                        manageSubscription()
                    }
                }

                Link("Kullanım Koşulları (EULA)", destination: LokusLegalRights.appleStandardEULA)
                    .font(.footnote)

                if revenueCat.isLoading {
                    ProgressView()
                }
            }

            #if DEBUG
            Section("Davet Kodu") {
                NavigationLink {
                    InviteCodeView()
                } label: {
                    Label(
                        InviteCodeUnlock.isUnlocked ? "Davet Premium aktif" : "Davet kodu gir",
                        systemImage: InviteCodeUnlock.isUnlocked ? "checkmark.seal.fill" : "ticket.fill"
                    )
                }
            }
            #endif


            Section("Veri Senkronizasyonu") {
                if let lastSync = verifiedStore.lastSyncDate {
                    LabeledContent("Son senkron") {
                        Text(lastSync.formatted(date: .abbreviated, time: .shortened))
                    }
                } else {
                    Label("Henüz uzak senkron yapılmadı", systemImage: "icloud")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                #if DEBUG
                if let version = verifiedStore.manifestVersion {
                    LabeledContent("Manifest sürümü", value: version)
                }
                #endif

                Button {
                    manualSync()
                } label: {
                    HStack {
                        Label("Verileri Şimdi Senkronize Et", systemImage: "arrow.triangle.2.circlepath")
                        Spacer()
                        if isSyncing {
                            ProgressView()
                        }
                    }
                }
                .disabled(isSyncing)

                NavigationLink {
                    DataSyncStatusView()
                } label: {
                    Label("Detaylı Senkron Durumu", systemImage: "info.circle")
                }

                #if DEBUG
                ForEach(verifiedStore.fileStatuses()) { file in
                    HStack {
                        Label(file.title, systemImage: file.statusIcon)
                            .font(.footnote)
                        Spacer()
                        Text(file.statusLabel)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                #endif
            }

            Section("Veri ve Teyit") {
                NavigationLink {
                    VerificationProfileView()
                } label: {
                    Label("Veri Teyidi", systemImage: "checkmark.shield.fill")
                }

                NavigationLink {
                    PrivacyLegalProfileView()
                } label: {
                    Label("Gizlilik, İzinler ve Yasal", systemImage: "hand.raised.fill")
                }

                NavigationLink {
                    TermsOfUseView()
                } label: {
                    Label("Kullanım Koşulları", systemImage: "doc.plaintext")
                }
            }

            Section("Araçlar & Rehberler") {
                NavigationLink {
                    MarketOverviewView { province in
                        if let coordinate = ProvinceMapFocus.defaultCoordinate(for: province) {
                            AppRouter.shared.openExplore(at: coordinate)
                        }
                    } onSelectSample: { coordinate in
                        AppRouter.shared.openExplore(at: coordinate)
                    }
                } label: {
                    Label("Piyasa Panoraması", systemImage: "chart.bar.doc.horizontal")
                }

                NavigationLink {
                    DocumentBuilderView()
                } label: {
                    Label("Belge & Sözleşme Şablonları", systemImage: "doc.badge.plus")
                }

                NavigationLink {
                    TapuAssistantView()
                } label: {
                    Label("Tapu & Hukuk Sözlüğü", systemImage: "book.fill")
                }

                NavigationLink {
                    InvestmentDashboardView()
                } label: {
                    Label("Yatırım Paneli", systemImage: "chart.pie.fill")
                }

                NavigationLink {
                    PriceCalibrationSheet()
                } label: {
                    Label("Fiyat Kalibrasyonu", systemImage: "slider.horizontal.3")
                }

                NavigationLink {
                    FavoritesView()
                } label: {
                    HStack {
                        Label("Favori Bölgeler", systemImage: "star.fill")
                        Spacer()
                        Text("\(FavoritesStore.shared.favorites.count)")
                            .foregroundStyle(.secondary)
                    }
                }

                NavigationLink {
                    OfficialQueryHistoryView()
                } label: {
                    HStack {
                        Label("Resmi Sorgu Geçmişi", systemImage: "doc.text.magnifyingglass")
                        Spacer()
                        Text("Son \(min(5, OfficialQueryLogStore.shared.records.count))")
                            .foregroundStyle(.secondary)
                    }
                }

                Label("Kısayollar: \"Son bölgeyi Lokus'ta aç\"", systemImage: "square.grid.2x2")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Bildirimler") {
                Toggle("Favori fiyat uyarıları", isOn: favoriteAlertsBinding)
                if FavoriteNotificationService.isEnabled {
                    Stepper(
                        "Eşik: %\(Int(FavoriteNotificationService.thresholdPercent))",
                        value: favoriteThresholdBinding,
                        in: 1...20,
                        step: 1
                    )
                }
            }

            Section("Premium Özellikler") {
                Label("PDF rapor ve belge çıktısı", systemImage: "doc.fill")
                Label("Reklamsız deneyim", systemImage: "nosign")
                Label("Çoklu karşılaştırma çıktısı", systemImage: "square.stack.3d.up")
                Text("Harita analizi, piyasa panoraması, fizibilite, sözlük ve belge önizleme ücretsizdir. Premium yalnızca PDF dışa aktarma ve reklamsız kullanım içindir.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                #if DEBUG
                LabeledContent("Reklam durumu") {
                    Text(adStatusLabel)
                        .foregroundStyle(.secondary)
                }
                .font(.footnote)
                #endif
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        // Listedeki büyük header logosu kalır; üstte “Profil” yazısı yok.
        .overlay(alignment: .top) {
            if let syncToast {
                SyncFeedbackBanner(message: syncToast, isSuccess: !syncToast.contains("başarısız"))
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .task {
            await revenueCat.checkPremiumStatus()
        }
        .refreshable {
            await revenueCat.checkPremiumStatus()
            let result = await RemoteDataSyncService.shared.sync(force: true)
            withAnimation {
                syncToast = syncMessage(for: result)
            }
            try? await Task.sleep(for: .seconds(2))
            withAnimation { syncToast = nil }
        }
        .lokusAdBanner()
        .alert(purchaseAlertTitle, isPresented: $showPurchaseAlert) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(purchaseAlertMessage)
        }
    }

    private func manualSync() {
        isSyncing = true
        Task {
            let result = await RemoteDataSyncService.shared.sync(force: true)
            isSyncing = false
            withAnimation {
                syncToast = syncMessage(for: result)
            }
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation { syncToast = nil }
        }
    }

    private func syncMessage(for result: RemoteDataSyncService.SyncResult) -> String {
        if result.successCount > 0 {
            return "\(result.successCount) dosya güncellendi"
        }
        if let firstError = result.errors.first {
            return "Senkronizasyon başarısız: \(firstError)"
        }
        if result.skipped {
            return "Veriler zaten güncel"
        }
        return "Senkronizasyon tamamlanamadı"
    }

    private var favoriteAlertsBinding: Binding<Bool> {
        Binding(
            get: { FavoriteNotificationService.isEnabled },
            set: { newValue in
                FavoriteNotificationService.isEnabled = newValue
                if newValue {
                    Task { await FavoriteNotificationService.requestAuthorizationIfNeeded() }
                }
            }
        )
    }

    private var favoriteThresholdBinding: Binding<Double> {
        Binding(
            get: { FavoriteNotificationService.thresholdPercent },
            set: { FavoriteNotificationService.thresholdPercent = $0 }
        )
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private var adStatusLabel: String {
        if PremiumAccess.bypassEnabled {
            return "Kapalı (test Premium bypass)"
        }
        if PremiumAccess.inviteUnlocked {
            return "Kapalı (davet kodu)"
        }
        if revenueCat.isPremium {
            return "Kapalı (abonelik)"
        }
        if let err = adMob.lastBannerError, !err.isEmpty {
            return "Açık — banner: \(err)"
        }
        return "Açık (üst banner + her 25 dokunuşta geçiş)"
    }

    private func purchasePremium() {
        Task {
            do {
                try await revenueCat.purchasePremium()
                guard revenueCat.isPremium else { return }
                purchaseAlertTitle = "Başarılı"
                purchaseAlertMessage = appleAuth.isSignedIn
                    ? "Premium abonelik aktif ve Apple kimliğinize bağlandı."
                    : "Premium abonelik aktif. Kalıcılık için Profil → Apple ile Giriş yapın; veya “Satın Alımları Geri Yükle” kullanın."
                showPurchaseAlert = true
            } catch {
                if isPurchaseCancelled(error) {
                    // Kullanıcı iptal etti — uyarı gösterme
                    return
                }
                purchaseAlertTitle = "Satın alma hatası"
                purchaseAlertMessage = error.localizedDescription
                showPurchaseAlert = true
            }
        }
    }

    private func signOutApple() {
        Task {
            do {
                try await revenueCat.unlinkAppleUser()
                purchaseAlertTitle = "Oturum"
                purchaseAlertMessage = "Apple oturumu kapatıldı. App Store aboneliğiniz iptal edilmedi; tekrar giriş veya geri yükleme ile Premium açılır."
                showPurchaseAlert = true
            } catch {
                purchaseAlertTitle = "Oturum hatası"
                purchaseAlertMessage = error.localizedDescription
                showPurchaseAlert = true
            }
        }
    }

    private func restorePurchases() {
        Task {
            do {
                try await revenueCat.restorePurchases()
                purchaseAlertTitle = "Geri yükleme"
                purchaseAlertMessage = revenueCat.isPremium
                    ? "Premium geri yüklendi."
                    : "Geri yüklenecek satın alım bulunamadı. Aynı Apple ID ile App Store’a giriş yaptığınızdan emin olun."
                showPurchaseAlert = true
            } catch {
                purchaseAlertTitle = "Geri yükleme hatası"
                purchaseAlertMessage = error.localizedDescription
                showPurchaseAlert = true
            }
        }
    }

    private func isPurchaseCancelled(_ error: Error) -> Bool {
        let ns = error as NSError
        // RevenueCat ErrorCode.purchaseCancelledError == 1
        if ns.domain == "RevenueCat.ErrorCode", ns.code == 1 { return true }
        if error.localizedDescription.lowercased().contains("cancel") { return true }
        if error.localizedDescription.lowercased().contains("iptal") { return true }
        return false
    }

    private func manageSubscription() {
        Task {
            guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }) else {
                return
            }
            try? await AppStore.showManageSubscriptions(in: scene)
        }
    }
}

#Preview {
    NavigationStack {
        ProfileView()
    }
}
