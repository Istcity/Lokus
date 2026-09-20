// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Deprem + imar + fiyatı birleştiren kısa yatırım risk özeti.
struct InvestmentRiskSummaryCard: View {
    let summary: InvestmentRiskSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(summary.tone.colorName))
                    .frame(width: 10, height: 10)
                Text("Yatırım risk özeti")
                    .font(.subheadline.bold())
                Spacer()
                Text(summary.tone.label)
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color(summary.tone.colorName).opacity(0.18), in: Capsule())
                    .foregroundStyle(Color(summary.tone.colorName))
            }

            Text(summary.headline)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)

            ForEach(summary.bullets, id: \.self) { bullet in
                HStack(alignment: .top, spacing: 6) {
                    Text("•")
                        .foregroundStyle(Color(summary.tone.colorName))
                    Text(bullet)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Yatırım risk özeti, \(summary.tone.label). \(summary.headline)")
    }
}
