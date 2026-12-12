// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI
import UserNotifications
import CoreLocation

/// Konum izni isteğini bellekte canlı tutan yardımcı sınıf.
private final class OnboardingLocationRequester: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var authorizationStatus: CLAuthorizationStatus

    override init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
    }

    func request() {
        manager.requestWhenInUseAuthorization()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        DispatchQueue.main.async {
            self.authorizationStatus = manager.authorizationStatus
        }
    }
}

/// Modern, interaktif ilk açılış özeti ve şeffaf izin yönetim sayfası.
struct OnboardingView: View {
    @Binding var hasSeenOnboarding: Bool
    @AppStorage("disclaimerAccepted") private var disclaimerAccepted = false
    @StateObject private var locationRequester = OnboardingLocationRequester()
    @State private var currentPage = 0
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var acceptedLegalInOnboarding = true

    private let totalPages = 4

    var body: some View {
        ZStack {
            Color(uiColor: .systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Üst Bar: Logo ve Turu Atla Butonu
                HStack {
                    LokusBrandView(style: .compact)
                    Spacer()
                    if currentPage < totalPages - 1 {
                        Button("Turu Atla") {
                            withAnimation { currentPage = totalPages - 1 }
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                // Slayt İçerikleri
                TabView(selection: $currentPage) {
                    // Sayfa 1: Konum Radarı & Değerleme
                    featureSlide(
                        icon: "map.fill",
                        iconColor: Color("AccentOrange"),
                        title: "Gayrimenkul Konum Radarı",
                        description: "Haritada dilediğiniz parsele veya binaya dokunarak rayiç bedel, imar durumu, altyapı ve deprem riskini anında analiz edin.",
                        highlight: "🎯 Tek dokunuşla nokta atışı analiz"
                    )
                    .tag(0)

                    // Sayfa 2: Solar Işık & Gölge
                    featureSlide(
                        icon: "sun.max.trianglebadge.exclamationmark.fill",
                        iconColor: .orange,
                        title: "Gerçekçi Güneş & Gölge Analizi",
                        description: "Günün saatlerine ve Yaz (21 Haz) / Kış (21 Ara) dönencelerine göre yapının ne kadar güneş alacağını cihaz içinde simüle edin.",
                        highlight: "❄️ Kışın evin gölgede kalma riskini test edin"
                    )
                    .tag(1)

                    // Sayfa 3: Resmi Parsel, Afet & Karşılaştırma
                    featureSlide(
                        icon: "shield.lefthalf.filled.badge.checkmark",
                        iconColor: .indigo,
                        title: "Risk, İmar ve Karşılaştırma",
                        description: "Fay hattı, DSİ su koruma havzası, yüksek gerilim ve TCMB/belediye fiyat verileriyle birden fazla bölgeyi tek ekranda kıyaslayın.",
                        highlight: "⚖️ Veriye dayalı, şeffaf yatırım kararı"
                    )
                    .tag(2)

                    // Sayfa 4: İzinler (Apple Kılavuzlarına %100 Uygun)
                    permissionsSlide
                        .tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .animation(.easeInOut(duration: 0.3), value: currentPage)

                // Alt Navigasyon Butonları
                HStack(spacing: 16) {
                    if currentPage > 0 {
                        Button {
                            withAnimation { currentPage -= 1 }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.headline)
                                .frame(width: 44, height: 44)
                                .background(Color.primary.opacity(0.08), in: Circle())
                                .foregroundStyle(.primary)
                        }
                    }

                    Spacer()

                    Button {
                        if currentPage < totalPages - 1 {
                            withAnimation { currentPage += 1 }
                        } else {
                            completeOnboarding()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Text(currentPage == totalPages - 1 ? "Keşfetmeye Başla" : "Devam Et")
                                .font(.headline)
                            Image(systemName: "arrow.right")
                                .font(.subheadline.bold())
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)
                        .background(Color("AccentOrange"), in: Capsule())
                        .shadow(color: Color("AccentOrange").opacity(0.35), radius: 6, y: 3)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
    }

    private func featureSlide(
        icon: String,
        iconColor: Color,
        title: String,
        description: String,
        highlight: String
    ) -> some View {
        VStack(spacing: 24) {
            Spacer()

            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.12))
                    .frame(width: 110, height: 110)

                Image(systemName: icon)
                    .font(.system(size: 50))
                    .foregroundStyle(iconColor)
            }

            VStack(spacing: 12) {
                Text(title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)

                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .padding(.horizontal, 16)
            }

            Text(highlight)
                .font(.caption.bold())
                .foregroundStyle(iconColor)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(iconColor.opacity(0.1), in: Capsule())

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 20)
    }

    private var permissionsSlide: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(Color("AccentOrange"))
                    .padding(.top, 16)

                VStack(spacing: 8) {
                    Text("Deneyiminizi Kişiselleştirin")
                        .font(.title3.bold())
                    Text("En doğru konum analizleri ve otomatik tapu ipuçları için izinlerinizi onaylayın. İzin vermediğinizde hiçbir bildirim gitmez.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                }

                VStack(spacing: 12) {
                    // Bildirim İzni Butonu
                    Button {
                        requestNotificationPermission()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: isNotificationGranted ? "bell.badge.fill" : "bell.fill")
                                .font(.title3)
                                .foregroundStyle(Color("AccentOrange"))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Bildirim İzni")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.primary)
                                Text("Bayram kutlamaları & haftalık tapu ipuçları")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            permissionBadge(
                                granted: isNotificationGranted,
                                denied: notificationStatus == .denied
                            )
                        }
                        .padding(12)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)

                    // Konum İzni Butonu
                    Button {
                        requestLocationPermission()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "location.fill")
                                .font(.title3)
                                .foregroundStyle(Color("AccentOrange"))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Konum İzni")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.primary)
                                Text("Yakınınızdaki parselleri ve bölge değerlerini görme")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            permissionBadge(
                                granted: isLocationGranted,
                                denied: locationRequester.authorizationStatus == .denied
                                    || locationRequester.authorizationStatus == .restricted
                            )
                        }
                        .padding(12)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)

                    // Yasal Bilgilendirme Onayı (ayrı engel ekranına gerek kalmadan akıcı geçiş)
                    Toggle(isOn: $acceptedLegalInOnboarding) {
                        Text("Sunulan fiyat, imar ve risk analizlerinin bilgi amaçlı olduğunu; resmi işlem öncesi TKGM ve belediyeden teyit gerektiğini okudum.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .tint(Color("AccentOrange"))
                    .padding(12)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
                }
                .padding(.horizontal, 20)
            }
            .padding(.bottom, 16)
        }
        .task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            notificationStatus = settings.authorizationStatus
        }
    }

