// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Arama çubuğu genişliğinde tam enine, cam efektli yatay Güneş & Gölge Analiz Çubuğu.
/// Harita üzerinde bir nokta seçilip detay kartı aşağı alındığında belirir.
struct SolarShadowHorizontalBar: View {
    @ObservedObject var viewModel: MapViewModel
    @Binding var isVisible: Bool
    
    private var shadowHourLabel: String {
        let totalMinutes = Int(viewModel.shadowHour * 60)
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        return String(format: "%02d:%02d", h, m)
    }

    private var shadowSunIconName: String {
        switch viewModel.shadowHour {
        case 5..<7:  return "sunrise.fill"
        case 7..<17: return "sun.max.fill"
        case 17..<19: return "sunset.fill"
        default:     return "moon.stars.fill"
        }
    }

    private var shadowSunColor: Color {
        switch viewModel.shadowHour {
        case 5..<7:  return Color.orange
        case 7..<17: return Color.yellow
        case 17..<19: return Color.orange
        default:     return Color.indigo
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            // 1. Üst Satır: İkon, Saat, Mini Slider ve Detaylar
            HStack(spacing: 8) {
                // Güneş İkonu ve Saat
                HStack(spacing: 4) {
                    Image(systemName: shadowSunIconName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(shadowSunColor)

                    Text(shadowHourLabel)
                        .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.primary)
                }

                // Saat Slider'ı (Genişletilmiş)
                Slider(value: $viewModel.shadowHour, in: 5...21, step: 0.25)
                    .tint(shadowSunColor)
                    .controlSize(.mini)
                    .onChange(of: viewModel.shadowHour) { _, newHour in
                        viewModel.updateShadow(hour: newHour)
                    }

                // Cephe & Açı Bilgisi
                if let metrics = viewModel.solarMetrics {
                    HStack(spacing: 3) {
                        Image(systemName: "safari.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(Color("AccentOrange"))
                        Text(metrics.cardinalDirection)
                            .font(.system(size: 10, weight: .bold))
                        
                        Text("\(Int(metrics.elevation))°")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.primary.opacity(0.05), in: Capsule())
                }

                // Yer Şekilleri İkon Butonu
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.mapBaseStyle = (viewModel.mapBaseStyle == .terrain) ? .standard : .terrain
                    }
                } label: {
                    Image(systemName: viewModel.mapBaseStyle == .terrain ? "mountain.2.fill" : "mountain.2")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(viewModel.mapBaseStyle == .terrain ? Color("AccentOrange") : .secondary)
                        .padding(4)
                        .background(
                            viewModel.mapBaseStyle == .terrain ? Color("AccentOrange").opacity(0.15) : Color.clear,
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)

                // Kapatma Butonu
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        isVisible = false
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            // 2. Alt Satır: Kompakt Mevsim Seçici (Yaz / Bahar / Kış)
            HStack(spacing: 6) {
                seasonPill(title: "Yaz (21 Haz)", icon: "sun.max.fill", season: .summer)
                seasonPill(title: "Bahar (Ekinoks)", icon: "leaf.fill", season: .equinox)
                seasonPill(title: "Kış (21 Ara)", icon: "snowflake", season: .winter)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.2), lineWidth: 0.8)
        )
        .shadow(color: .black.opacity(0.14), radius: 10, y: 3)
    }

    @ViewBuilder
    private func seasonPill(title: String, icon: String, season: SolarSeason) -> some View {
        let isSelected = viewModel.solarSeason == season
        Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                viewModel.setSolarSeason(season)
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 9))
                Text(title)
                    .font(.system(size: 10, weight: .bold))
            }
            .foregroundStyle(isSelected ? .white : .primary.opacity(0.8))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .background(
                isSelected ? Color("AccentOrange") : Color.primary.opacity(0.06),
                in: RoundedRectangle(cornerRadius: 8)
            )
        }
        .buttonStyle(.plain)
    }
}
