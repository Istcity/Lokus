// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

private struct CompareRegionMetrics: Identifiable {
    let location: SavedLocation
    let liveHousePrice: Double
    let liveLandPrice: Double
    let rentalYieldPercent: Double
    let lokusScoreTotal: Int
    let lokusGrade: String
    let lokusComponents: [LokusScoreComponent]
    let valueScore: Double

    var id: UUID { location.id }
}

/// En fazla 3 bölgeyi yan yana karşılaştırır — skor, canlı metrikler ve PDF.
struct CompareRegionsView: View {
    @Environment(\.dismiss) private var dismiss
    let locations: [SavedLocation]

    @State private var sharePayload: SharePayload?
    @State private var showPremiumExportAlert = false
    @State private var isWatchingAd = false

    private var metrics: [CompareRegionMetrics] {
        locations.map { location in
            let live = liveEstimate(for: location)
            let yield = RentalYieldAnalyzer.yield(at: location.coordinate)?.yieldPercent ?? 0
            let infraScore = Double(infrastructureCount(location.village.infrastructure))
            let estimate = priceEstimate(for: location)
            let score = LokusScoreService.compute(
                priceEstimate: estimate,
                verification: nil,
                infrastructure: location.village.infrastructure,
                nearestFaultKm: nil
            )
            let valueScore = Double(score.total) + (yield * 4) + infraScore - (live.house / 80_000)
            return CompareRegionMetrics(
                location: location,
                liveHousePrice: live.house,
                liveLandPrice: live.land,
                rentalYieldPercent: yield,
                lokusScoreTotal: score.total,
                lokusGrade: score.grade,
                lokusComponents: score.components,
                valueScore: valueScore
            )
        }
    }

