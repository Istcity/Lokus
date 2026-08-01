// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Favori bölgelerden portföy özeti ve yatırım göstergeleri.
struct InvestmentDashboardView: View {
    @ObservedObject private var favorites = FavoritesStore.shared

    private var portfolioRows: [(SavedLocation, Double, Double)] {
        favorites.favorites.compactMap { location in
            guard let (province, district) = try? AdministrativeDataStore.shared.district(
                provinceName: location.provinceName,
                districtName: location.districtName
            ) else { return nil }
            let estimate = RegionEstimator.priceEstimate(
                at: location.coordinate,
                settlementName: location.name,
                district: district,
                province: province,
                isSettlementNeighborhood: true
            )
            let yield = RentalYieldAnalyzer.yield(at: location.coordinate)?.yieldPercent ?? 0
            return (location, estimate.housePricePerM2, yield)
        }
    }

    private var averageYield: Double {
        let yields = portfolioRows.map(\.2)
        guard !yields.isEmpty else { return 0 }
        return yields.reduce(0, +) / Double(yields.count)
    }

    private var indicativePortfolioValue: Double {
        portfolioRows.reduce(0) { partial, row in
            partial + row.0.village.landPricePerM2 * 500 + row.1 * 500 * row.0.village.zoning.kaks
        }
    }

    var body: some View {
        List {
            Section("Portföy Özeti") {
                LabeledContent("Favori bölge", value: "\(favorites.favorites.count)")
                LabeledContent("Ort. kira getirisi") {
                    Text(String(format: "%.1f%%", averageYield))
                }
                LabeledContent("Gösterge portföy") {
                    Text("\(Int(indicativePortfolioValue).formatted()) ₺")
                }
            }

            if portfolioRows.isEmpty {
                ContentUnavailableView(
                    "Portföy boş",
                    systemImage: "chart.pie",
                    description: Text("Keşfet'ten favori ekleyerek portföyünüzü oluşturun.")
                )
            } else {
                Section("Bölgeler") {
                    ForEach(portfolioRows.sorted { $0.2 > $1.2 }, id: \.0.id) { row in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.0.name)
                                .font(.headline)
                            Text("\(row.0.districtName), \(row.0.provinceName)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack {
                                Text("Konut: \(Int(row.1).formatted()) ₺/m²")
                                Spacer()
                                Text(String(format: "%.1f%% getiri", row.2))
                                    .foregroundStyle(Color("SuccessGreen"))
                            }
                            .font(.caption2)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    NavigationLink {
                        FavoritesView()
                    } label: {
                        Label("Favorileri Yönet", systemImage: "star.fill")
                    }
                }
            }
        }
        .navigationTitle("Yatırım Paneli")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { favorites.load() }
        .lokusAdBanner()
    }
}
