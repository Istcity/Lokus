// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import SwiftUI

/// Haritada seçim yokken örnek konum ve piyasa kısayolları.
struct DiscoverQuickStartCard: View {
    let onSample: (CLLocationCoordinate2D) -> Void
    let onMarket: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Keşfe Başla")
                        .font(.headline)
                    Text("Haritaya dokunun veya örnek bir bölge seçin.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: onMarket) {
                    Label("81 İl", systemImage: "chart.bar.doc.horizontal")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .tint(Color("AccentOrange"))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(SampleLocationCatalog.featured) { sample in
                        Button {
                            onSample(sample.coordinate)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Label(sample.title, systemImage: sample.systemImage)
                                    .font(.caption.bold())
                                    .lineLimit(1)
                                Text(sample.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            .frame(width: 168, alignment: .leading)
                            .padding(12)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color("AccentOrange").opacity(0.2), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
        .accessibilityElement(children: .contain)
    }
}

#Preview {
    DiscoverQuickStartCard(onSample: { _ in }, onMarket: {})
        .padding()
}
