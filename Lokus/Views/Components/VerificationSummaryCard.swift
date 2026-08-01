// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Çok kaynaklı veri teyit rozeti.
struct VerifiedDataBadge: View {
    let metric: VerifiedMetric
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: metric.isVerified ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(metric.isVerified ? Color("SuccessGreen") : Color("WarningAmber"))
                .font(compact ? .caption2 : .caption)
            if !compact {
                VStack(alignment: .leading, spacing: 2) {
                    Text(metric.domain.title)
                        .font(.caption.bold())
                    Text(metric.badgeText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(metric.badgeText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Konum doğrulama özeti listesi.
struct VerificationSummaryCard: View {
    let summary: LocationVerificationSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Veri Teyidi", systemImage: "checkmark.shield.fill")
                    .font(.headline)
                Spacer()
                Text("\(summary.verifiedCount)/\(summary.metrics.count)")
                    .font(.caption.bold())
                    .foregroundStyle(Color("SuccessGreen"))
            }

            if let last = summary.lastSyncAt {
                Text("Son uzak güncelleme: \(last.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            ForEach(summary.metrics, id: \.domain) { metric in
                VStack(alignment: .leading, spacing: 4) {
                    VerifiedDataBadge(metric: metric)
                    Text(metric.displayValue)
                        .font(.caption)
                    if let note = metric.note {
                        Text(note)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(metric.sources) { source in
                        HStack(spacing: 4) {
                            Image(systemName: source.isOfficial ? "building.columns" : "cpu")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text("\(source.name): \(source.valueDescription)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }
                .padding(.vertical, 4)
                if metric.domain != summary.metrics.last?.domain {
                    Divider()
                }
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
