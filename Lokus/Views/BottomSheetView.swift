// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import SwiftUI
import UIKit

/// Köy bilgilerini cam efektli alt panelde gösterir.
struct BottomSheetView: View {
    let village: Village
    let coordinate: CLLocationCoordinate2D
    var settlement: ResolvedSettlement?
    var priceEstimate: PriceEstimate?
    var lokusScore: LokusScore?
    var nearestFault: (fault: FaultLine, distanceKm: Double)?
    var faultAnalysis: FaultProximityReport?
    var environmentProfile: RegionEnvironmentProfile?
    var tkgmLookup: TKGMParcelResult?
    var onDismiss: (() -> Void)?
    var onZoningUpdated: (() -> Void)?
    var onRefresh: (() async -> Void)?

    @ObservedObject private var favorites = FavoritesStore.shared
    @State private var savedToast = false
    @State private var syncToast: String?
    @State private var showARPreview = false
    @State private var showPremiumExportAlert = false

    private var isFavorite: Bool {
        favorites.contains(name: village.name, district: settlement?.districtName ?? "")
    }

    private var environmentServicesPOI: GeoPOIData {
        let empty = GeoPOIData(okullar: [], hastaneler: [], marketler: [], parklar: [], duraklar: [])
        guard let report = environmentProfile?.publicFacilities else { return empty }
        return PublicFacilityProximityAnalyzer.poiData(from: report)
    }

    private var resolvedPriceEstimate: PriceEstimate? {
        if let priceEstimate { return priceEstimate }
        guard let settlement,
              let (province, district) = try? AdministrativeDataStore.shared.district(
                provinceName: settlement.provinceName,
                districtName: settlement.districtName
              ) else { return nil }
        return RegionEstimator.priceEstimate(
            at: coordinate,
            settlementName: settlement.settlementName,
            district: district,
            province: province,
            population: settlement.officialPopulation,
            isSettlementNeighborhood: settlement.isNeighborhood
        )
    }

    private var resolvedLokusScore: LokusScore {
        if let lokusScore { return lokusScore }
        return LokusScoreService.compute(
            priceEstimate: resolvedPriceEstimate,
            verification: environmentProfile?.verification,
            infrastructure: village.infrastructure,
            nearestFaultKm: nearestFault?.distanceKm,
            geographic: environmentProfile?.geographicProximity,
            terrainFeatures: environmentProfile?.terrainProximityFeatures ?? []
        )
    }

