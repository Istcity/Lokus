// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Harita ilk açılışında oyunlardaki gibi öğretici interaktif rehber katmanı (Interactive Coach Marks).
struct InteractiveCoachTourOverlay: View {
    @Binding var isPresented: Bool
    @State private var step = 0

    private let totalSteps = 3

    var body: some View {
        ZStack {
            // Yarı saydam koyu arka plan
            Color.black.opacity(0.68)
                .ignoresSafeArea()
                .onTapGesture {
                    advanceStep()
                }

            VStack {
                // Üst: Turu Atla Butonu
                HStack {
                    Spacer()
                    Button("Turu Atla") {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            isPresented = false
                        }
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                .padding(.horizontal, 20)
                .safeAreaPadding(.top, 16)

                Spacer()

                // Adıma Özel Odaklama / Rehber Kartı
                if step == 0 {
                    step1MapTouchGuide
                } else if step == 1 {
                    step2SunShadowGuide
                } else {
                    step3Parcel3DGuide
                }

                Spacer()

                // Alt İlerleme ve Devam Butonu
                HStack {
                    // Sayfa Noktaları
                    HStack(spacing: 6) {
                        ForEach(0..<totalSteps, id: \.self) { idx in
                            Circle()
                                .fill(step == idx ? Color("AccentOrange") : Color.white.opacity(0.35))
                                .frame(width: step == idx ? 8 : 6, height: step == idx ? 8 : 6)
                        }
                    }

                    Spacer()

                    Button {
                        advanceStep()
                    } label: {
                        HStack(spacing: 6) {
                            Text(step == totalSteps - 1 ? "Anladım, Başla!" : "Sonraki Adım")
                                .font(.subheadline.bold())
                            Image(systemName: step == totalSteps - 1 ? "checkmark.circle.fill" : "chevron.right")
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color("AccentOrange"), in: Capsule())
                    }
                }
                .padding(.horizontal, 24)
                .safeAreaPadding(.bottom, 24)
            }
        }
        .environment(\.colorScheme, .dark)
        .transition(.opacity)
    }

    // 1. Adım: Haritaya Dokunma
    private var step1MapTouchGuide: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color("AccentOrange").opacity(0.6), lineWidth: 2)
                    .frame(width: 70, height: 70)

                Circle()
                    .fill(Color("AccentOrange").opacity(0.2))
                    .frame(width: 50, height: 50)

                Image(systemName: "hand.tap.fill")
                    .font(.title)
                    .foregroundStyle(.white)
            }

            VStack(spacing: 6) {
                Text("1. Haritaya Dokunun")
                    .font(.title3.bold())
                    .foregroundStyle(.white)

                Text("İncelemek istediğiniz parsele, arsaya veya eve dokunarak anında değerleme ve konum analizini başlatın.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 28)
        }
    }

    // 2. Adım: Gün Işığı & Gölge
    private var step2SunShadowGuide: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.25))
                    .frame(width: 70, height: 70)

                Image(systemName: "sun.max.trianglebadge.exclamationmark.fill")
                    .font(.title)
                    .foregroundStyle(.yellow)
            }

            VStack(spacing: 6) {
                Text("2. Güneş & Gölge Butonu")
                    .font(.title3.bold())
                    .foregroundStyle(.white)

                Text("Sağ alttaki güneş butonuna dokunarak günün saatlerine ve Yaz/Kış mevsimlerine göre yapının güneş alma durumunu test edin.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 28)
        }
    }

    // 3. Adım: TKGM Parsel & 3D Dalış
    private var step3Parcel3DGuide: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.25))
                    .frame(width: 70, height: 70)

                Image(systemName: "mountain.2.fill")
                    .font(.title)
                    .foregroundStyle(.white)
            }

            VStack(spacing: 6) {
                Text("3. TKGM Parsel & 3D Arazi")
                    .font(.title3.bold())
                    .foregroundStyle(.white)

                Text("Nokta seçtiğinizde harita 3D dalış açısıyla yaklaşır; TKGM resmi parsel sınırını ve eğimi gerçekçi olarak görürsünüz.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 28)
        }
    }

    private func advanceStep() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            if step < totalSteps - 1 {
                step += 1
            } else {
                isPresented = false
            }
        }
    }
}
