// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import SwiftUI
import UIKit

/// Geo backend analiz sonucu bottom sheet.
struct LocationAnalysisSheet: View {
    let data: LocationAnalysisResult
    var category: PropertyCategory = .land
    var settlement: ResolvedSettlement?
    var coordinate: CLLocationCoordinate2D?
    var environmentProfile: RegionEnvironmentProfile?
    var village: Village?
    /// Canlı çözüm yolundan gelen tahmin — yoksa ilçe adından yeniden hesaplanır.
    var priceEstimate: PriceEstimate?
    var nearestFault: (fault: FaultLine, distanceKm: Double)?
    var faultAnalysis: FaultProximityReport?
    var tkgmLookup: TKGMParcelResult?
    var dsiWaterReport: DSIWaterBasinReport?
    var highVoltageProximity: HighVoltageProximityReport?
    var housingFactorsReport: HousingFactorsReport?
    var onDismiss: (() -> Void)?
    var onZoningUpdated: (() -> Void)?
    var onRefresh: (() async -> Void)?
    var showCachedBanner: Bool = false

    @ObservedObject private var favorites = FavoritesStore.shared
    @ObservedObject private var compareStore = CompareSelectionStore.shared
    @State private var syncToast: String?
    @State private var showARPreview = false
    @State private var showPremiumExportAlert = false
    @State private var isWatchingAd = false
    @State private var actionToast: String?

