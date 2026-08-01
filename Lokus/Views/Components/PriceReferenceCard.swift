// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Çok kaynaklı fiyat referans kartı.
struct PriceReferenceCard: View {
    let estimate: PriceEstimate
    var showCalibrationHint: Bool = false
    var embedded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                if !embedded {
                    Label("Fiyat Referansları", systemImage: "banknote.fill")
                        .font(.subheadline.bold())
                }
                Spacer()
                Text(estimate.confidence.rawValue)
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color(estimate.confidence.tint).opacity(0.15), in: Capsule())
                    .foregroundStyle(Color(estimate.confidence.tint))
            }

            HStack(spacing: 16) {
                priceColumn(label: "Konut m²", value: estimate.housePricePerM2)
                priceColumn(label: "Arsa m²", value: estimate.landPricePerM2)
            }

            Text("\(Int(estimate.lowHousePricePerM2).formatted()) – \(Int(estimate.highHousePricePerM2).formatted()) ₺/m² aralık")
                .font(.caption2)
                .foregroundStyle(.secondary)

            if let rayicHouse = estimate.municipalRayicHousePerM2 {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Belediye rayiç (resmi)", systemImage: "building.columns.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)

                    HStack(spacing: 16) {
                        priceColumn(label: "Konut m²", value: rayicHouse)
                        if let rayicLand = estimate.municipalRayicLandPerM2 {
                            priceColumn(label: "Arsa m²", value: rayicLand)
                        }
                    }

                    if let label = estimate.municipalRayicLabel {
                        Text(label)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                    Text("Belediyeden alınan emlak vergisi rayiç değeridir; yukarıdaki Lokus ortalamasından ayrıdır.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 4)
            }

            ForEach(estimate.sources.filter { $0.id != "municipal-rayic" }) { source in
                HStack(spacing: 6) {
                    Image(systemName: sourceIcon(for: source))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(source.name)
                        .font(.caption2)
                    Spacer()
                    Text("\(Int(source.valuePerM2).formatted()) ₺/m²")
                        .font(.caption2.bold())
                }
            }

            Text(estimate.methodologyNote)
                .font(.caption2)
                .foregroundStyle(.tertiary)

            Text("Konut m² asgari tabanı ilgili ilin TCMB ortancasıdır. Prestij referansları TCMB + enflasyon (TÜFE) + döviz (USD/TRY) karışımıyla ölçeklenir; referans dosyası sık güncellenmese de makro artış analizi takip eder.")
                .font(.caption2)
                .foregroundStyle(.tertiary)

            Text(LegalPriceAttribution.estimateDisclaimer)
                .font(.caption2)
                .foregroundStyle(.tertiary)

            Text(LokusLegalRights.methodologyNotice)
                .font(.caption2)
                .foregroundStyle(.tertiary)

            if showCalibrationHint {
                NavigationLink {
                    PriceCalibrationSheet()
                } label: {
                    Label("Fiyat kalibrasyonu (±20%)", systemImage: "slider.horizontal.3")
                        .font(.caption)
                }
            }
        }
        .padding(embedded ? 0 : 12)
        .background {
            if !embedded {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.ultraThinMaterial)
            }
        }
    }

    private func priceColumn(label: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text("\(Int(value).formatted()) ₺")
                .font(.subheadline.bold())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sourceIcon(for source: PriceReferenceSource) -> String {
        switch source.id {
        case "tcmb": return "building.columns.fill"
        case "market-premium": return "flame.fill"
        case "settlement-comparables": return "point.3.connected.trianglepath.dotted"
        default: return source.isOfficial ? "building.columns" : "chart.bar.doc.horizontal"
        }
    }
}