    private var isNotificationGranted: Bool {
        notificationStatus == .authorized || notificationStatus == .provisional || notificationStatus == .ephemeral
    }

    private var isLocationGranted: Bool {
        locationRequester.authorizationStatus == .authorizedWhenInUse
            || locationRequester.authorizationStatus == .authorizedAlways
    }

    @ViewBuilder
    private func permissionBadge(granted: Bool, denied: Bool) -> some View {
        if granted {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color("SuccessGreen"))
        } else if denied {
            Text("Kapalı")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.06), in: Capsule())
        } else {
            Text("İzin Ver")
                .font(.caption.bold())
                .foregroundStyle(Color("AccentOrange"))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color("AccentOrange").opacity(0.12), in: Capsule())
        }
    }

    private func requestNotificationPermission() {
        Task {
            let center = UNUserNotificationCenter.current()
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            let settings = await center.notificationSettings()
            notificationStatus = settings.authorizationStatus
            if granted {
                await AutoCelebrationAndDictionaryNotificationService.shared.syncNotifications()
            }
        }
    }

    private func requestLocationPermission() {
        locationRequester.request()
    }

    private func completeOnboarding() {
        if acceptedLegalInOnboarding {
            disclaimerAccepted = true
        }
        hasSeenOnboarding = true
    }
}