    private var resolvedPriceEstimate: PriceEstimate? {
        if let priceEstimate { return priceEstimate }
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
            isSettlementNeighborhood: settlement.isNeighborhood,
            settlementApiId: settlement.settlementApiId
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

    private var investmentRiskSummary: InvestmentRiskSummary {
        let assessment: EarthquakeRiskAssessment? = {
            guard let nearestFault else { return nil }
            return EarthquakeRiskService.assess(
                distanceKm: nearestFault.distanceKm,
                fault: nearestFault.fault,
                faultAnalysis: faultAnalysis,
                geographic: environmentProfile?.geographicProximity,
                terrainFeatures: environmentProfile?.terrainProximityFeatures ?? []
            )
        }()
        return InvestmentRiskSummaryBuilder.build(
            nearestFaultKm: nearestFault?.distanceKm,
            faultAssessment: assessment,
            zoning: village?.zoning,
            geoZoning: data.zoning,
            priceEstimate: resolvedPriceEstimate,
            housePricePerM2: village?.housePricePerM2
        )
    }

    var body: some View {
        LokusVerticalScroll {
            VStack(alignment: .leading, spacing: 16) {
                header

                if showCachedBanner || data.cached == true {
                    Label("Önbellek / çevrimdışı veri gösteriliyor", systemImage: "clock.arrow.circlepath")
                        .font(.caption)
                        .foregroundStyle(Color("WarningAmber"))
                        .accessibilityIdentifier("explore.cachedBanner")
                }

                // MARK: - Kategoriye Özel Dinamik Kart (Arsa/İmar Radarı vs. Konut/Getiri)
                if let coordinate {
                    if category == .land {
                        let landProperty = PropertyMapper.makeLandProperty(
                            coordinate: coordinate,
                            locationName: settlement?.settlementName ?? village?.name ?? "Seçili Parsel",
                            geo: data,
                            village: village,
                            settlement: settlement,
                            tkgm: tkgmLookup,
                            priceEstimate: resolvedPriceEstimate,
                            parcelBoundary: nil
                        )
                        LandRadarSectionView(land: landProperty)
                    } else {
                        let resProperty = PropertyMapper.makeResidentialProperty(
                            coordinate: coordinate,
                            locationName: settlement?.settlementName ?? village?.name ?? "Seçili Konut",
                            village: village,
                            priceEstimate: resolvedPriceEstimate
                        )
                        ResidentialDetailSectionView(
                            property: resProperty,
                            onTransferToFeasibility: {
                                if let targetVillage = village ?? (settlement.map { s in
                                    Village(
                                        name: s.settlementName,
                                        housePricePerM2: resolvedPriceEstimate?.housePricePerM2 ?? 45000,
                                        landPricePerM2: resolvedPriceEstimate?.landPricePerM2 ?? 30000,
                                        zoning: ZoningInfo(taks: 0.3, kaks: 1.2, maxFloors: "4", status: .implementationPlan),
                                        infrastructure: Infrastructure(electricity: true, water: true, naturalGas: true, road: true, internet: true, publicTransport: true, fiber: true),
                                        notes: "Lokus yerleşim analizi"
                                    )
                                }) {
                                    FeasibilityContextStore.transferToFeasibility(
                                        coordinate: coordinate,
                                        village: targetVillage,
                                        settlement: settlement,
                                        tkgm: tkgmLookup,
                                        geoParcel: data.parcel,
                                        priceEstimate: resolvedPriceEstimate,
                                        residentialProperty: resProperty
                                    )
                                    onDismiss?()
                                }
                            }
                        )
                    }

                    // MARK: - Yüksek Gerilim Hattı Uyarısı (Yakınsa)
                    let resolvedHVReport = highVoltageProximity ?? HighVoltageProximityAnalyzer.analyze(at: coordinate)
                    if let resolvedHVReport, resolvedHVReport.distanceKm <= 1.0 {
                        HighVoltageProximityCardView(report: resolvedHVReport)
                    }

                    // MARK: - 11 Konut & Arsa Değerleme Faktörü (Kapanabilir Gruplar)
                    let resolvedHousing = housingFactorsReport ?? HousingIntelligenceEngine.analyze(
                        coordinate: coordinate,
                        settlement: settlement,
                        village: village,
                        geo: data,
                        priceEstimate: resolvedPriceEstimate
                    )
                    EnvironmentalDisasterCardGroupView(groupA: resolvedHousing.groupA)
                    LivabilityTransitCardGroupView(groupB: resolvedHousing.groupB)
                    LegalStructuralCardGroupView(groupC: resolvedHousing.groupC)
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

                let sheetParcelArea: Double? = {
                    if let yuzolcum = data.parcel?.yuzolcum, yuzolcum > 0 { return yuzolcum }
                    if let alan = PropertyMapper.parseArea(tkgmLookup?.alan), alan > 0 { return alan }
                    return nil
                }()

                let sheetDSI = dsiWaterReport ?? coordinate.map { DSIWaterBasinService.analyze(at: $0) }

                if let zoning = data.zoning {
                    GeoSectionCard(title: "İmar Durumu & Parsel Alanı", icon: "building.2") {
                        GeoZoningDetailView(zoning: zoning, parcelArea: sheetParcelArea, dsiReport: sheetDSI)
                    }
                } else if let village {
                    GeoSectionCard(title: "İmar Durumu & Parsel Alanı", icon: "building.2") {
                        ZoningInfoRow(zoning: village.zoning, parcelArea: sheetParcelArea, dsiReport: sheetDSI, showDisclaimer: true, embedded: true)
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

                // MARK: - Deprem ve Doğal Afet Riski (Fay Hattı + DSİ Su Havzası & Taşkın)
                if let nearestFault {
                    GeoSectionCard(title: "Deprem ve Doğal Afet Riski", icon: "waveform.path.ecg") {
                        VStack(alignment: .leading, spacing: 12) {
                            EarthquakeRiskCard(
                                assessment: EarthquakeRiskService.assess(
                                    distanceKm: nearestFault.distanceKm,
                                    fault: nearestFault.fault,
                                    faultAnalysis: faultAnalysis,
                                    geographic: environmentProfile?.geographicProximity,
                                    terrainFeatures: environmentProfile?.terrainProximityFeatures ?? []
                                )
                            )

                            if let coordinate {
                                let resolvedDSI = dsiWaterReport ?? DSIWaterBasinService.analyze(at: coordinate)
                                DSIWaterBasinCardView(report: resolvedDSI)
                            }
                        }
                    }
                } else if let coordinate {
                    GeoSectionCard(title: "Deprem ve Doğal Afet Riski", icon: "waveform.path.ecg") {
                        let resolvedDSI = dsiWaterReport ?? DSIWaterBasinService.analyze(at: coordinate)
                        DSIWaterBasinCardView(report: resolvedDSI)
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
                   let _ = parcelValuation(estimate: estimate) {
                    Button {
                        showARPreview = true
                    } label: {
                        Label("AR Parsel Önizleme", systemImage: "arkit")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }

                // MARK: - Yatırım Risk Özeti (Sayfanın En Altında)
                GeoSectionCard(title: "Yatırım risk özeti", icon: "exclamationmark.shield") {
                    InvestmentRiskSummaryCard(summary: investmentRiskSummary)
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
            } else if let actionToast {
                SyncFeedbackBanner(message: actionToast)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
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
                    Text("\(settlement.districtName) / \(settlement.provinceName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("explore.settlement.region")
                }
            }
            Spacer()
            // Sıra: Karşılaştır → Link → PDF → Favori → Çıkış
            if let settlement, let coordinate {
                Button {
                    addToCompare()
                } label: {
                    Image(systemName: isInCompare ? "arrow.left.arrow.right.circle.fill" : "arrow.left.arrow.right")
                        .foregroundStyle(Color("AccentOrange"))
                }
                .opacity(!isInCompare && compareStore.isFull ? 0.4 : 1)
                .accessibilityIdentifier("explore.addCompare")
                .accessibilityLabel(compareAccessibilityLabel)
            }
            if let coordinate {
                Button {
                    shareLocationLink(coordinate: coordinate)
                } label: {
                    Image(systemName: "link")
                        .foregroundStyle(Color("AccentOrange"))
                }
                .accessibilityIdentifier("explore.shareLink")
                .accessibilityLabel("Konum linkini paylaş")
            }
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
            .accessibilityIdentifier("explore.export")
            if let settlement, let coordinate {
                Button {
                    toggleFavorite(settlement: settlement, coordinate: coordinate)
                } label: {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .foregroundStyle(Color("AccentOrange"))
                }
                .accessibilityIdentifier("explore.favorite")
            }
            Button { onDismiss?() } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func shareLocationLink(coordinate: CLLocationCoordinate2D) {
        let url = DeepLinkHandler.shareURL(for: coordinate)
        let name = settlement?.settlementName ?? data.parcel?.mahalle ?? "Seçili konum"
        let regionLine = settlement.map { "\($0.districtName), \($0.provinceName)" } ?? ""
        var shareParts: [String] = []
        shareParts.append("📍 Lokus Konum Analizi: \(name) (\(regionLine))")
        if let estimate = resolvedPriceEstimate {
            shareParts.append("💰 Gösterge Konut m²: \(estimate.housePricePerM2.formatted()) ₺ | Arsa m²: \(estimate.landPricePerM2.formatted()) ₺")
        }
        let score = resolvedLokusScore
        shareParts.append("⭐ Lokus Skoru: \(score.total)/100 (\(score.grade))")
        shareParts.append("🔗 Detaylı İmar, Zemin, Deprem & Fiyat Raporunu İncele: \(url.absoluteString)")
        let blurb = shareParts.joined(separator: "\n")
        ActivitySharePresenter.present(items: [blurb, url])
        UIPasteboard.general.string = blurb
        withAnimation { actionToast = "Detaylı analiz paylaşıldı" }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation { actionToast = nil }
        }
    }

    private var isFavorite: Bool {
        guard let settlement else { return false }
        return favorites.contains(name: settlement.settlementName, district: settlement.districtName)
    }

    private var isInCompare: Bool {
        guard let settlement else { return false }
        return compareStore.contains(name: settlement.settlementName, district: settlement.districtName)
    }

    private var compareAccessibilityLabel: String {
        if isInCompare {
            return "Karşılaştırmada (\(compareStore.count)/\(CompareSelectionStore.maxCount))"
        }
        return "Karşılaştırmaya ekle (\(compareStore.count)/\(CompareSelectionStore.maxCount))"
    }

    private func addToCompare() {
        guard let settlement, let coordinate else { return }
        if isInCompare {
            withAnimation { actionToast = "Zaten karşılaştırmada" }
        } else if compareStore.isFull {
            withAnimation { actionToast = "En fazla \(CompareSelectionStore.maxCount) bölge" }
        } else if compareStore.add(from: settlement, coordinate: coordinate) {
            withAnimation { actionToast = "Karşılaştırmaya eklendi" }
        } else {
            withAnimation { actionToast = "En fazla \(CompareSelectionStore.maxCount) bölge" }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation { actionToast = nil }
        }
    }

    private func toggleFavorite(settlement: ResolvedSettlement, coordinate: CLLocationCoordinate2D) {
        if isFavorite { return }
        favorites.add(from: settlement, coordinate: coordinate)
        withAnimation { actionToast = "Favorilere eklendi" }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation { actionToast = nil }
        }
    }

    private func watchAdAndExport() async {
        isWatchingAd = true
        defer { isWatchingAd = false }
        guard await PremiumFeatureGate.unlockExportWithRewardedAd() else { return }
        await exportPDF()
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
            let resProperty = coordinate.map {
                PropertyMapper.makeResidentialProperty(
                    coordinate: $0,
                    locationName: settlement?.settlementName ?? village.name,
                    village: village,
                    priceEstimate: resolvedPriceEstimate
                )
            }
            let landProp = coordinate.map {
                PropertyMapper.makeLandProperty(
                    coordinate: $0,
                    locationName: settlement?.settlementName ?? village.name,
                    geo: data,
                    village: village,
                    settlement: settlement,
                    tkgm: tkgmLookup,
                    priceEstimate: resolvedPriceEstimate,
                    parcelBoundary: nil
                )
            }
            let resolvedHousing = housingFactorsReport ?? coordinate.map {
                HousingIntelligenceEngine.analyze(
                    coordinate: $0,
                    settlement: settlement,
                    village: village,
                    geo: data,
                    priceEstimate: resolvedPriceEstimate
                )
            }
            let resolvedDSI = dsiWaterReport ?? coordinate.map { DSIWaterBasinService.analyze(at: $0) }
            let resolvedHV: HighVoltageProximityReport? = highVoltageProximity ?? (coordinate.flatMap { HighVoltageProximityAnalyzer.analyze(at: $0) })

            let url = try await RegionReportGenerator().generateDetailReport(
                village: village,
                settlement: settlement,
                coordinate: coordinate,
                priceEstimate: resolvedPriceEstimate,
                lokusScore: resolvedLokusScore,
                environmentProfile: environmentProfile,
                nearestFault: nearestFault,
                faultAnalysis: faultAnalysis,
                housingFactors: resolvedHousing,
                dsiWaterReport: resolvedDSI,
                highVoltageProximity: resolvedHV,
                residentialProperty: resProperty,
                landProperty: landProp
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
    var parcelArea: Double? = nil
    var dsiReport: DSIWaterBasinReport? = nil

    private var isSeaConflict: Bool {
        (zoning.yapilasmaTuru?.localizedCaseInsensitiveContains("deniz") == true)
        || (zoning.planNotu?.localizedCaseInsensitiveContains("deniz") == true)
    }

    private var resolvedPlanNotu: String? {
        if isSeaConflict {
            return "1/25.000 Çevre Düzeni Planı Kapsamında — Kadastro parseli karasal alandadır. Plansız Alanlar İmar Yönetmeliği şartları (TAKS: 0.05, KAKS: 0.10, 2 Kat) geçerlidir. Resmi çap için ilgili belediyeye danışınız."
        }
        return zoning.planNotu
    }

    private var resolvedYapilasmaTuru: String? {
        if isSeaConflict {
            return "Tarım / Kırsal Alan"
        }
        return zoning.yapilasmaTuru
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let level = zoning.confidenceLevel, level == .low && !isSeaConflict {
                ConfidenceBadge(level: level)
            }
            if let note = resolvedPlanNotu {
                Text(note)
                    .font(.footnote)
            }
            HStack {
                let effectiveTaks = isSeaConflict ? (zoning.taks ?? 0.05) : zoning.taks
                if let taks = effectiveTaks {
                    VStack(alignment: .leading) {
                        Text("TAKS " + String(format: "%.2f", taks))
                            .font(.footnote.bold())
                        Text(ZoningInfo.taksFullName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                let effectiveKaks = isSeaConflict ? (zoning.kaks ?? 0.10) : zoning.kaks
                if let kaks = effectiveKaks {
                    VStack(alignment: .leading) {
                        Text("KAKS " + String(format: "%.2f", kaks))
                            .font(.footnote.bold())
                        Text(ZoningInfo.kaksFullName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if let tur = resolvedYapilasmaTuru {
                Text("Tür: " + tur)
                    .font(.caption)
            }
            let effectiveKat = isSeaConflict ? (zoning.maxKat ?? "2 Kat (Maks. 6.50m)") : zoning.maxKat
            if let kat = effectiveKat {
                Text(kat)
                    .font(.caption.bold())
            }

            if let area = parcelArea, area > 0 {
                let currentTaks = isSeaConflict ? (zoning.taks ?? 0.05) : (zoning.taks ?? 0.30)
                let currentKaks = isSeaConflict ? (zoning.kaks ?? 0.10) : (zoning.kaks ?? 1.20)
                VStack(spacing: 6) {
                    HStack {
                        Text("Parsel Yüzölçümü")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(area).formatted()) m²")
                            .font(.caption.bold())
                    }
                    HStack {
                        Text("Taban Oturumu (TAKS " + String(format: "%.2f", currentTaks) + ")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("≈ \(Int(area * currentTaks).formatted()) m²")
                            .font(.caption.bold())
                            .foregroundStyle(Color("AccentOrange"))
                    }
                    HStack {
                        Text("Toplam İnşaat Alanı (KAKS " + String(format: "%.2f", currentKaks) + ")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("≈ \(Int(area * currentKaks).formatted()) m²")
                            .font(.caption.bold())
                            .foregroundStyle(Color("SuccessGreen"))
                    }
                }
                .padding(10)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
            }

            // DSİ Su Havzası & Dere Taşkın Koruma Durumu
            if let dsi = dsiReport {
                Divider()
                    .padding(.vertical, 4)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: dsi.protectionLevel.systemImage)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(dsi.protectionLevel.color)
                        Text("DSİ Su Havzası & Dere Taşkın Koruma")
                            .font(.caption.bold())
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(dsi.protectionLevel.shortLabel)
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(dsi.protectionLevel.color.opacity(0.15), in: Capsule())
                            .foregroundStyle(dsi.protectionLevel.color)
                    }

                    Text(dsi.protectionLevel.buildingPermissionNote)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineSpacing(2)

                    HStack(spacing: 12) {
                        if let stream = dsi.nearestStreamName, let dist = dsi.distanceToStreamM {
                            HStack(spacing: 4) {
                                Image(systemName: "water.waves")
                                    .font(.system(size: 9))
                                    .foregroundStyle(dsi.isFloodRiskPresent ? .red : .cyan)
                                Text("\(stream): \(Int(dist))m")
                                    .font(.caption2.bold())
                                    .foregroundStyle(dsi.isFloodRiskPresent ? .red : .secondary)
                            }
                        }
                        if let basin = dsi.nearestBasinName, let dist = dsi.distanceToBasinKm {
                            HStack(spacing: 4) {
                                Image(systemName: "drop.fill")
                                    .font(.system(size: 9))
                                    .foregroundStyle(.cyan)
                                Text("\(basin): \(dist) km")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if dsi.isFloodRiskPresent {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption.bold())
                                .foregroundStyle(.red)
                            Text("Taşkın Riski: Dere yatağı 50m emniyet şeridi içinde yapılaşma yasaktır (2006/27 Başbakanlık Genelgesi).")
                                .font(.caption2.bold())
                                .foregroundStyle(.red)
                        }
                        .padding(6)
                        .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
                    }
                }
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
