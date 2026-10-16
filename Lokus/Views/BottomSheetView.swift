// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import SwiftUI
import UIKit

/// Köy bilgilerini cam efektli alt panelde gösterir.
struct BottomSheetView: View {
    let village: Village
    let coordinate: CLLocationCoordinate2D
    var category: PropertyCategory = .land
    var settlement: ResolvedSettlement?
    var priceEstimate: PriceEstimate?
    var lokusScore: LokusScore?
    var nearestFault: (fault: FaultLine, distanceKm: Double)?
    var faultAnalysis: FaultProximityReport?
    var environmentProfile: RegionEnvironmentProfile?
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
    @State private var savedToast = false
    @State private var syncToast: String?
    @State private var actionToast: String?
    @State private var showARPreview = false
    @State private var showPremiumExportAlert = false
    @State private var isWatchingAd = false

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
            isSettlementNeighborhood: settlement.isNeighborhood,
            settlementApiId: settlement.settlementApiId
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
            zoning: village.zoning,
            geoZoning: nil,
            priceEstimate: resolvedPriceEstimate,
            housePricePerM2: village.housePricePerM2
        )
    }

    var body: some View {
        LokusVerticalScroll {
            VStack(alignment: .leading, spacing: 14) {
                headerRow
                locationMeta

                if showCachedBanner {
                    Label("Önbellek / çevrimdışı veri gösteriliyor", systemImage: "clock.arrow.circlepath")
                        .font(.caption)
                        .foregroundStyle(Color("WarningAmber"))
                        .accessibilityIdentifier("explore.cachedBanner")
                }

                // MARK: - Kategoriye Özel Dinamik Kart (Arsa/İmar Radarı vs. Konut/Getiri)
                if category == .land {
                    let landProperty = PropertyMapper.makeLandProperty(
                        coordinate: coordinate,
                        locationName: settlement?.settlementName ?? village.name,
                        geo: nil,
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
                        locationName: settlement?.settlementName ?? village.name,
                        village: village,
                        priceEstimate: resolvedPriceEstimate
                    )
                    ResidentialDetailSectionView(
                        property: resProperty,
                        onTransferToFeasibility: {
                            FeasibilityContextStore.transferToFeasibility(
                                coordinate: coordinate,
                                village: village,
                                settlement: settlement,
                                tkgm: tkgmLookup,
                                geoParcel: nil,
                                priceEstimate: resolvedPriceEstimate,
                                residentialProperty: resProperty
                            )
                            onDismiss?()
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
                    geo: nil,
                    priceEstimate: resolvedPriceEstimate
                )
                EnvironmentalDisasterCardGroupView(groupA: resolvedHousing.groupA)
                LivabilityTransitCardGroupView(groupB: resolvedHousing.groupB)
                LegalStructuralCardGroupView(groupC: resolvedHousing.groupC)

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

                sectionCard(title: "İmar Durumu & Parsel Alanı", icon: "building.2") {
                    let dsi = dsiWaterReport ?? DSIWaterBasinService.analyze(at: coordinate)
                    ZoningInfoRow(
                        zoning: village.zoning,
                        parcelArea: PropertyMapper.parseArea(tkgmLookup?.alan),
                        dsiReport: dsi,
                        showDisclaimer: true,
                        embedded: true
                    )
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

                // MARK: - Deprem ve Doğal Afet Riski (Fay Hattı + DSİ Su Havzası & Taşkın)
                if let nearestFault {
                    sectionCard(title: "Deprem ve Doğal Afet Riski", icon: "waveform.path.ecg") {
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

                            let resolvedDSIReport = dsiWaterReport ?? DSIWaterBasinService.analyze(at: coordinate)
                            DSIWaterBasinCardView(report: resolvedDSIReport)
                        }
                    }
                } else {
                    sectionCard(title: "Deprem ve Doğal Afet Riski", icon: "waveform.path.ecg") {
                        let resolvedDSIReport = dsiWaterReport ?? DSIWaterBasinService.analyze(at: coordinate)
                        DSIWaterBasinCardView(report: resolvedDSIReport)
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

                // MARK: - Yatırım Risk Özeti (Sayfanın En Altında)
                sectionCard(title: "Yatırım risk özeti", icon: "exclamationmark.shield") {
                    InvestmentRiskSummaryCard(summary: investmentRiskSummary)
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
            } else if let actionToast {
                Text(actionToast)
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color("AccentOrange").opacity(0.92), in: Capsule())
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
            // Sıra: Karşılaştır → Link → PDF → Favori → Çıkış
            Button {
                addToCompare()
            } label: {
                Image(systemName: isInCompare ? "arrow.left.arrow.right.circle.fill" : "arrow.left.arrow.right")
                    .foregroundStyle(Color("AccentOrange"))
            }
            .opacity(!isInCompare && compareStore.isFull ? 0.4 : 1)
            .accessibilityIdentifier("explore.addCompare")
            .accessibilityLabel(compareAccessibilityLabel)
            Button {
                shareLocationLink()
            } label: {
                Image(systemName: "link")
                    .foregroundStyle(Color("AccentOrange"))
            }
            .accessibilityIdentifier("explore.shareLink")
            .accessibilityLabel("Konum linkini paylaş")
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
            Button {
                toggleFavorite()
            } label: {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .foregroundStyle(Color("AccentOrange"))
            }
            .accessibilityIdentifier("explore.favorite")
            Button { onDismiss?() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func shareLocationLink() {
        let url = DeepLinkHandler.shareURL(for: coordinate)
        let name = village.name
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
                Text("\(settlement.districtName) / \(settlement.provinceName)")
                    .font(.caption)
                    .accessibilityIdentifier("explore.settlement.region")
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

    private var isInCompare: Bool {
        if let settlement, compareStore.contains(name: settlement.settlementName, district: settlement.districtName) {
            return true
        }
        return compareStore.contains(name: village.name, district: settlement?.districtName ?? "")
    }

    private var compareAccessibilityLabel: String {
        if isInCompare {
            return "Karşılaştırmada (\(compareStore.count)/\(CompareSelectionStore.maxCount))"
        }
        return "Karşılaştırmaya ekle (\(compareStore.count)/\(CompareSelectionStore.maxCount))"
    }

    private func addToCompare() {
        if isInCompare {
            withAnimation { actionToast = "Zaten karşılaştırmada" }
        } else if compareStore.isFull {
            withAnimation { actionToast = "En fazla \(CompareSelectionStore.maxCount) bölge" }
        } else if let settlement {
            if compareStore.add(from: settlement, coordinate: coordinate) {
                withAnimation { actionToast = "Karşılaştırmaya eklendi" }
            } else {
                withAnimation { actionToast = "En fazla \(CompareSelectionStore.maxCount) bölge" }
            }
        } else {
            let saved = SavedLocation(
                name: village.name,
                coordinate: coordinate,
                provinceName: "",
                districtName: "",
                village: village
            )
            if compareStore.add(saved) {
                withAnimation { actionToast = "Karşılaştırmaya eklendi" }
            } else {
                withAnimation { actionToast = "En fazla \(CompareSelectionStore.maxCount) bölge" }
            }
        }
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
            let resProperty = PropertyMapper.makeResidentialProperty(
                coordinate: coordinate,
                locationName: settlement?.settlementName ?? village.name,
                village: village,
                priceEstimate: resolvedPriceEstimate
            )
            let landProp = PropertyMapper.makeLandProperty(
                coordinate: coordinate,
                locationName: settlement?.settlementName ?? village.name,
                geo: nil,
                village: village,
                settlement: settlement,
                tkgm: tkgmLookup,
                priceEstimate: resolvedPriceEstimate,
                parcelBoundary: nil
            )
            let resolvedHousing = housingFactorsReport ?? HousingIntelligenceEngine.analyze(
                coordinate: coordinate,
                settlement: settlement,
                village: village,
                geo: nil,
                priceEstimate: resolvedPriceEstimate
            )
            let resolvedDSI = dsiWaterReport ?? DSIWaterBasinService.analyze(at: coordinate)
            let resolvedHV = highVoltageProximity ?? HighVoltageProximityAnalyzer.analyze(at: coordinate)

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
    var parcelArea: Double? = nil
    var dsiReport: DSIWaterBasinReport? = nil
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

            if let area = parcelArea, area > 0 {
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
                        Text("Taban Oturumu (TAKS \(String(format: "%.2f", zoning.taks)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("≈ \(Int(area * zoning.taks).formatted()) m²")
                            .font(.caption.bold())
                            .foregroundStyle(Color("AccentOrange"))
                    }
                    HStack {
                        Text("Toplam İnşaat Alanı (Emsal/KAKS \(String(format: "%.2f", zoning.kaks)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("≈ \(Int(area * zoning.kaks).formatted()) m²")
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
