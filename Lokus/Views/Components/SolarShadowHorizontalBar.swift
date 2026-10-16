// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Arama çubuğu genişliğinde tam enine, cam efektli yatay Güneş, 3D Bina & Gölge Analiz Çubuğu.
/// Harita üzerinde bir nokta seçilip detay kartı aşağı alındığında veya Güneş butonuna basıldığında açılır.
struct SolarShadowHorizontalBar: View {
    @ObservedObject var viewModel: MapViewModel
    @Binding var isVisible: Bool

    @State private var showAdvancedPresets: Bool = false

    private var shadowHourLabel: String {
        let totalMinutes = Int(viewModel.shadowHour * 60)
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        return String(format: "%02d:%02d", h, m)
    }

    private var celestialStatusText: String {
        switch viewModel.shadowHour {
        case 5..<7:   return "Gündoğumu · Uzun Alacakaranlık Gölgesi"
        case 7..<11:  return "Sabah Işığı · Doğu Cephe Aydınlanması"
        case 11..<14: return "Tepe Güneşi · Minimum Zemin Gölgesi"
        case 14..<17: return "Öğleden Sonra · Batı Cephe Aydınlanması"
        case 17..<19: return "Altın Saat · Uzayan Günbatımı Gölgesi"
        default:      return "Alacakaranlık / Gece"
        }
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
        case 7..<11: return Color.yellow
        case 11..<15: return Color(red: 255/255, green: 215/255, blue: 0/255)
        case 15..<17: return Color.orange
        case 17..<19: return Color(red: 255/255, green: 100/255, blue: 50/255)
        default:     return Color.indigo
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            // 1. Üst Satır: Saat, Güneş İkonu, Slider ve Hızlı Aksiyonlar
            HStack(spacing: 8) {
                // Güneş İkonu & Saat Etiketi
                HStack(spacing: 5) {
                    Image(systemName: shadowSunIconName)
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(shadowSunColor)
                        .shadow(color: shadowSunColor.opacity(0.6), radius: 4)

                    Text(shadowHourLabel)
                        .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.primary)
                }

                // Dinamik Zaman Sliderı
                Slider(value: $viewModel.shadowHour, in: 5...21, step: 0.25)
                    .tint(shadowSunColor)
                    .controlSize(.mini)
                    .onChange(of: viewModel.shadowHour) { _, newHour in
                        viewModel.updateShadow(hour: newHour)
                    }

                // Gelişmiş Ayarlar (3D Bina & Yerşekli Aç/Kapat) Butonu
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                        showAdvancedPresets.toggle()
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: showAdvancedPresets ? "slider.horizontal.2.square.on.square" : "slider.horizontal.3")
                            .font(.system(size: 11, weight: .bold))
                        Text(showAdvancedPresets ? "Gizle" : "3D & Arazi")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(showAdvancedPresets ? Color("AccentOrange").opacity(0.18) : Color.primary.opacity(0.06), in: Capsule())
                    .foregroundStyle(showAdvancedPresets ? Color("AccentOrange") : .secondary)
                }
                .buttonStyle(.plain)

                // Kapat Butonu
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        isVisible = false
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            // 2. Canlı Metrik Bilgi Şeridi (Gölge Boyu, Açı, Cephe, Yerşekli)
            if let metrics = viewModel.solarMetrics {
                HStack(spacing: 6) {
                    metricBadge(
                        icon: "sun.min.fill",
                        text: "\(Int(metrics.effectiveElevation))° Açı",
                        color: shadowSunColor
                    )

                    metricBadge(
                        icon: "compass.drawing",
                        text: metrics.cardinalDirection,
                        color: Color("AccentOrange")
                    )

                    metricBadge(
                        icon: "building.2.crop.circle",
                        text: "Gölge: \(Int(metrics.physicalShadowLengthMeters))m (\(viewModel.buildingHeightMode.floorsLabel))",
                        color: .primary
                    )

                    Spacer(minLength: 0)

                    Text(metrics.terrainAspect)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 2)
            }

            // 3. Gelişmiş Seçenekler (Açıldığında: 3D Bina Yüksekliği & Yerşekilleri)
            if showAdvancedPresets {
                VStack(spacing: 6) {
                    Divider().opacity(0.3)

                    // 3A. 3D Bina Yüksekliği Seçimi
                    HStack(spacing: 6) {
                        Text("3D Bina:")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)

                        ForEach(BuildingHeightPreset.allCases) { preset in
                            presetButton(
                                title: preset.rawValue,
                                icon: preset.icon,
                                isSelected: viewModel.buildingHeightMode == preset
                            ) {
                                viewModel.setBuildingHeightMode(preset)
                            }
                        }
                    }

                    // 3B. Yerşekli ve Yamaç Eğimi
                    HStack(spacing: 6) {
                        Text("Yerşekli:")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)

                        ForEach(TerrainSlopePreset.allCases) { preset in
                            presetButton(
                                title: preset.rawValue,
                                icon: preset.icon,
                                isSelected: viewModel.terrainSlopeMode == preset
                            ) {
                                viewModel.setTerrainSlopeMode(preset)
                            }
                        }
                    }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            // 4. Alt Satır: Mevsim Seçici (Yaz / Bahar / Kış)
            HStack(spacing: 6) {
                seasonPill(title: "Yaz (21 Haz · Dik Işık)", icon: "sun.max.fill", season: .summer)
                seasonPill(title: "Bahar (Ekinoks)", icon: "leaf.fill", season: .equinox)
                seasonPill(title: "Kış (21 Ara · Uzun Gölge)", icon: "snowflake", season: .winter)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.2), lineWidth: 0.8)
        )
        .shadow(color: .black.opacity(0.16), radius: 12, y: 4)
    }

    @ViewBuilder
    private func metricBadge(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 3) {
            Image(systemName: icon)
                .font(.system(size: 9))
                .foregroundStyle(color)
            Text(text)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Color.primary.opacity(0.05), in: Capsule())
    }

    @ViewBuilder
    private func presetButton(title: String, icon: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 8.5))
                Text(title)
                    .font(.system(size: 9.5, weight: isSelected ? .bold : .medium))
            }
            .foregroundStyle(isSelected ? .white : .primary.opacity(0.85))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .background(
                isSelected ? Color("AccentOrange") : Color.primary.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 7)
            )
        }
        .buttonStyle(.plain)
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
                    .font(.system(size: 10, weight: isSelected ? .bold : .semibold))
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
