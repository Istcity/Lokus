// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Geo backend analiz sonucu bottom sheet.
struct LocationAnalysisSheet: View {
    let data: LocationAnalysisResult
    var settlement: ResolvedSettlement?
    var coordinate: CLLocationCoordinate2D?
    var environmentProfile: RegionEnvironmentProfile?
    var village: Village?
    var nearestFault: (fault: FaultLine, distanceKm: Double)?
    var faultAnalysis: FaultProximityReport?
    var tkgmLookup: TKGMParcelResult?
    var onDismiss: (() -> Void)?
    var onZoningUpdated: (() -> Void)?
    var onRefresh: (() async -> Void)?
    var showCachedBanner: Bool = false

    @ObservedObject private var favorites = FavoritesStore.shared
    @State private var syncToast: String?
    @State private var showARPreview = false
    @State private var showPremiumExportAlert = false

    private var resolvedPriceEstimate: PriceEstimate? {
        guard let settlement, let coordinate,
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
        let infra = village?.infrastructure ?? data.infrastructure.asInfrastructure
        return LokusScoreService.compute(
            priceEstimate: resolvedPriceEstimate,
            verification: environmentProfile?.verification,
            infrastructure: infra,
            nearestFaultKm: nearestFault?.distanceKm,
            geographic: environmentProfile?.geographicProximity,
            terrainFeatures: environmentProfile?.terrainProximityFeatures ?? []
        )
    }

