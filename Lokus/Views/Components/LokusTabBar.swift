// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Sistem TabView “Daha Fazla” taşmasını önleyen 6’lı özel sekme çubuğu.
struct LokusTabBar: View {
    @Binding var selection: AppTab

    private let items: [(AppTab, String, String)] = [
        (.explore, "Keşfet", "map.fill"),
        (.market, "Piyasa", "chart.bar.doc.horizontal"),
        (.compare, "Karşılaştır", "arrow.left.arrow.right"),
        (.roi, "Fizibilite", "chart.line.uptrend.xyaxis"),
        (.documents, "Belgeler", "doc.badge.plus"),
        (.profile, "Profil", "person.circle")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.0) { tab, title, icon in
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: icon)
                            .font(.system(size: 18, weight: .semibold))
                        Text(title)
                            .font(.system(size: 9, weight: .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(selection == tab ? Color("AccentOrange") : Color.secondary)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tab.\(tab.rawValue)")
                .accessibilityLabel(title)
                .accessibilityAddTraits(selection == tab ? [.isSelected] : [])
            }
        }
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea(edges: .bottom)
                .shadow(color: .black.opacity(0.08), radius: 8, y: -2)
        }
        .accessibilityIdentifier("tab.bar")
    }
}
