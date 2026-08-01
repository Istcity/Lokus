// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Altyapı grid — kesin durum etiketli.
struct InfrastructureGrid: View {
    let infra: GeoInfrastructureData

    var body: some View {
        InfrastructureDetailGrid(infra: infra.asInfrastructure)
    }
}

struct InfrastructureDetailGrid: View {
    let infra: Infrastructure

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 10) {
            InfraGridItem(icon: "bolt.fill", label: "Elektrik", available: infra.electricity)
            InfraGridItem(icon: "drop.fill", label: "Su", available: infra.water)
            InfraGridItem(icon: "flame.fill", label: "Doğalgaz", available: infra.naturalGas)
            InfraGridItem(icon: "road.lanes", label: "Karayolu", available: infra.road)
            InfraGridItem(icon: "cable.connector", label: "Fiber", available: infra.fiber)
            InfraGridItem(icon: "bus.fill", label: "Toplu Taşıma", available: infra.publicTransport)
            InfraGridItem(icon: "wifi", label: "İnternet", available: infra.internet)
        }
    }
}

struct InfraGridItem: View {
    let icon: String
    let label: String
    let available: Bool

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(available ? Color("SuccessGreen") : .secondary)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text(available ? "Mevcut" : "Yok")
                .font(.caption2.bold())
                .foregroundStyle(available ? Color("SuccessGreen") : Color("DangerRed").opacity(0.8))
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemBackground).opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityLabel("\(label): \(available ? "mevcut" : "yok")")
    }
}