    var body: some View {
        LokusVerticalScroll {
            VStack(alignment: .leading, spacing: 16) {
                header

                if showCachedBanner || data.cached == true {
                    Label("Önbellek verisi gösteriliyor", systemImage: "clock.arrow.circlepath")
                        .font(.caption)
                        .foregroundStyle(Color("WarningAmber"))
                }

                if let coordinate {
                    GeoSectionCard(title: "Resmi Parsel Sorgu", icon: "building.columns") {
                        OfficialQueryActionsView(
                            coordinate: coordinate,
                            settlement: settlement,
                            geoResult: data,
                            tkgmLookup: tkgmLookup,
                            showZoning: true,
                            showInfrastructure: false
                        )
                    }

                    if let estimate = resolvedPriceEstimate {
                        GeoSectionCard(title: "Piyasa Karşılaştırma", icon: "storefront") {
                            MarketplaceCompareCard(
                                coordinate: coordinate,
                                settlement: settlement,
                                priceEstimate: estimate
                            )
                        }
                    }
                }

                GeoSectionCard(title: "Lokus Skoru", icon: "star.circle.fill") {
                    LokusScoreCard(score: resolvedLokusScore)
                }

                if let zoning = data.zoning {
                    GeoSectionCard(title: "İmar Durumu", icon: "building.2") {
                        GeoZoningDetailView(zoning: zoning)
                    }
                } else if let village {
                    GeoSectionCard(title: "İmar Durumu", icon: "building.2") {
                        ZoningInfoRow(zoning: village.zoning, showDisclaimer: true, embedded: true)
                    }
                }

                GeoSectionCard(title: "Altyapı", icon: "bolt.fill") {
                    if let village {
                        InfrastructureDetailGrid(infra: village.infrastructure)
                    } else {
                        InfrastructureGrid(infra: data.infrastructure)
                    }
                }

                GeoSectionCard(title: "Çevre Hizmetleri", icon: "mappin.and.ellipse") {
                    POIListView(pois: environmentServicesPOI(from: data.poi))
                }

                InlineAdBanner()

                if let environmentProfile {
                    GeoSectionCard(title: "Coğrafi Yakınlık", icon: "map.fill") {
                        if let geo = environmentProfile.geographicProximity {
                            GeographicProximityCard(report: geo)
                        } else {
                            Text("Coğrafi referans verisi yüklenemedi.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    GeoSectionCard(title: "Satın Alma Faktörleri", icon: "lightbulb.fill") {
                        PurchaseDecisionInsightsCard(factors: environmentProfile.purchaseDecisionFactors)
                    }

                    GeoSectionCard(title: "İklim ve Çevre", icon: "leaf.fill") {
                        ClimateEnvironmentCard(profile: environmentProfile)
                    }

                    GeoSectionCard(title: "Arazi Yapısı", icon: "mountain.2.fill") {
                        TerrainStructureCard(profile: environmentProfile)
                    }
                }

                if let nearestFault {
                    GeoSectionCard(title: "Deprem Riski", icon: "waveform.path.ecg") {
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

                if let estimate = resolvedPriceEstimate {
                    GeoSectionCard(title: "Fiyat Analizi", icon: "banknote.fill") {
                        PriceReferenceCard(estimate: estimate, showCalibrationHint: true, embedded: true)
                    }

                    if let valuation = parcelValuation(estimate: estimate) {
                        GeoSectionCard(title: "Parsel Değerlemesi", icon: "square.grid.3x3") {
                            ParcelPricingCard(valuation: valuation)
                        }
                    }

                    if let plate = settlement?.provincePlate, plate > 0 {
                        GeoSectionCard(title: "Fiyat Zaman Serisi", icon: "chart.xyaxis.line") {
                            TCMBPriceChart(
                                plate: plate,
                                districtMultiplier: districtMultiplier,
                                title: "TCMB Endeks"
                            )
                        }
                    }
                }

                feasibilityTransferButton

                if let estimate = resolvedPriceEstimate,
                   let valuation = parcelValuation(estimate: estimate) {
                    Button {
                        showARPreview = true
                    } label: {
                        Label("AR Parsel Önizleme", systemImage: "arkit")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()
        }
        .onAppear {
            recordAnalysisContext()
        }
        .refreshable {
            await onRefresh?()
            withAnimation {
                syncToast = "Konum verileri yenilendi"
            }
            try? await Task.sleep(for: .seconds(2))
            withAnimation { syncToast = nil }
        }
        .overlay(alignment: .top) {
            if let syncToast {
                SyncFeedbackBanner(message: syncToast)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .alert("Premium gerekli", isPresented: $showPremiumExportAlert) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(PremiumFeatureGate.exportDenialMessage)
        }
        .sheet(isPresented: $showARPreview) {
            if let estimate = resolvedPriceEstimate,
               let valuation = parcelValuation(estimate: estimate) {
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
        let zoning = village?.zoning ?? ZoningInfo(
            taks: data.zoning?.taks ?? 0.3,
            kaks: data.zoning?.kaks ?? 1.0,
            maxFloors: data.zoning?.maxKat ?? "3",
            status: .residential
        )
        let label: String? = {
            if let tkgm = tkgmLookup { return "Ada \(tkgm.adaNo) / Parsel \(tkgm.parselNo)" }
            if let ada = data.parcel?.ada, let parsel = data.parcel?.parsel {
                return "Ada \(ada) / Parsel \(parsel)"
            }
            return nil
        }()
        return ParcelPricingService.valuation(
            tkgm: tkgmLookup,
            geoParcel: data.parcel,
            zoning: zoning,
            priceEstimate: estimate,
            parcelLabel: label
        )
    }

    @ViewBuilder
    private var feasibilityTransferButton: some View {
        if tkgmLookup != nil || data.parcel != nil, let village, let coordinate {
            Button {
                FeasibilityContextStore.transferToFeasibility(
                    coordinate: coordinate,
                    village: village,
                    settlement: settlement,
                    tkgm: tkgmLookup,
                    geoParcel: data.parcel,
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

    private var header: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(settlement?.settlementName ?? data.parcel?.mahalle ?? "Konum Analizi")
                    .font(.title3.bold())
                if let settlement {
                    Text("\(settlement.districtName), \(settlement.provinceName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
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
            Button { onDismiss?() } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func recordAnalysisContext() {
        let label: String? = {
            if let settlement {
                return "\(settlement.settlementName), \(settlement.districtName)"
            }
            if let mahalle = data.parcel?.mahalle {
                return mahalle
            }
            return nil
        }()
        AnalysisContextStore.record(
            verification: environmentProfile?.verification,
            locationLabel: label,
            dataSources: data.dataSources
        )
    }

    private func environmentServicesPOI(from poi: GeoPOIData) -> GeoPOIData {
        PublicFacilityProximityAnalyzer.mergedPOI(
            existing: poi,
            report: environmentProfile?.publicFacilities
        )
    }

    private func exportPDF() async {
        guard let village else { return }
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
        } catch {}
    }
}

struct GeoSectionCard<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            DetailSectionHeader(title: title, icon: icon)
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color("AccentOrange").opacity(0.18), lineWidth: 1)
        )
    }
}

struct GeoZoningDetailView: View {
    let zoning: GeoZoningInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let level = zoning.confidenceLevel, level == .low {
                ConfidenceBadge(level: level)
            }
            if let note = zoning.planNotu {
                Text(note)
                    .font(.footnote)
            }
            HStack {
                if let taks = zoning.taks {
                    VStack(alignment: .leading) {
                        Text("TAKS \(taks, format: .number.precision(.fractionLength(2)))")
                            .font(.footnote.bold())
                        Text(ZoningInfo.taksFullName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                if let kaks = zoning.kaks {
                    VStack(alignment: .leading) {
                        Text("KAKS \(kaks, format: .number.precision(.fractionLength(2)))")
                            .font(.footnote.bold())
                        Text(ZoningInfo.kaksFullName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if let tur = zoning.yapilasmaTuru {
                Text("Tür: \(tur)")
                    .font(.caption)
            }
            if let kat = zoning.maxKat {
                Text(kat)
                    .font(.caption.bold())
            }
        }
    }
}

struct GeoParcelDetailView: View {
    let parcel: GeoParcelInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let level = parcel.confidenceLevel, level == .low {
                ConfidenceBadge(level: level)
            }
            if let ada = parcel.ada, let parsel = parcel.parsel {
                Text("Ada / Parsel: \(ada) / \(parsel)")
                    .font(.footnote.bold())
            }
            if let area = parcel.yuzolcum {
                Text("Yüzölçümü: \(area.formatted()) m²")
                    .font(.footnote)
            }
            if let ozet = parcel.malikOzet {
                Text(ozet)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct TKGMParcelDetailView: View {
    let result: TKGMParcelResult

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(result.ilAd) / \(result.ilceAd) · \(result.mahalleAd)")
                .font(.footnote)
            Text("Ada / Parsel: \(result.adaParselLabel)")
                .font(.footnote.bold())
            if let alan = result.alan {
                Text("Alan: \(alan) m²")
                    .font(.footnote)
            }
            if let nitelik = result.nitelik {
                Text(nitelik)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("Kaynak: TKGM MEGSİS (koordinat sorgusu)")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}

struct ConfidenceBadge: View {
    let level: GeoConfidenceLevel

    var body: some View {
        Text(level.label)
            .font(.caption2.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color("WarningAmber").opacity(0.2), in: Capsule())
            .foregroundStyle(Color("WarningAmber"))
    }
}

import CoreLocation