    var body: some View {
        LokusVerticalScroll {
            VStack(alignment: .leading, spacing: 14) {
                headerRow
                locationMeta

                sectionCard(title: "Resmi Parsel Sorgu", icon: "building.columns") {
                    OfficialQueryActionsView(
                        coordinate: coordinate,
                        settlement: settlement,
                        tkgmLookup: tkgmLookup,
                        showZoning: true,
                        showInfrastructure: false
                    )
                }

                if let resolvedPriceEstimate {
                    sectionCard(title: "Piyasa Karşılaştırma", icon: "storefront") {
                        MarketplaceCompareCard(
                            coordinate: coordinate,
                            settlement: settlement,
                            priceEstimate: resolvedPriceEstimate
                        )
                    }
                }

                sectionCard(title: "Lokus Skoru", icon: "star.circle.fill") {
                    LokusScoreCard(score: resolvedLokusScore)
                }

                sectionCard(title: "İmar Durumu", icon: "building.2") {
                    ZoningInfoRow(zoning: village.zoning, showDisclaimer: true, embedded: true)
                }

                sectionCard(title: "Altyapı", icon: "bolt.fill") {
                    InfrastructureDetailGrid(infra: village.infrastructure)
                }

                sectionCard(title: "Çevre Hizmetleri", icon: "mappin.and.ellipse") {
                    POIListView(pois: environmentServicesPOI)
                }

                InlineAdBanner()

                if let environmentProfile {
                    sectionCard(title: "Coğrafi Yakınlık", icon: "map.fill") {
                        if let geo = environmentProfile.geographicProximity {
                            GeographicProximityCard(report: geo)
                        } else {
                            Text("Coğrafi referans verisi yüklenemedi.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    sectionCard(title: "Satın Alma Faktörleri", icon: "lightbulb.fill") {
                        PurchaseDecisionInsightsCard(factors: environmentProfile.purchaseDecisionFactors)
                    }

                    sectionCard(title: "İklim ve Çevre", icon: "leaf.fill") {
                        ClimateEnvironmentCard(profile: environmentProfile)
                    }

                    sectionCard(title: "Arazi Yapısı", icon: "mountain.2.fill") {
                        TerrainStructureCard(profile: environmentProfile)
                    }
                }

                if let nearestFault {
                    sectionCard(title: "Deprem Riski", icon: "waveform.path.ecg") {
                        EarthquakeRiskCard(
                            assessment: EarthquakeRiskService.assess(
                                distanceKm: nearestFault.distanceKm,
                                fault: nearestFault.fault,
                                faultAnalysis: faultAnalysis,
                                geographic: environmentProfile?.geographicProximity,
                                terrainFeatures: environmentProfile?.terrainProximityFeatures ?? []
                            )
                        )
                    }
                }

                if let resolvedPriceEstimate {
                    sectionCard(title: "Fiyat Analizi", icon: "banknote.fill") {
                        PriceReferenceCard(estimate: resolvedPriceEstimate, showCalibrationHint: true, embedded: true)
                    }

                    if let valuation = parcelValuation(estimate: resolvedPriceEstimate) {
                        sectionCard(title: "Parsel Değerlemesi", icon: "square.grid.3x3") {
                            ParcelPricingCard(valuation: valuation)
                        }
                    }

                    if let plate = settlement?.provincePlate, plate > 0 {
                        sectionCard(title: "Fiyat Zaman Serisi", icon: "chart.xyaxis.line") {
                            TCMBPriceChart(
                                plate: plate,
                                districtMultiplier: districtMultiplier,
                                title: "TCMB Endeks"
                            )
                        }
                    }
                }

                feasibilityTransferButton

                if let resolvedPriceEstimate, parcelValuation(estimate: resolvedPriceEstimate) != nil {
                    Button {
                        showARPreview = true
                    } label: {
                        Label("AR Parsel Önizleme", systemImage: "arkit")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .refreshable {
            await onRefresh?()
            withAnimation {
                syncToast = "Veriler senkronize edildi"
            }
            try? await Task.sleep(for: .seconds(2))
            withAnimation { syncToast = nil }
        }
        .overlay(alignment: .top) {
            if savedToast {
                Text("Favorilere eklendi")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color("SuccessGreen").opacity(0.9), in: Capsule())
                    .foregroundStyle(.white)
                    .offset(y: -20)
                    .transition(.move(edge: .top).combined(with: .opacity))
            } else if let syncToast {
                SyncFeedbackBanner(message: syncToast)
                    .offset(y: -20)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .onAppear {
            AnalysisContextStore.record(
                verification: environmentProfile?.verification,
                locationLabel: settlement.map { "\($0.settlementName), \($0.districtName)" } ?? village.name
            )
        }
        .alert("Premium gerekli", isPresented: $showPremiumExportAlert) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(PremiumFeatureGate.exportDenialMessage)
        }
        .sheet(isPresented: $showARPreview) {
            if let valuation = resolvedPriceEstimate.flatMap({ parcelValuation(estimate: $0) }) {
                NavigationStack {
                    ARParcelPreviewView(
                        landAreaM2: valuation.landAreaM2,
                        parcelLabel: valuation.parcelLabel
                    )
                }
            }
        }
    }

    private var districtMultiplier: Double {
        guard let settlement,
              let (province, district) = try? AdministrativeDataStore.shared.district(
                provinceName: settlement.provinceName,
                districtName: settlement.districtName
              ) else { return 1.0 }
        return DistrictPricePremium.multiplier(district: district, province: province)
    }

    private func parcelValuation(estimate: PriceEstimate) -> ParcelPricingService.ParcelValuation? {
        ParcelPricingService.valuation(
            tkgm: tkgmLookup,
            geoParcel: nil,
            zoning: village.zoning,
            priceEstimate: estimate,
            parcelLabel: tkgmLookup.map { "Ada \($0.adaNo) / Parsel \($0.parselNo)" }
        )
    }

    @ViewBuilder
    private var feasibilityTransferButton: some View {
        if tkgmLookup != nil {
            Button {
                FeasibilityContextStore.transferToFeasibility(
                    coordinate: coordinate,
                    village: village,
                    settlement: settlement,
                    tkgm: tkgmLookup,
                    geoParcel: nil,
                    priceEstimate: resolvedPriceEstimate
                )
            } label: {
                Label("Fizibiliteye Aktar", systemImage: "chart.line.uptrend.xyaxis")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color("AccentOrange"))
        }
    }

    private var headerRow: some View {
        HStack {
            RoundedRectangle(cornerRadius: 3)
                .fill(Color.secondary.opacity(0.4))
                .frame(width: 40, height: 5)
            Spacer()
            Button {
                Task {
                    guard await PremiumFeatureGate.ensureExportAccess() else {
                        showPremiumExportAlert = true
                        return
                    }
                    await exportPDF()
                }
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .foregroundStyle(Color("AccentOrange"))
            }
            Button {
                toggleFavorite()
            } label: {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .foregroundStyle(Color("AccentOrange"))
            }
            Button { onDismiss?() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var locationMeta: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text(village.name)
                    .font(.title2.bold())
                    .foregroundStyle(Color("TextPrimary"))
                settlementLine
            }
            Spacer(minLength: 8)
            LokusBrandView(style: .compact)
        }
    }

    @ViewBuilder
    private func sectionCard<Content: View>(title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            DetailSectionHeader(title: title, icon: icon)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color("AccentOrange").opacity(0.18), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var settlementLine: some View {
        if let settlement {
            HStack(spacing: 6) {
                Image(systemName: settlement.isNeighborhood ? "building.2" : "tree")
                Text("\(settlement.districtName), \(settlement.provinceName)")
                    .font(.caption)
                if let pop = settlement.officialPopulation {
                    Text("· \(pop.formatted()) kişi")
                        .font(.caption2)
                }
                Spacer()
                Text(settlement.dataSource.rawValue)
                    .font(.caption2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color("AccentOrange").opacity(0.15), in: Capsule())
            }
            .foregroundStyle(.secondary)
        }
    }

    private func toggleFavorite() {
        guard let settlement else { return }
        if isFavorite { return }
        favorites.add(from: settlement, coordinate: coordinate)
        withAnimation { savedToast = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation { savedToast = false }
        }
    }

    private func exportPDF() async {
        do {
            let url = try await RegionReportGenerator().generateDetailReport(
                village: village,
                settlement: settlement,
                coordinate: coordinate,
                priceEstimate: resolvedPriceEstimate,
                lokusScore: resolvedLokusScore,
                environmentProfile: environmentProfile,
                nearestFault: nearestFault,
                faultAnalysis: faultAnalysis
            )
            await Task.yield()
            ActivitySharePresenter.present(items: [url])
        } catch {
            // Paylaşım sessizce başarısız olabilir; sheet zaten açık.
        }
    }
}

/// Fiyat kartı bileşeni.
struct PriceCard: View {
    let label: String
    let value: Double
    let suffix: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Color("TextSecondary"))
            NumberTickerView(targetValue: value, prefix: "", suffix: " \(suffix)", duration: 1.2)
                .font(.title3.bold())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// İmar bilgisi satırı — TAKS/KAKS açılımlarıyla.
struct ZoningInfoRow: View {
    let zoning: ZoningInfo
    var showDisclaimer = false
    var embedded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !embedded {
                HStack {
                    Text("İmar Durumu")
                        .font(.subheadline.bold())
                    Spacer()
                    if showDisclaimer {
                        Text("Tahmini")
                            .font(.caption2)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color("WarningAmber").opacity(0.2), in: Capsule())
                            .foregroundStyle(Color("WarningAmber"))
                    }
                }
            } else if showDisclaimer {
                HStack {
                    Spacer()
                    Text("Tahmini")
                        .font(.caption2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color("WarningAmber").opacity(0.2), in: Capsule())
                        .foregroundStyle(Color("WarningAmber"))
                }
            }

            HStack(spacing: 8) {
                Image(systemName: zoning.statusIcon)
                    .foregroundStyle(zoning.statusColor)
                Text(zoning.status.rawValue)
                    .font(.subheadline.bold())
                Spacer()
                Text(zoning.maxFloors)
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(zoning.statusColor.opacity(0.15), in: Capsule())
            }

            HStack(alignment: .top, spacing: 16) {
                zoningMetric(
                    abbreviation: "TAKS",
                    fullName: ZoningInfo.taksFullName,
                    value: zoning.taks
                )
                zoningMetric(
                    abbreviation: "KAKS",
                    fullName: ZoningInfo.kaksFullName,
                    value: zoning.kaks
                )
            }

            if showDisclaimer {
                Text("Parsel bazlı imar için belediyeden çap veya e-Plan sorgulayın.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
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

    private func zoningMetric(abbreviation: String, fullName: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(abbreviation) \(value, format: .number.precision(.fractionLength(2)))")
                .font(.footnote.bold())
            Text(fullName)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Altyapı grid satırı (geriye dönük).
struct InfrastructureRow: View {
    let infra: Infrastructure

    var body: some View {
        InfrastructureDetailGrid(infra: infra)
    }
}

struct InfraIcon: View {
    let name: String
    let active: Bool
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: name)
                .foregroundStyle(active ? Color("SuccessGreen") : Color("TextSecondary").opacity(0.4))
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
