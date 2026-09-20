// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı

import CoreLocation
import Foundation

/// Fizibilite analizi ViewModel'i.
@MainActor
final class ROIViewModel: ObservableObject {
    @Published var village: Village?
    @Published var landAreaM2: Double = 500
    @Published var annualGrowthRate: Double = 12
    @Published var costSource: CostSource = .marketAvg
    @Published var result: ROIResult?
    @Published private(set) var santiyeAsistCosts: ConstructionCosts?
    @Published private(set) var rentUsesAutoEstimate = true

    /// Lokus piyasa ortalaması — kullanıcı değiştiremez.
    @Published var priceEstimate: PriceEstimate?
    @Published private(set) var marketHousePricePerM2: Double = 0
    @Published private(set) var marketLandPricePerM2: Double = 0
    @Published private(set) var marketConstructionCostPerM2: Double = 18_500

    /// Yalnızca "Manuel Giriş" senaryosunda düzenlenebilir.
    @Published var scenarioSalePricePerM2: Double = 0
    @Published var scenarioConstructionCostPerM2: Double = 18_500
    @Published var monthlyRent: Double = 0

    private var activeProvince: ProvinceIndex?
    private var activeDistrict: DistrictIndex?

    private let appGroupManager = AppGroupManager.shared

    var isSantiyeAsistAvailable: Bool { santiyeAsistCosts != nil }
    var constructionCostIsEditable: Bool { costSource == .manual }
    var salePriceIsEditable: Bool { costSource == .manual }
    var activeProvincePlate: Int? { activeProvince?.plateNumber }
    var activeDistrictMultiplier: Double {
        guard let province = activeProvince, let district = activeDistrict else { return 1.0 }
        return DistrictPricePremium.multiplier(district: district, province: province)
    }

    var displayedConstructionCostPerM2: Double {
        switch costSource {
        case .marketAvg: marketConstructionCostPerM2
        case .manual: scenarioConstructionCostPerM2
        case .santiyeAsist:
            santiyeAsistCosts?.derivedBuildingCostPerM2 ?? marketConstructionCostPerM2
        }
    }

    var displayedSalePricePerM2: Double {
        costSource == .manual ? scenarioSalePricePerM2 : marketHousePricePerM2
    }

    /// Önceden yüklenmiş köy ile başlatır; varsa keşfet aktarımını tüketir.
    func configure(with preloadedVillage: Village?) async {
        if let handoff = FeasibilityContextStore.consume() {
            await configureFromHandoff(handoff)
            return
        }

        refreshSantiyeAsistStatus()

        if let preloadedVillage {
            village = preloadedVillage
            applyMarketSnapshot(from: preloadedVillage)
            estimateMonthlyRent(force: true)
        } else if let location = LocationViewModel.shared.selectedCoordinate {
            await loadVillageFromCoordinate(location)
        } else {
            await loadDefaultVillage()
        }

        if santiyeAsistCosts != nil, costSource != .manual {
            costSource = .santiyeAsist
        }

        applyCostSource(costSource)
        calculate()
    }

    /// Keşfet → Fizibilite aktarım paketini uygular.
    func configureFromHandoff(_ handoff: FeasibilityHandoff) async {
        refreshSantiyeAsistStatus()
        village = handoff.village
        if let area = handoff.landAreaM2, area > 0 {
            landAreaM2 = area
        }

        if handoff.provincePlate > 0,
           let index = try? AdministrativeDataStore.shared.loadIndex(),
           let province = index.provinces.first(where: { $0.plateNumber == handoff.provincePlate }),
           let district = province.districts.first(where: { $0.apiId == handoff.districtId }) {
            activeProvince = province
            activeDistrict = district
            if let estimate = handoff.priceEstimate {
                marketHousePricePerM2 = estimate.housePricePerM2
                marketLandPricePerM2 = estimate.landPricePerM2
                marketConstructionCostPerM2 = PriceCalibrationStore.marketConstructionCostPerM2(
                    province: province,
                    district: district
                )
                priceEstimate = estimate
            } else {
                applyMarketSnapshot(from: handoff.village, province: province, district: district)
            }
        } else if let estimate = handoff.priceEstimate {
            marketHousePricePerM2 = estimate.housePricePerM2
            marketLandPricePerM2 = estimate.landPricePerM2
            priceEstimate = estimate
        } else {
            applyMarketSnapshot(from: handoff.village)
        }

        if let rent = handoff.monthlyRent, rent > 0 {
            monthlyRent = rent
            rentUsesAutoEstimate = false
        } else {
            estimateMonthlyRent(force: true)
        }

        if santiyeAsistCosts != nil, costSource != .manual {
            costSource = .santiyeAsist
        }

        applyCostSource(costSource)
        calculate()
    }

    /// Sekme değişiminde bekleyen aktarım varsa uygular.
    func consumeHandoffIfAvailable() async {
        guard let handoff = FeasibilityContextStore.consume() else { return }
        await configureFromHandoff(handoff)
    }

    /// Şantiye Asist verisini yeniden okur.
    func refreshSantiyeAsistStatus() {
        santiyeAsistCosts = appGroupManager.loadConstructionCosts()
    }

