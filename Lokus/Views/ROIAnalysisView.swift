// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Charts
import SwiftUI

/// Gayrimenkul fizibilite analizi ekranı.
struct ROIAnalysisView: View {
    var preloadedVillage: Village?

    @StateObject private var viewModel = ROIViewModel()
    @ObservedObject private var router = AppRouter.shared
    @State private var showDistrictPicker = false
    @State private var sharePayload: SharePayload?
    @State private var showPremiumExportAlert = false
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case salePrice, constructionCost, monthlyRent, growthRate
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                regionHeader
                marketReferenceCard
                InlineAdBanner()

                priceTimeSeriesSection
                costSourcePicker

                inputSection

                if let result = viewModel.result {
                    metricsSection(result: result)
                    projectionChart(result: result)

                    mortgageSection()
                    detailSection(result: result)

                    Button {
                        Task {
                            guard await PremiumFeatureGate.ensureExportAccess() else {
                                showPremiumExportAlert = true
                                return
                            }
                            exportPDF(result: result)
                        }
                    } label: {
                        Label("PDF Raporu Paylaş", systemImage: "doc.richtext")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color("AccentOrange"))
                }

                SantiyeAsistCard(
                    costs: viewModel.santiyeAsistCosts,
                    isSelected: viewModel.costSource == .santiyeAsist,
                    onRefresh: {
                        viewModel.refreshSantiyeAsistStatus()
                        if viewModel.isSantiyeAsistAvailable {
                            viewModel.applyCostSource(.santiyeAsist)
                        }
                    },
                    onSelect: {
                        viewModel.applyCostSource(.santiyeAsist)
                    }
                )
            }
            .padding()
        }
        .lokusInteractiveKeyboardDismiss()
        .lokusKeyboardDoneToolbar()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.configure(with: preloadedVillage)
        }
        .onChange(of: router.selectedTab) { _, tab in
            if tab == .roi {
                Task { await viewModel.consumeHandoffIfAvailable() }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                viewModel.refreshSantiyeAsistStatus()
            }
        }
        .sheet(isPresented: $showDistrictPicker) {
            DistrictPickerSheet { province, district in
                viewModel.loadVillage(province: province, district: district)
            }
        }
        .sheet(item: $sharePayload) { payload in
            ShareSheet(items: [payload.url])
        }
        .alert("Premium veya reklam", isPresented: $showPremiumExportAlert) {
            Button("Tamam", role: .cancel) {}
            Button("Reklam İzle") {
                Task {
                    if await PremiumFeatureGate.unlockExportWithRewardedAd(),
                       let result = viewModel.result {
                        exportPDF(result: result)
                    }
                }
            }
        } message: {
            Text(PremiumFeatureGate.exportDenialMessage)
        }
    }

    private var regionHeader: some View {
        GlassCardView {
            VStack(alignment: .leading, spacing: 10) {
                if let village = viewModel.village {
                    Text(village.name)
                        .font(.title2.bold())
                    Text("Çok noktalı ortalama fiyat tahmini")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ZoningInfoRow(zoning: village.zoning, showDisclaimer: false)
                } else {
                    Text("Bölge seçilmedi")
                        .font(.headline)
                }

                HStack {
                    Button {
                        showDistrictPicker = true
                    } label: {
                        Label("İl / İlçe Seç", systemImage: "map")
                    }
                    .buttonStyle(.bordered)

                    if let cached = LastAnalysisCache.load() {
                        Button {
                            Task {
                                await viewModel.loadVillageFromCoordinate(cached.coordinate)
                            }
                        } label: {
                            Label("Keşfet Konumu (\(cached.settlementName))", systemImage: "location.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color("AccentOrange"))
                    }
                }
            }
        }
    }

    private var marketReferenceCard: some View {
        GlassCardView {
            VStack(alignment: .leading, spacing: 10) {
                InfoTitle(
                    title: "Lokus Piyasa Ortalaması",
                    info: "Seçili bölge için TCMB, rayiç ve yerleşim referanslarından türetilen ortalama konut/arsa/inşaat m² fiyatlarıdır. Resmi ekspertiz veya satış vaadi değildir."
                )

                lockedRow("Konut m²", value: viewModel.marketHousePricePerM2)
                lockedRow("Arsa m²", value: viewModel.marketLandPricePerM2)
                lockedRow("İnşaat m²", value: viewModel.marketConstructionCostPerM2)

                if let estimate = viewModel.priceEstimate {
                    PriceReferenceCard(estimate: estimate, showCalibrationHint: true)
                }

                Text("Bu değerler bölge verisinden hesaplanır; manuel giriş bunları değiştirmez.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var priceTimeSeriesSection: some View {
        if let plate = viewModel.activeProvincePlate, plate > 0 {
            GlassCardView {
                TCMBPriceChart(
                    plate: plate,
                    districtMultiplier: viewModel.activeDistrictMultiplier,
                    title: "TCMB Fiyat Zaman Serisi"
                )
            }
        }
    }

    private func mortgageSection() -> some View {
        MortgageCalculatorCard(monthlyRent: viewModel.monthlyRent)
    }

    private func lockedRow(_ title: String, value: Double) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text("\(Int(value).formatted()) ₺/m²")
                .font(.subheadline.bold())
        }
    }

    private var costSourcePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            InfoTitle(
                title: "Maliyet Kaynağı",
                info: "Fizibilitede inşaat/satış birim maliyetinin nereden alınacağını seçersiniz. Şantiye Asist gerçek saha maliyetlerini; Piyasa Ort. Lokus tahminini; Manuel Giriş kendi senaryonuzu kullanır."
            )
            Picker("Maliyet Kaynağı", selection: $viewModel.costSource) {
                ForEach(CostSource.allCases) { source in
                    Text(source.displayName).tag(source)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: viewModel.costSource) { _, newValue in
                focusedField = nil
                KeyboardDismiss.resign()
                viewModel.applyCostSource(newValue)
            }

            Text(viewModel.costSource.shortInfo)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if viewModel.costSource == .marketAvg {
                Text("Piyasa Ort. seçili — satış fiyatı kilitli.")
                    .font(.caption2)
                    .foregroundStyle(Color("SuccessGreen"))
            }
        }
    }

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            InfoTitle(
                title: "Proje Parametreleri",
                info: "Arsa alanı, satış ve inşaat birim maliyetleri ile kira varsayımları. Değiştirdikçe ROI ve projeksiyon güncellenir."
            )
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Arsa Alanı")
                    Spacer()
                    Text("\(Int(viewModel.landAreaM2)) m²")
                        .font(.footnote.bold())
                }
                Slider(value: $viewModel.landAreaM2, in: 100...5_000, step: 50)
                    .tint(Color("AccentOrange"))
                    .onChange(of: viewModel.landAreaM2) { _, _ in
                        viewModel.estimateMonthlyRent(force: viewModel.rentUsesAutoEstimate)
                        viewModel.calculate()
                    }
                HStack {
                    ForEach([250, 500, 1_000, 2_000], id: \.self) { preset in
                        Button("\(preset) m²") {
                            viewModel.landAreaM2 = Double(preset)
                            viewModel.estimateMonthlyRent(force: viewModel.rentUsesAutoEstimate)
                            viewModel.calculate()
                        }
                        .font(.caption2)
                        .buttonStyle(.bordered)
                    }
                }
            }

            numericField(
                title: viewModel.salePriceIsEditable ? "Senaryo Satış (₺/m²)" : "Satış — Piyasa Ort. (₺/m²)",
                value: viewModel.salePriceIsEditable
                    ? $viewModel.scenarioSalePricePerM2
                    : .constant(viewModel.marketHousePricePerM2),
                disabled: !viewModel.salePriceIsEditable,
                field: .salePrice,
                onChange: { viewModel.userDidEditSalePrice() }
            )

            numericField(
                title: viewModel.constructionCostIsEditable ? "Senaryo İnşaat (₺/m²)" : "İnşaat — Piyasa Ort. (₺/m²)",
                value: viewModel.constructionCostIsEditable
                    ? $viewModel.scenarioConstructionCostPerM2
                    : .constant(viewModel.displayedConstructionCostPerM2),
                disabled: !viewModel.constructionCostIsEditable,
                field: .constructionCost,
                onChange: { viewModel.userDidEditConstructionCost() }
            )

            VStack(alignment: .leading, spacing: 6) {
                numericField(
                    title: "Aylık Kira (₺)",
                    value: $viewModel.monthlyRent,
                    field: .monthlyRent,
                    onChange: { viewModel.userDidEditRent() }
                )
                if viewModel.rentUsesAutoEstimate {
                    HStack {
                        Text("Piyasa ortalamasından otomatik")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Yeniden Tahmin Et") {
                            viewModel.estimateMonthlyRent(force: true)
                            viewModel.calculate()
                        }
                        .font(.caption2)
                    }
                }
            }

            numericField(
                title: "Yıllık Büyüme (%)",
                value: $viewModel.annualGrowthRate,
                field: .growthRate,
                onChange: { viewModel.calculate() }
            )
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func numericField(
        title: String,
        value: Binding<Double>,
        disabled: Bool = false,
        field: Field,
        onChange: @escaping () -> Void
    ) -> some View {
        LabeledContent(title) {
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .disabled(disabled)
                .opacity(disabled ? 0.55 : 1)
                .focused($focusedField, equals: field)
                .onChange(of: value.wrappedValue) { _, _ in onChange() }
        }
    }

    private func metricsSection(result: ROIResult) -> some View {
        let isNegative = result.profitMargin < 0 || result.grossProfit < 0
        let tint = isNegative ? Color("DangerRed") : Color("SuccessGreen")

        return VStack(alignment: .leading, spacing: 10) {
            InfoTitle(
                title: "Özet Metrikler",
                info: "Kâr marjı: tahmini satış hasılatı eksi toplam maliyete göre yüzde getiri. Başa baş fiyatı: zarar etmeden satabileceğiniz minimum m² satış fiyatı."
            )
            HStack(spacing: 16) {
            VStack(alignment: .leading) {
                Text("Kâr Marjı")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(String(format: "%.1f%%", result.profitMargin))
                    .font(.title3.bold())
                    .foregroundStyle(tint)
            }
            .accessibilityLabel("Kâr marjı yüzde \(String(format: "%.1f", result.profitMargin))")

            VStack(alignment: .leading) {
                Text("Başa Baş Fiyatı")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                NumberTickerView(
                    targetValue: result.breakEvenM2,
                    prefix: "",
                    suffix: " ₺/m²",
                    duration: 1.2
                )
            }

            if isNegative {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color("DangerRed"))
                    .accessibilityLabel("Negatif getiri uyarısı")
            }
        }
        }
        .padding(12)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
    }

    private func projectionChart(result: ROIResult) -> some View {
        GlassCardView {
            VStack(alignment: .leading, spacing: 12) {
                InfoTitle(
                    title: "5 Yıllık Değer Projeksiyonu",
                    info: "Varsayılan yıllık değer artış oranına göre mülkün tahmini gelecek değeri. Gerçek piyasa getirisi farklı olabilir."
                )
                Chart(Array(result.fiveYearProjection.enumerated()), id: \.offset) { item in
                    LineMark(
                        x: .value("Yıl", item.offset + 1),
                        y: .value("Değer", item.element)
                    )
                    .foregroundStyle(Color("AccentOrange"))
                    PointMark(
                        x: .value("Yıl", item.offset + 1),
                        y: .value("Değer", item.element)
                    )
                    .foregroundStyle(Color("AccentOrange"))
                    AreaMark(
                        x: .value("Yıl", item.offset + 1),
                        y: .value("Değer", item.element)
                    )
                    .foregroundStyle(Color("AccentOrange").opacity(0.15))
                }
                .frame(height: 180)
                .chartXAxis {
                    AxisMarks(values: .stride(by: 1)) { value in
                        AxisGridLine()
                        if let year = value.as(Int.self) {
                            AxisValueLabel("Yıl \(year)")
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .trailing) { value in
                        AxisGridLine()
                        if let amount = value.as(Double.self) {
                            AxisValueLabel {
                                Text(Self.compactCurrency(amount))
                                    .font(.caption2)
                            }
                        }
                    }
                }
            }
        }
    }

    private static func compactCurrency(_ value: Double) -> String {
        if value >= 1_000_000 {
            return String(format: "%.1f Mn ₺", value / 1_000_000)
        }
        if value >= 1_000 {
            return "\(Int((value / 1_000).rounded())) B ₺"
        }
        return "\(Int(value)) ₺"
    }

    private func detailSection(result: ROIResult) -> some View {
        Group {
            resultRow("İnşaat Edilebilir Alan", value: buildableAreaText)
            resultRow("Arsa Maliyeti", value: "\(result.totalLandCost.formatted()) ₺")
            resultRow("İnşaat Maliyeti", value: "\(result.totalConstructionCost.formatted()) ₺")
            resultRow("Toplam Maliyet", value: "\(result.totalCost.formatted()) ₺")
            resultRow("Tahmini Gelir", value: "\(result.totalRevenue.formatted()) ₺")
            resultRow("Brüt Kâr", value: "\(result.grossProfit.formatted()) ₺", highlightNegative: result.grossProfit < 0)
            resultRow("Kira Getirisi", value: String(format: "%.1f%%", result.rentalYieldPercent))
            resultRow("Geri Ödeme Süresi", value: String(format: "%.1f yıl", result.paybackYears))
        }
    }

    private var buildableAreaText: String {
        guard let village = viewModel.village else { return "0 m²" }
        let area = ROIFormulas.buildableArea(landM2: viewModel.landAreaM2, kaks: village.zoning.kaks)
        let kaksText = village.zoning.kaks.formatted(.number.precision(.fractionLength(2)))
        return "\(area.formatted(.number.precision(.fractionLength(0)))) m² (KAKS \(kaksText))"
    }

    private func resultRow(_ title: String, value: String, highlightNegative: Bool = false) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .bold()
                .foregroundStyle(highlightNegative ? Color("DangerRed") : .primary)
        }
        .font(.subheadline)
    }

    private func exportPDF(result: ROIResult) {
        guard let village = viewModel.village else { return }
        let cached = LastAnalysisCache.load()
        let pName = cached?.provinceName ?? ""
        let dName = cached?.districtName ?? ""
        let settlement = ResolvedSettlement(
            village: village,
            provinceName: pName,
            districtName: dName,
            settlementName: village.name,
            districtId: 0,
            provincePlate: 0,
            dataSource: .estimated,
            officialPopulation: nil,
            isNeighborhood: true,
            settlementApiId: nil
        )
        Task {
            do {
                let url = try await RegionReportGenerator().generateRegionReport(
                    village: village,
                    settlement: settlement.provinceName.isEmpty ? nil : settlement,
                    coordinate: cached?.coordinate,
                    roiResult: result,
                    roiInputs: (
                        landM2: viewModel.landAreaM2,
                        salePrice: viewModel.displayedSalePricePerM2,
                        constructionCost: viewModel.displayedConstructionCostPerM2
                    )
                )
                await Task.yield()
                ActivitySharePresenter.present(items: [url])
            } catch {}
        }
    }
}

#Preview {
    NavigationStack {
        ROIAnalysisView()
    }
}