    private var bestValueId: UUID? {
        metrics.max(by: { $0.valueScore < $1.valueScore })?.id
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if metrics.count >= 2 {
                        CompareScoreRadarView(
                            scores: metrics.map {
                                (name: $0.location.name, total: $0.lokusScoreTotal, components: $0.lokusComponents)
                            }
                        )
                        .padding(.horizontal)

                        CompareInvestorSummaryView(
                            metrics: metrics.map {
                                (
                                    name: $0.location.name,
                                    score: $0.lokusScoreTotal,
                                    grade: $0.lokusGrade,
                                    house: $0.liveHousePrice,
                                    yield: $0.rentalYieldPercent,
                                    isBest: $0.id == bestValueId
                                )
                            }
                        )
                        .padding(.horizontal)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 12) {
                            ForEach(metrics) { item in
                                compareCard(for: item, isBestValue: item.id == bestValueId)
                                    .frame(width: 260)
                            }
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("Karşılaştırma")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                        .accessibilityIdentifier("compare.close")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task {
                            guard await PremiumFeatureGate.ensureExportAccess() else {
                                showPremiumExportAlert = true
                                return
                            }
                            exportPDF()
                        }
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .disabled(locations.isEmpty)
                    .accessibilityIdentifier("compare.export")
                }
            }
            .sheet(item: $sharePayload) { payload in
                ShareSheet(items: [payload.url])
            }
            .alert("Premium veya reklam", isPresented: $showPremiumExportAlert) {
                Button("Tamam", role: .cancel) {}
                Button(isWatchingAd ? "Yükleniyor…" : "Reklam İzle") {
                    Task { await watchAdAndExport() }
                }
                .disabled(isWatchingAd)
            } message: {
                Text(PremiumFeatureGate.exportDenialMessage)
            }
        }
    }

    private func compareCard(for item: CompareRegionMetrics, isBestValue: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(item.location.name)
                    .font(.headline)
                if isBestValue {
                    Text("En iyi değer")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color("SuccessGreen").opacity(0.2), in: Capsule())
                        .foregroundStyle(Color("SuccessGreen"))
                }
            }
            Text("\(item.location.districtName), \(item.location.provinceName)")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                Text("Lokus Skoru")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(item.lokusScoreTotal) · \(item.lokusGrade)")
                    .font(.title3.bold())
                    .foregroundStyle(Color(item.lokusScoreTotal >= 75 ? "SuccessGreen" : item.lokusScoreTotal >= 50 ? "WarningAmber" : "DangerRed"))
            }

            ProgressView(value: Double(item.lokusScoreTotal), total: Double(LokusScoreService.maxTotal))
                .tint(Color(item.lokusScoreTotal >= 75 ? "SuccessGreen" : item.lokusScoreTotal >= 50 ? "WarningAmber" : "DangerRed"))

            investorMiniBullets(for: item)

            Divider()

            metric("Konut m² (canlı)", value: "\(Int(item.liveHousePrice).formatted()) ₺", highlight: isBestValue)
            metric("Arsa m² (canlı)", value: "\(Int(item.liveLandPrice).formatted()) ₺")
            metric("Kira getirisi", value: String(format: "%.1f%%", item.rentalYieldPercent), highlight: isBestValue)
            metric("İmar", value: item.location.village.zoning.status.rawValue)
            metric("TAKS", value: String(format: "%.2f", item.location.village.zoning.taks))
            metric("KAKS", value: String(format: "%.2f", item.location.village.zoning.kaks))
            metric("Kat", value: item.location.village.zoning.maxFloors)

            HStack(spacing: 8) {
                infraDot("bolt.fill", item.location.village.infrastructure.electricity)
                infraDot("drop.fill", item.location.village.infrastructure.water)
                infraDot("flame.fill", item.location.village.infrastructure.naturalGas)
                infraDot("wifi", item.location.village.infrastructure.internet)
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            if isBestValue {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color("SuccessGreen"), lineWidth: 2)
            }
        }
    }

    private func liveEstimate(for location: SavedLocation) -> (house: Double, land: Double) {
        let estimate = priceEstimate(for: location)
        return (
            estimate?.housePricePerM2 ?? location.village.housePricePerM2,
            estimate?.landPricePerM2 ?? location.village.landPricePerM2
        )
    }

    private func priceEstimate(for location: SavedLocation) -> PriceEstimate? {
        guard let (province, district) = try? AdministrativeDataStore.shared.district(
            provinceName: location.provinceName,
            districtName: location.districtName
        ) else { return nil }
        return RegionEstimator.priceEstimate(
            at: location.coordinate,
            settlementName: location.name,
            district: district,
            province: province,
            isSettlementNeighborhood: true
        )
    }

    private func infrastructureCount(_ infra: Infrastructure) -> Int {
        [infra.electricity, infra.water, infra.naturalGas, infra.road, infra.internet, infra.publicTransport, infra.fiber]
            .filter { $0 }.count
    }

    private func investorMiniBullets(for item: CompareRegionMetrics) -> some View {
        let risk: String = {
            if item.lokusScoreTotal >= 75 { return "Risk görece düşük" }
            if item.lokusScoreTotal >= 50 { return "Orta risk — doğrulama önerilir" }
            return "Yüksek belirsizlik"
        }()
        return VStack(alignment: .leading, spacing: 2) {
            Text("• \(risk)")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text("• Değer: \(Int(item.liveHousePrice).formatted()) ₺/m² · kira \(String(format: "%.1f%%", item.rentalYieldPercent))")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func metric(_ title: String, value: String, highlight: Bool = false) -> some View {
        HStack {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.bold())
                .foregroundStyle(highlight ? Color("SuccessGreen") : .primary)
        }
    }

    private func infraDot(_ icon: String, _ active: Bool) -> some View {
        Image(systemName: icon)
            .font(.caption)
            .foregroundStyle(active ? Color("SuccessGreen") : Color("TextSecondary").opacity(0.3))
    }

    private func watchAdAndExport() async {
        isWatchingAd = true
        defer { isWatchingAd = false }
        guard await PremiumFeatureGate.unlockExportWithRewardedAd() else { return }
        exportPDF()
    }

    private func exportPDF() {
        do {
            let url = try RegionReportGenerator().generateCompareReport(locations: locations)
            Task { @MainActor in
                await Task.yield()
                sharePayload = SharePayload(url: url)
            }
        } catch {}
    }
}
