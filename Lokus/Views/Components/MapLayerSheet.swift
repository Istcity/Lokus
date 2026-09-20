// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Harita katmanları ve altlık görünümü — yüzen düğme + alt sayfa.
struct MapLayerToolbar: View {
    @Binding var activeOverlays: Set<MapOverlayType>
    @Binding var mapBaseStyle: MapBaseStyle
    @Binding var budgetFilterEnabled: Bool
    @Binding var budgetThresholdPerM2: Double
    @State private var showSheet = false

    private var badgeCount: Int {
        activeOverlays.count
            + (mapBaseStyle == .standard ? 0 : 1)
            + (budgetFilterEnabled ? 1 : 0)
    }

    var body: some View {
        Button {
            showSheet = true
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: mapBaseStyle == .satellite ? "globe.americas.fill" : "square.3.layers.3d")
                    .font(.title3)
                    .foregroundStyle(Color("AccentOrange"))
                    .padding(12)
                    .background(.ultraThinMaterial, in: Circle())
                    .shadow(radius: 2)

                if badgeCount > 0 {
                    Text("\(badgeCount)")
                        .font(.caption2.bold())
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(Color("AccentOrange"), in: Circle())
                        .offset(x: 4, y: -4)
                }
            }
        }
        .accessibilityLabel("Harita katmanları ve görünüm")
        .sheet(isPresented: $showSheet) {
            MapLayerSheet(
                activeOverlays: $activeOverlays,
                mapBaseStyle: $mapBaseStyle,
                budgetFilterEnabled: $budgetFilterEnabled,
                budgetThresholdPerM2: $budgetThresholdPerM2
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }
}

struct MapLayerSheet: View {
    @Binding var activeOverlays: Set<MapOverlayType>
    @Binding var mapBaseStyle: MapBaseStyle
    @Binding var budgetFilterEnabled: Bool
    @Binding var budgetThresholdPerM2: Double
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Katmanlar harita üzerinde renkli poligon/çizgi olarak gösterilir. Parsel (mavi), imar (turuncu), altyapı (yeşil), fay hatları (kırmızı), yüksek gerilim (sarı).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Deprem riski katmanı: 59 aktif fay segmenti (KAF/DAF/Ege); analizde zemin çarpanı da uygulanır. Yüksek gerilim: 380/154 kV hatları ve geçiş noktaları (⚡). Pilot parsel/imar: Kadıköy.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Harita Görünümü") {
                    ForEach(MapBaseStyle.allCases) { style in
                        Button {
                            mapBaseStyle = style
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: style.icon)
                                    .frame(width: 28)
                                    .foregroundStyle(mapBaseStyle == style ? Color("AccentOrange") : .secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(style.title)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text(style.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: mapBaseStyle == style ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(mapBaseStyle == style ? Color("AccentOrange") : Color.secondary.opacity(0.4))
                            }
                        }
                    }
                }

                Section("Bütçe filtresi") {
                    Toggle(isOn: $budgetFilterEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Eşik altı ₺/m² vurgula")
                                .font(.body.weight(.medium))
                            Text("İlçe fiyat çapasına göre bütçenizin altındaki alanları yeşil rozetle gösterin.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(Color("AccentOrange"))
                    .accessibilityIdentifier("explore.budgetFilter.toggle")

                    if budgetFilterEnabled {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Eşik")
                                Spacer()
                                Text("\(Int(budgetThresholdPerM2).formatted()) ₺/m²")
                                    .font(.caption.bold())
                                    .foregroundStyle(Color("AccentOrange"))
                            }
                            Slider(
                                value: $budgetThresholdPerM2,
                                in: BudgetFilterStore.minThreshold...BudgetFilterStore.maxThreshold,
                                step: 5_000
                            )
                            .tint(Color("AccentOrange"))
                            .accessibilityIdentifier("explore.budgetFilter.slider")
                        }
                    }
                }

                Section("Harita Katmanları") {
                    ForEach(MapOverlayType.allCases) { layer in
                        Button {
                            toggle(layer)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: layer.icon)
                                    .frame(width: 28)
                                    .foregroundStyle(activeOverlays.contains(layer) ? Color("AccentOrange") : .secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(layer.title)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text(layer.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: activeOverlays.contains(layer) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(activeOverlays.contains(layer) ? Color("AccentOrange") : Color.secondary.opacity(0.4))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Harita Özellikleri")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tamam") { dismiss() }
                }
            }
        }
    }

    private func toggle(_ layer: MapOverlayType) {
        if activeOverlays.contains(layer) {
            activeOverlays.remove(layer)
        } else {
            activeOverlays.insert(layer)
        }
    }
}
