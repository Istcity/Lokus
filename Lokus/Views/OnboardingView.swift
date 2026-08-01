// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// İlk açılış 3 slaytlık tanıtım turu.
struct OnboardingView: View {
    @Binding var hasSeenOnboarding: Bool
    @State private var page = 0

    private let slides: [OnboardingSlide] = [
        OnboardingSlide(
            icon: "map.fill",
            title: "Konum Analizi",
            detail: "Haritaya dokunarak fiyat tahmini, imar, altyapı, deprem riski (fay + zemin) ve Lokus Skoru görün. İlk açılışta Kadıköy örneği otomatik yüklenir."
        ),
        OnboardingSlide(
            icon: "square.3.layers.3d.top.filled",
            title: "Harita Katmanları",
            detail: "Parsel, imar, altyapı, fay hatları ve yüksek gerilim katmanlarını açıp kapatarak bölgeyi katman katman inceleyin."
        ),
        OnboardingSlide(
            icon: "chart.bar.doc.horizontal",
            title: "Piyasa & Fizibilite",
            detail: "81 il piyasa panoraması, ROI hesaplayıcı, 50+ tapu terimi ve 16 resmi belge şablonu uygulama içinde hazır."
        ),
        OnboardingSlide(
            icon: "checkmark.shield.fill",
            title: "Veri Kaynakları",
            detail: "TCMB, idari indeks, TKGM referansları ve gömülü veri setleri bir arada sunulur. Fiyatlar tahmindir; yatırım kararı için resmi kaynakları teyit edin."
        ),
    ]

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(Array(slides.enumerated()), id: \.offset) { index, slide in
                    slidePage(slide)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .animation(.easeInOut, value: page)

            HStack(spacing: 12) {
                if page > 0 {
                    Button("Geri") {
                        withAnimation { page -= 1 }
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()

                Button(page == slides.count - 1 ? "Başla" : "İleri") {
                    if page == slides.count - 1 {
                        hasSeenOnboarding = true
                    } else {
                        withAnimation { page += 1 }
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(Color("AccentOrange"))
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
        }
        .background(Color("SurfaceWhite").ignoresSafeArea())
    }

    private func slidePage(_ slide: OnboardingSlide) -> some View {
        VStack(spacing: 28) {
            Spacer()

            LokusBrandView(style: .hero)
                .padding(.bottom, 8)

            Image(systemName: slide.icon)
                .font(.system(size: 56))
                .foregroundStyle(Color("AccentOrange"))
                .symbolRenderingMode(.hierarchical)

            VStack(spacing: 12) {
                Text(slide.title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                Text(slide.detail)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
    }
}

private struct OnboardingSlide {
    let icon: String
    let title: String
    let detail: String
}

#Preview {
    OnboardingView(hasSeenOnboarding: .constant(false))
}
