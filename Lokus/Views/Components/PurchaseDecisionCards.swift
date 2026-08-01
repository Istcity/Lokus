// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Statik coğrafi referans noktalarına göre mesafe özeti.
struct GeographicProximityCard: View {
    let report: GeographicProximityReport

    private var categoryRows: [(GeographicFeature.Category, GeographicProximityMatch)] {
        GeographicFeature.Category.allCases.compactMap { category in
            guard let match = report.nearestByCategory[category] else { return nil }
            return (category, match)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(GeographicReferenceStore.featureCount) coğrafi referans noktasından hesaplanır")
                .font(.caption2)
                .foregroundStyle(.tertiary)

            ForEach(categoryRows, id: \.0) { category, match in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: category.icon)
                        .foregroundStyle(match.effectiveDistanceKm <= proximityHighlightKm(category) ? Color("AccentOrange") : .secondary)
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(category.displayName)
                            .font(.subheadline.weight(.medium))
                        Text("\(match.feature.name) — \(formatKm(match.effectiveDistanceKm))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Text(formatKm(match.effectiveDistanceKm))
                        .font(.caption.bold())
                        .foregroundStyle(Color("AccentOrange"))
                }
            }

            if !report.topMatches.isEmpty {
                Divider()
                Text("En yakın 3 doğal unsur")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                ForEach(report.topMatches.prefix(3)) { match in
                    HStack(spacing: 6) {
                        Image(systemName: match.feature.category.icon)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\(match.feature.name) (\(match.feature.category.displayName))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(formatKm(match.effectiveDistanceKm))
                            .font(.caption2.bold())
                    }
                }
            }
        }
    }

    private func proximityHighlightKm(_ category: GeographicFeature.Category) -> Double {
        switch category {
        case .coast: 5
        case .lake: 5
        case .river: 3
        case .stream: 1.5
        case .mountain: 10
        case .forest: 5
        }
    }

    private func formatKm(_ km: Double) -> String {
        km < 10 ? String(format: "%.1f km", km) : String(format: "%.0f km", km)
    }
}

/// Satın alma kararını etkileyen faktörler.
struct PurchaseDecisionInsightsCard: View {
    let factors: [PurchaseDecisionFactor]

    private var grouped: [(PurchaseDecisionFactor.Group, [PurchaseDecisionFactor])] {
        let groups = PurchaseDecisionFactor.Group.allCases
        return groups.compactMap { group in
            let items = factors.filter { $0.group == group }
            guard !items.isEmpty else { return nil }
            return (group, items)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if factors.isEmpty {
                Text("Bu konum için karar faktörü üretilemedi.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Coğrafya, erişim, risk ve değer kalemlerinin özeti")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                ForEach(Array(grouped.enumerated()), id: \.offset) { index, group in
                    if index > 0 { Divider() }
                    Text(group.0.rawValue)
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    ForEach(group.1) { factor in
                        factorRow(factor)
                    }
                }
            }
        }
    }

    private func factorRow(_ factor: PurchaseDecisionFactor) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: factor.icon)
                .foregroundStyle(Color(factor.sentiment.tint))
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(factor.title)
                        .font(.subheadline.weight(.medium))
                    Text(factor.sentiment.label)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(factor.sentiment.tint).opacity(0.15), in: Capsule())
                        .foregroundStyle(Color(factor.sentiment.tint))
                }
                Text(factor.summary)
                    .font(.caption)
                    .foregroundStyle(.primary)
                Text(factor.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