    /// Maliyet kaynağına göre hesaplama modunu günceller.
    func applyCostSource(_ source: CostSource) {
        if costSource == .manual, source != .manual {
            scenarioConstructionCostPerM2 = scenarioConstructionCostPerM2
        }

        costSource = source

        if source != .manual, marketHousePricePerM2 > 0 {
            scenarioSalePricePerM2 = marketHousePricePerM2
        }

        calculate()
    }

    /// Manuel inşaat maliyeti güncellendiğinde.
    func userDidEditConstructionCost() {
        guard costSource == .manual else { return }
        calculate()
    }

    /// Manuel satış fiyatı güncellendiğinde.
    func userDidEditSalePrice() {
        guard costSource == .manual else { return }
        calculate()
    }

    /// Kira tahminini yeniden hesaplar.
    func estimateMonthlyRent(force: Bool = false) {
        guard force || rentUsesAutoEstimate else { return }
        guard let village else { return }
        let grossArea = ROIFormulas.buildableArea(landM2: landAreaM2, kaks: village.zoning.kaks)
        monthlyRent = grossArea * marketHousePricePerM2 * 0.004
        rentUsesAutoEstimate = true
    }

    /// Kullanıcı kira girdisini manuel değiştirdiğinde çağrılır.
    func userDidEditRent() {
        rentUsesAutoEstimate = false
        calculate()
    }

    /// Girdi değişikliklerinde fizibilite hesaplar.
    func calculate() {
        guard let village else {
            result = nil
            return
        }

        if rentUsesAutoEstimate {
            estimateMonthlyRent(force: true)
        }

        let grossArea = ROIFormulas.buildableArea(landM2: landAreaM2, kaks: village.zoning.kaks)
        let input = ROIInput(
            landAreaM2: landAreaM2,
            landPricePerM2: marketLandPricePerM2,
            constructionCostPerM2: displayedConstructionCostPerM2,
            grossFloorArea: grossArea,
            salePricePerM2: displayedSalePricePerM2
        )

        result = ROIFormulas.calculate(
            input: input,
            annualGrowthRate: annualGrowthRate,
            monthlyRent: monthlyRent
        )
    }

    /// İl/ilçe seçimine göre bölge profili yükler.
    func loadVillage(province: ProvinceIndex, district: DistrictIndex) {
        activeProvince = province
        activeDistrict = district
        let estimated = RegionEstimator.estimateVillageForDistrict(
            district: district,
            province: province
        )
        village = estimated
        applyMarketSnapshot(from: estimated, province: province, district: district)
        estimateMonthlyRent(force: true)
        calculate()
    }

    /// Keşfet'ten paylaşılan konumdan bölge yükler.
    func loadVillageFromCoordinate(_ coordinate: CLLocationCoordinate2D) async {
        let resolver = SettlementResolver()
        do {
            let resolved = try await resolver.resolve(at: coordinate)
            village = resolved.village
            if let index = try? AdministrativeDataStore.shared.loadIndex(),
               let province = index.provinces.first(where: { $0.plateNumber == resolved.provincePlate }),
               let district = province.districts.first(where: { $0.apiId == resolved.districtId }) {
                activeProvince = province
                activeDistrict = district
                applyMarketSnapshot(from: resolved.village, province: province, district: district)
            } else {
                applyMarketSnapshot(from: resolved.village)
            }
            estimateMonthlyRent(force: true)
            calculate()
        } catch {
            await loadDefaultVillage()
        }
    }

    private func applyMarketSnapshot(
        from village: Village,
        province: ProvinceIndex? = nil,
        district: DistrictIndex? = nil
    ) {
        if let province, let district {
            let coordinate = LocationViewModel.shared.selectedCoordinate
            let estimate = RegionEstimator.priceEstimate(
                at: coordinate,
                settlementName: village.name,
                district: district,
                province: province,
                isSettlementNeighborhood: true
            )
            marketHousePricePerM2 = estimate.housePricePerM2
            marketLandPricePerM2 = estimate.landPricePerM2
            marketConstructionCostPerM2 = PriceCalibrationStore.marketConstructionCostPerM2(
                province: province,
                district: district
            )
            priceEstimate = estimate
        } else {
            marketHousePricePerM2 = village.housePricePerM2
            marketLandPricePerM2 = village.landPricePerM2
            marketConstructionCostPerM2 = PriceCalibrationStore.marketConstructionCostPerM2(
                housePricePerM2: village.housePricePerM2
            )
            priceEstimate = nil
        }

        if costSource != .manual {
            scenarioSalePricePerM2 = marketHousePricePerM2
        }
        if scenarioConstructionCostPerM2 <= 0 {
            scenarioConstructionCostPerM2 = marketConstructionCostPerM2
        }
    }

    private func loadDefaultVillage() async {
        guard let index = try? AdministrativeDataStore.shared.loadIndex() else { return }

        let plate = LocationViewModel.shared.provinceName.isEmpty
            ? 6
            : (index.provinces.first { $0.name == LocationViewModel.shared.provinceName }?.plateNumber ?? 6)

        let province = index.provinces.first(where: { $0.plateNumber == plate }) ?? index.provinces.first
        guard let province else { return }

        let districtName = LocationViewModel.shared.districtName
        let district = province.districts.first { $0.name == districtName } ?? province.districts.first
        guard let district else { return }

        loadVillage(province: province, district: district)
    }
}
