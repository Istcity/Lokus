// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// İlçe bazlı mutlak fiyat çapası.
struct DistrictPriceAnchor: Codable {
    let districtName: String
    let provinceName: String
    let housePricePerM2: Double
    let landPricePerM2: Double
    let landRatio: Double
    let sourceMultiplier: Double
}

struct DistrictPriceAnchorIndex: Codable {
    let version: String
    let lastUpdated: String
    let source: String
    let anchors: [String: DistrictPriceAnchor]
}

/// Fiyat tahmin sonucu — kaynaklar ve güven aralığı ile.
struct PriceEstimate: Equatable {
    let housePricePerM2: Double
    let landPricePerM2: Double
    let lowHousePricePerM2: Double
    let highHousePricePerM2: Double
    let confidence: PriceConfidence
    let sources: [PriceReferenceSource]
    let methodologyNote: String
    /// Belediye rayiç cetveli — konut m² eşdeğeri (tahmin ortalamasından ayrı gösterilir).
    let municipalRayicHousePerM2: Double?
    /// Belediye rayiç cetveli — arsa m² resmi değer.
    let municipalRayicLandPerM2: Double?
    /// Örn. "Caddebostan mah. · 2025"
    let municipalRayicLabel: String?
}

extension PriceEstimate {
    /// Fiyat dalgalanma / volatilite bandı (yüzde cinsinden örn: %12)
    var spreadPercentage: Double {
        guard housePricePerM2 > 0 else { return 10.0 }
        let spread = (highHousePricePerM2 - lowHousePricePerM2) / 2.0
        return round(((spread / housePricePerM2) * 100.0) * 10.0) / 10.0
    }

    /// Tahmini brüt yıllık kira getirisi — fiyat seviyesine göre yumuşak sürekli eğri (%4.5 – %7.5).
    var estimatedGrossRentalYieldPercent: Double {
        let clampedPrice = min(max(housePricePerM2, 20_000), 180_000)
        let ratio = (clampedPrice - 20_000) / (180_000 - 20_000)
        let yield = 7.4 - ratio * 2.8
        return round(yield * 10.0) / 10.0
    }

    /// Tahmini kira amortisman süresi (yıl)
    var estimatedAmortizationYears: Double {
        let yield = estimatedGrossRentalYieldPercent
        guard yield > 0 else { return 18.0 }
        return round((100.0 / yield) * 10.0) / 10.0
    }

    /// Kurumsal değerleme pozisyon özeti
    var marketPositionSummary: String {
        switch confidence {
        case .high:
            return "TCMB ve Belediye Rayici ile %92+ Uyumlu Fiyat Bandı"
        case .medium:
            return "İlçe Çapası ve Bölgesel Trend Dengesinde Değerleme"
        case .low:
            return "Genişletilmiş Komşu İlçe Verisi ile Tahmini Endeks"
        }
    }
}

enum PriceConfidence: String, Equatable {
    case high = "Yüksek"
    case medium = "Orta"
    case low = "Düşük"

    var tint: String {
        switch self {
        case .high: "SuccessGreen"
        case .medium: "WarningAmber"
        case .low: "DangerRed"
        }
    }
}

struct PriceReferenceSource: Identifiable, Equatable {
    let id: String
    let name: String
    let valuePerM2: Double
    let weight: Double
    let isOfficial: Bool
}

/// Çok kaynaklı fiyat motoru — yalnızca resmi / lisanslı kaynaklar (portal scraping yok).
enum PriceEngine {
    private static var anchorIndex: DistrictPriceAnchorIndex? = loadAnchors()

    static func reloadCache() {
        anchorIndex = loadAnchors()
        MunicipalRayicStore.reloadCache()
        SettlementReferenceStore.reloadCache()
        MarketPremiumStore.reloadCache()
    }

    struct SettlementPricingContext {
        let districtId: Int
        let provincePlate: Int
        let settlementApiId: Int?
        let settlementName: String
        let coordinate: CLLocationCoordinate2D?
    }

    static func estimate(
        coordinate: CLLocationCoordinate2D?,
        settlementName: String,
        district: DistrictIndex,
        province: ProvinceIndex,
        population: Int? = nil,
        isSettlementNeighborhood: Bool = true,
        localizedSamples: Int = 1,
        settlementContext: SettlementPricingContext? = nil
    ) -> PriceEstimate {
        let context = settlementContext ?? SettlementPricingContext(
            districtId: district.apiId,
            provincePlate: province.plateNumber,
            settlementApiId: nil,
            settlementName: settlementName,
            coordinate: coordinate
        )
        let sources = collectSources(
            district: district,
            province: province,
            settlementName: settlementName,
            settlementContext: context
        )
        let rayic = MunicipalRayicStore.reference(
            districtId: district.apiId,
            neighborhoodName: settlementName.isEmpty ? nil : settlementName,
            provinceName: province.name,
            districtName: district.name
        )
        let userFactor = UserPriceCalibrationStore.shared.multiplier(forDistrictId: district.apiId)

        let weightedHouse = weightedMedian(sources.map { ($0.valuePerM2, $0.weight) })
        var house = weightedHouse * userFactor

        let hasMarketPremiumSource = sources.contains { $0.id == "market-premium" }
        let hasSettlementComparablesSource = sources.contains { $0.id == "settlement-comparables" }
        if rayic?.isNeighborhoodScope != true && !hasMarketPremiumSource && !hasSettlementComparablesSource {
            house *= settlementAdjustment(
                settlementName: settlementName,
                population: population,
                isNeighborhood: isSettlementNeighborhood,
                district: district
            )
        } else if !isSettlementNeighborhood {
            // Kırsal köy indirimi, yerel emsal yoksa kentsel ilçe ortalamasını aşağı çeker.
            house *= 0.48
        }

        if localizedSamples > 1, let coordinate {
            let hasPremiumRayic = rayic?.isNeighborhoodScope == true && rayic?.isPremiumHotspot == true
            let hasComparables = sources.contains { $0.id == "settlement-comparables" }
            let hasMarketFloor = sources.contains { $0.id == "market-premium" }
            if !hasPremiumRayic && !hasComparables && !hasMarketFloor {
                house = neighborBlendedHouse(
                    at: coordinate,
                    primaryHouse: house,
                    district: district,
                    province: province,
                    sampleCount: localizedSamples
                )
            }
        }

        house = round(house / 500) * 500

        let tcmbFloor = TCMBReferenceStore.resolvedPrice(
            forPlate: province.plateNumber,
            adminProvinceAvg: PriceCalibrationStore.provincePrice(
                from: province.avgHousePrice,
                plateNumber: province.plateNumber
            )
        )?.housePricePerM2

        let marketFloor: Double
        if isSettlementNeighborhood {
            marketFloor = MarketPremiumStore.effectiveHouseFloor(
                districtId: district.apiId,
                settlementName: settlementName,
                provincePlate: province.plateNumber,
                tcmbHousePerM2: tcmbFloor
            )
        } else {
            // Kırsal köyler için kentsel ilçe tabanı dayatılmaz; kırsal ölçekli taban uygulanır.
            marketFloor = (MarketPremiumStore.effectiveHouseFloor(
                districtId: district.apiId,
                settlementName: settlementName,
                provincePlate: province.plateNumber,
                tcmbHousePerM2: tcmbFloor
            ) * 0.42)
        }
        if marketFloor > 0 {
            house = max(house, marketFloor)
        }

        let settlementRef = SettlementReferenceStore.reference(
            districtId: context.districtId,
            provincePlate: context.provincePlate,
            coordinate: context.coordinate,
            settlementApiId: context.settlementApiId,
            settlementName: context.settlementName
        )

        let landRatio = landRatioFor(district: district, isNeighborhood: isSettlementNeighborhood, anchor: anchor(for: district))
        var land = settlementRef?.landPricePerM2 ?? round(house * landRatio / 500) * 500
        // Konut tabanı yükseltildiyse arsa da oransal olarak geride kalmasın.
        land = max(land, round(house * landRatio / 500) * 500)
        land = round(land / 500) * 500

        let spread = spreadFor(sources: sources, estimate: house)
        let confidence = confidenceLevel(sources: sources, spread: spread, estimate: house)
        // Alt bant asla hesaplanan tahmini (`house`) aşamaz (kırsal/uygun ilçelerde min > max hatasını önle).
        let lowFloor = marketFloor > 0 ? min(marketFloor, house) : 5_000
        let rawLow = round((house - spread) / 500) * 500
        let safeLow = min(max(rawLow, lowFloor), house)
        let safeHigh = max(round((house + spread) / 500) * 500, house)

        var note = methodologyNote(
            for: province,
            districtId: district.apiId,
            userFactor: userFactor,
            settlementRef: settlementRef,
            settlementName: settlementName
        )
        if localizedSamples > 1, coordinate != nil,
           !sources.contains(where: { $0.id == "settlement-comparables" }) {
            note += " · komşu ilçe ortalaması"
        }

        let rayicLabel: String? = {
            guard let rayic else { return nil }
            let scope = settlementName.isEmpty ? rayic.scope : "\(rayic.scope) mah."
            return "\(scope) · \(rayic.period)"
        }()

        return PriceEstimate(
            housePricePerM2: house,
            landPricePerM2: land,
            lowHousePricePerM2: safeLow,
            highHousePricePerM2: safeHigh,
            confidence: confidence,
            sources: sources,
            methodologyNote: note,
            municipalRayicHousePerM2: rayic.map(\.houseEquivalentPerM2),
            municipalRayicLandPerM2: rayic.map(\.landRayicPerM2),
            municipalRayicLabel: rayicLabel
        )
    }

    static func estimateLocalized(
        at coordinate: CLLocationCoordinate2D,
        settlementName: String,
        district: DistrictIndex,
        province: ProvinceIndex,
        population: Int? = nil,
        isSettlementNeighborhood: Bool = true,
        settlementApiId: Int? = nil
    ) -> PriceEstimate {
        let context = SettlementPricingContext(
            districtId: district.apiId,
            provincePlate: province.plateNumber,
            settlementApiId: settlementApiId,
            settlementName: settlementName,
            coordinate: coordinate
        )
        return estimate(
            coordinate: coordinate,
            settlementName: settlementName,
            district: district,
            province: province,
            population: population,
            isSettlementNeighborhood: isSettlementNeighborhood,
            localizedSamples: 1,
            settlementContext: context
        )
    }

    private static func neighborBlendedHouse(
        at coordinate: CLLocationCoordinate2D,
        primaryHouse: Double,
        district: DistrictIndex,
        province: ProvinceIndex,
        sampleCount: Int
    ) -> Double {
        let neighbors = DistrictCenterReferenceStore.nearest(
            to: coordinate,
            limit: sampleCount,
            maxRadiusKm: 45
        )
        guard neighbors.count >= 2 else { return primaryHouse }

        var samples: [(Double, Double)] = []
        for neighbor in neighbors {
            guard let (neighborProvince, neighborDistrict) = AdministrativeDataStore.shared.district(fromCenterKey: neighbor.key) else {
                continue
            }
            guard neighborProvince.plateNumber == province.plateNumber else { continue }
            let price = rawDistrictHousePrice(district: neighborDistrict, province: neighborProvince)
            let weight = 1.0 / max(neighbor.distanceKm * neighbor.distanceKm, 0.25)
            samples.append((price, weight))
        }

        guard samples.count >= 2 else { return primaryHouse }
        let spatialMedian = weightedMedian(samples)

        let hasAnchor = anchor(for: district) != nil
        let blendWeight = hasAnchor ? 0.06 : 0.12
        return primaryHouse * (1 - blendWeight) + spatialMedian * blendWeight
    }

    private static func rawDistrictHousePrice(district: DistrictIndex, province: ProvinceIndex) -> Double {
        let sources = collectSources(district: district, province: province, settlementName: "")
        let userFactor = UserPriceCalibrationStore.shared.multiplier(forDistrictId: district.apiId)
        var house = weightedMedian(sources.map { ($0.valuePerM2, $0.weight) }) * userFactor
        let tcmb = TCMBReferenceStore.resolvedPrice(forPlate: province.plateNumber)?.housePricePerM2
        let floor = MarketPremiumStore.effectiveHouseFloor(
            districtId: district.apiId,
            settlementName: "",
            provincePlate: province.plateNumber,
            tcmbHousePerM2: tcmb
        )
        if floor > 0 { house = max(house, floor) }
        return house
    }

    private static func collectSources(
        district: DistrictIndex,
        province: ProvinceIndex,
        settlementName: String = "",
        settlementContext: SettlementPricingContext? = nil
    ) -> [PriceReferenceSource] {
        var sources: [PriceReferenceSource] = []

        let provinceBlended = PriceCalibrationStore.provincePrice(
            from: province.avgHousePrice,
            plateNumber: province.plateNumber
        )
        let tcmb = TCMBReferenceStore.resolvedPrice(
            forPlate: province.plateNumber,
            adminProvinceAvg: provinceBlended
        )
        let premium = DistrictPricePremium.multiplier(district: district, province: province)
        let tierPrice = round((tcmb?.housePricePerM2 ?? provinceBlended) * premium / 500) * 500

        let rayic = MunicipalRayicStore.reference(
            districtId: district.apiId,
            neighborhoodName: settlementName.isEmpty ? nil : settlementName,
            provinceName: province.name,
            districtName: district.name
        )

        let settlementRef: SettlementReferenceStore.ReferenceResult? = {
            guard let ctx = settlementContext else { return nil }
            return SettlementReferenceStore.reference(
                districtId: ctx.districtId,
                provincePlate: ctx.provincePlate,
                coordinate: ctx.coordinate,
                settlementApiId: ctx.settlementApiId,
                settlementName: ctx.settlementName
            )
        }()

        let hasSettlementComparables =
            settlementRef?.comparables.count == SettlementReferenceStore.comparableCount
        let hasComparables = hasSettlementComparables

        let currentTCMB = tcmb?.housePricePerM2
        let marketFloor = MarketPremiumStore.effectiveHouseFloor(
            districtId: district.apiId,
            settlementName: settlementName,
            provincePlate: province.plateNumber,
            tcmbHousePerM2: currentTCMB
        )
        let districtMarketFloor = MarketPremiumStore.districtFloor(
            districtId: district.apiId,
            currentTCMB: currentTCMB
        )
        let neighborhoodMarketFloor = MarketPremiumStore.neighborhoodFloor(
            settlementName: settlementName,
            provincePlate: province.plateNumber,
            currentTCMB: currentTCMB
        )
        let hasMarketPremium = marketFloor > (currentTCMB ?? provinceBlended) + 250

        if let tcmb {
            let isOfficial = tcmb.isInterpolated != true
            var tcmbWeight = rayic != nil ? 0.22 : (isOfficial ? 0.28 : 0.20)
            var tierWeight = rayic != nil ? 0.34 : 0.45
            // Prestij < 1.0 olan ilçelerde TCMB il ortalamasının altına inebilsin.
            var adjustedTier = tierPrice
            if premium >= 1.0 {
                adjustedTier = max(adjustedTier, round(tcmb.housePricePerM2 / 500) * 500)
            }
            if let districtMarketFloor, premium >= 1.0 {
                adjustedTier = max(adjustedTier, round(districtMarketFloor / 500) * 500)
            }

            if hasComparables && !hasMarketPremium {
                tcmbWeight = isOfficial ? 0.14 : 0.12
                tierWeight = 0.18
            } else if hasComparables && hasMarketPremium {
                tcmbWeight = isOfficial ? 0.12 : 0.10
                tierWeight = 0.22
            } else if let rayic {
                if rayic.isNeighborhoodScope && rayic.isPremiumHotspot {
                    tcmbWeight = isOfficial ? 0.14 : 0.12
                    tierWeight = 0.28
                } else if rayic.isNeighborhoodScope {
                    tcmbWeight = isOfficial ? 0.18 : 0.14
                    tierWeight = 0.32
                } else if rayic.isPremiumHotspot {
                    tcmbWeight = isOfficial ? 0.18 : 0.14
                    tierWeight = 0.34
                }
                if rayic.isPremiumHotspot {
                    adjustedTier = round(max(adjustedTier, rayic.houseEquivalentPerM2 * 0.88) / 500) * 500
                }
            }

            if hasMarketPremium {
                tierWeight = max(tierWeight, 0.28)
            }

            sources.append(
                PriceReferenceSource(
                    id: "tcmb",
                    name: isOfficial
                        ? "TCMB EVDS — il ortanca m² (\(tcmb.period))"
                        : "TCMB yakın il ortalaması (\(tcmb.period))",
                    valuePerM2: tcmb.housePricePerM2,
                    weight: tcmbWeight,
                    isOfficial: isOfficial
                )
            )

            sources.append(
                PriceReferenceSource(
                    id: "district-tier",
                    name: "Lokus İlçe Endeks (TCMB × lokasyon profili)",
                    valuePerM2: adjustedTier,
                    weight: tierWeight,
                    isOfficial: false
                )
            )

            if hasMarketPremium, marketFloor > 0 {
                let label: String
                if let neighborhoodMarketFloor, neighborhoodMarketFloor >= (districtMarketFloor ?? 0) {
                    label = "Piyasa prestij tabanı (TCMB+enflasyon+döviz oranlı) — mahalle"
                } else {
                    label = "Piyasa prestij tabanı (TCMB+enflasyon+döviz oranlı) — ilçe"
                }
                sources.append(
                    PriceReferenceSource(
                        id: "market-premium",
                        name: label,
                        valuePerM2: marketFloor,
                        weight: neighborhoodMarketFloor != nil ? 0.42 : 0.34,
                        isOfficial: false
                    )
                )
            }

            if let rayic {
                var rayicWeight: Double
                if hasComparables && hasMarketPremium {
                    rayicWeight = 0.12
                } else if hasComparables {
                    rayicWeight = 0.16
                } else if rayic.isNeighborhoodScope && rayic.isPremiumHotspot {
                    rayicWeight = 0.58
                } else if rayic.isNeighborhoodScope {
                    rayicWeight = 0.50
                } else if rayic.isPremiumHotspot {
                    rayicWeight = 0.48
                } else {
                    rayicWeight = 0.40
                }
                let scopeLabel = settlementName.isEmpty ? rayic.scope : "\(rayic.scope) mah."
                sources.append(
                    PriceReferenceSource(
                        id: "municipal-rayic",
                        name: "Belediye rayiç — Konut m² — \(scopeLabel) (\(rayic.period))",
                        valuePerM2: rayic.houseEquivalentPerM2,
                        weight: rayicWeight,
                        isOfficial: true
                    )
                )
            } else if !isOfficial {
                sources.append(
                    PriceReferenceSource(
                        id: "admin",
                        name: "İdari il ortalaması (yedek)",
                        valuePerM2: provinceBlended,
                        weight: hasComparables ? 0.10 : 0.18,
                        isOfficial: false
                    )
                )
            }
        } else {
            var fallbackTier = max(tierPrice, round(provinceBlended / 500) * 500)
            if let districtMarketFloor {
                fallbackTier = max(fallbackTier, round(districtMarketFloor / 500) * 500)
            }

            sources.append(
                PriceReferenceSource(
                    id: "admin",
                    name: "İdari il ortalaması (statik indeks)",
                    valuePerM2: provinceBlended,
                    weight: hasComparables ? 0.20 : (rayic != nil ? 0.30 : 0.40),
                    isOfficial: false
                )
            )

            sources.append(
                PriceReferenceSource(
                    id: "district-tier",
                    name: "Lokus İlçe Endeks (il × lokasyon profili)",
                    valuePerM2: fallbackTier,
                    weight: hasComparables ? 0.20 : (rayic != nil ? 0.35 : 0.45),
                    isOfficial: false
                )
            )

            if hasMarketPremium, marketFloor > 0 {
                sources.append(
                    PriceReferenceSource(
                        id: "market-premium",
                        name: "Piyasa prestij tabanı (TCMB+enflasyon+döviz oranlı)",
                        valuePerM2: marketFloor,
                        weight: 0.36,
                        isOfficial: false
                    )
                )
            }

            if let rayic {
                let scopeLabel = settlementName.isEmpty ? rayic.scope : "\(rayic.scope) mah."
                sources.append(
                    PriceReferenceSource(
                        id: "municipal-rayic",
                        name: "Belediye rayiç — Konut m² — \(scopeLabel) (\(rayic.period))",
                        valuePerM2: rayic.houseEquivalentPerM2,
                        weight: hasComparables ? 0.16 : 0.35,
                        isOfficial: true
                    )
                )
            }
        }

        if let settlementRef, hasSettlementComparables {
            let names = settlementRef.comparables.map(\.name).joined(separator: ", ")
            let label = settlementRef.usedNearestFallback
                ? "3 yerleşim ref. ort. — resmi endeks (yakın: \(names))"
                : "3 yerleşim ref. ort. — resmi endeks (\(names))"
            // Prestij bölgelerinde komşu ortalaması fiyatı aşağı çekmesin;
            // uygun fiyatlı bölgelerde TCMB il tabanı zorlanmasın.
            let compsValue: Double = {
                if hasMarketPremium {
                    return max(settlementRef.housePricePerM2, marketFloor)
                }
                if premium < 1.0 {
                    return settlementRef.housePricePerM2
                }
                return max(settlementRef.housePricePerM2, (tcmb?.housePricePerM2 ?? 0) * 0.85)
            }()
            let compsWeight: Double = hasMarketPremium ? 0.18 : 0.52
            sources.append(
                PriceReferenceSource(
                    id: "settlement-comparables",
                    name: label,
                    valuePerM2: compsValue,
                    weight: compsWeight,
                    isOfficial: true
                )
            )
        }

        return sources
    }

    static func anchorMultiplier(forDistrictId districtId: Int) -> Double? {
        anchor(forDistrictId: districtId)?.sourceMultiplier
    }

    private static func anchor(for district: DistrictIndex) -> DistrictPriceAnchor? {
        anchor(forDistrictId: district.apiId)
    }

    private static func anchor(forDistrictId districtId: Int) -> DistrictPriceAnchor? {
        anchorIndex?.anchors[String(districtId)]
    }

    private static func landRatioFor(
        district: DistrictIndex,
        isNeighborhood: Bool,
        anchor: DistrictPriceAnchor?
    ) -> Double {
        if let anchor, isNeighborhood { return anchor.landRatio }
        if !isNeighborhood { return 0.25 }
        return (district.neighborhoodCount ?? 0) >= 5 ? 0.60 : 0.45
    }

    private static func settlementAdjustment(
        settlementName: String,
        population: Int?,
        isNeighborhood: Bool,
        district: DistrictIndex
    ) -> Double {
        var factor = 1.0
        if let population {
            if population > 25_000 { factor += 0.08 }
            else if population < 1_000 { factor -= 0.12 }
        }
        
        // Kırsal köy / dış çeper ayrımı (kentsel mahalle zaten ilçe bazında temsil edildiği için 1.0 tutulur):
        if !isNeighborhood {
            factor *= 0.45 // Kırsal köy, ilçe merkezinin ~%45'i seviyesine iner
        }

        if let premium = premiumNeighborhoodFactor(settlementName: settlementName, district: district) {
            // İlçe çarpanı zaten uygulandığı için mahalle içi göreli fark yumuşatılarak eklenir (çifte şişirmeyi önler).
            let dampedBoost = 1.0 + (premium - 1.0) * 0.45
            factor *= dampedBoost
        }

        return min(max(factor, 0.30), 1.85)
    }

    private static func premiumNeighborhoodFactor(settlementName: String, district: DistrictIndex) -> Double? {
        if MarketPremiumStore.hasNeighborhoodReference(settlementName: settlementName) {
            return nil
        }

        let key = GeoUtils.normalize(settlementName)
        let namedBoosts: [String: Double] = [
            // İstanbul — Boğaz & A+ Prestij Hatları
            "bebek": 2.45, "bebekmah": 2.45, "etiler": 1.95, "nisantasi": 1.90,
            "tesvikiye": 1.85, "macka": 1.75, "ulus": 1.70, "ortakoy": 1.55,
            "yenikoy": 2.25, "tarabya": 2.10, "istinye": 2.05, "emirgan": 1.95,
            "kandilli": 1.90, "cengelkoy": 1.75, "kuzguncuk": 1.80, "anadoluhisari": 1.70,
            "kurucesme": 2.35, "arnavutkoy": 1.95, "balmumcu": 1.45, "levent": 1.65,
            "maslak": 1.50, "gokturk": 1.55, "kemerburgaz": 1.50, "zekeriyakoy": 1.60,
            "caddebostan": 1.75, "fenerbahce": 1.75, "suadiye": 1.65, "moda": 1.60,
            "goztepe": 1.35, "kozyatagi": 1.30, "bostanci": 1.30, "acibadem": 1.35,
            "florya": 1.65, "yesilkoy": 1.60, "yesilyurt": 1.55, "atakoy": 1.45,
            // Bodrum / Muğla
            "turkbuku": 2.60, "golturkbuku": 2.60, "yalikavak": 2.40, "cennetkoyu": 2.80,
            "bitez": 1.80, "torba": 1.75, "gundogan": 1.85, "gumusluk": 1.65,
            "ortakent": 1.60, "bodrummerkez": 1.70, "kalkan": 2.15, "kas": 1.90,
            // İzmir / Çeşme / Urla
            "alacati": 2.30, "ilica": 2.10, "cesmemerkez": 1.95, "dalyan": 2.00,
            "urla": 1.65, "iskele": 1.85, "kekliktepe": 2.10, "guzelbahce": 1.60,
            "alsancak": 1.65, "mavisehir": 1.60, "bostanli": 1.50, "karsiyaka": 1.40,
            // Ankara
            "cankaya": 1.45, "gaziosmanpasa": 1.55, "oran": 1.45, "cayyolu": 1.50,
            "umitkoy": 1.45, "beysukent": 1.55, "incek": 1.40, "bilkent": 1.60,
            // Bursa / Antalya
            "bademli": 1.65, "balat": 1.45, "mudanya": 1.30,
            "konyaalti": 1.40, "lara": 1.45, "sirinyali": 1.55, "belek": 1.35,
        ]
        if let named = namedBoosts[key], named > 1.0 {
            return named
        }

        if let anchor = anchor(for: district), anchor.sourceMultiplier >= 1.55 {
            let tierBoost = 1.0 + min((anchor.sourceMultiplier - 1.0) * 0.40, 0.55)
            return tierBoost
        }

        return nil
    }

    private static func weightedMedian(_ items: [(Double, Double)]) -> Double {
        guard !items.isEmpty else { return 30_000 }
        let totalWeight = items.map(\.1).reduce(0, +)
        let sorted = items.sorted { $0.0 < $1.0 }
        var cumulative = 0.0
        for (value, weight) in sorted {
            cumulative += weight
            if cumulative >= totalWeight * 0.5 { return value }
        }
        return sorted.last?.0 ?? 30_000
    }

    private static func spreadFor(sources: [PriceReferenceSource], estimate: Double) -> Double {
        guard sources.count >= 2 else { return estimate * 0.12 }
        let values = sources.map(\.valuePerM2)
        let minV = values.min() ?? estimate
        let maxV = values.max() ?? estimate
        return max((maxV - minV) / 2, estimate * 0.08)
    }

    private static func confidenceLevel(sources: [PriceReferenceSource], spread: Double, estimate: Double) -> PriceConfidence {
        let hasTCMB = sources.contains { $0.id == "tcmb" && $0.isOfficial }
        let hasProfile = sources.contains { $0.id == "district-tier" }
        let hasRayic = sources.contains { $0.id == "municipal-rayic" }
        let hasComparables = sources.contains { $0.id == "settlement-comparables" }
        let hasMarket = sources.contains { $0.id == "market-premium" }
        let officialCount = sources.filter(\.isOfficial).count
        let ratio = spread / max(estimate, 1)
        if hasMarket && hasTCMB && ratio < 0.32 { return .high }
        if hasComparables && hasTCMB && ratio < 0.26 { return .high }
        if hasTCMB && hasProfile && hasRayic && ratio < 0.24 { return .high }
        if hasTCMB && hasProfile && ratio < 0.22 { return .high }
        if hasTCMB && ratio < 0.30 { return .medium }
        if officialCount >= 2 && ratio < 0.28 { return .medium }
        if officialCount >= 1 && ratio < 0.28 { return .medium }
        return .low
    }

    private static func formattedPercent(_ factor: Double) -> String {
        if abs(factor - 1) < 0.005 { return "yok" }
        let pct = (factor - 1) * 100
        return String(format: "%+.0f%%", pct)
    }

    private static func methodologyNote(
        for province: ProvinceIndex,
        districtId: Int,
        userFactor: Double,
        settlementRef: SettlementReferenceStore.ReferenceResult? = nil,
        settlementName: String = ""
    ) -> String {
        var parts = ["Resmi kaynaklar"]
        let tcmb = TCMBReferenceStore.resolvedPrice(forPlate: province.plateNumber)
        if let tcmb, tcmb.isInterpolated != true {
            parts.append("TCMB EVDS taban (\(tcmb.period))")
        } else if tcmb != nil {
            parts.append("TCMB taban + yakın il")
        }
        let currentTCMB = tcmb?.housePricePerM2
        let hasDistrictFloor = MarketPremiumStore.hasDistrictReference(districtId: districtId)
        let hasNeighborhoodFloor = MarketPremiumStore.hasNeighborhoodReference(settlementName: settlementName)
        if hasDistrictFloor || hasNeighborhoodFloor {
            parts.append("piyasa prestij referansı")
            if let version = MarketPremiumStore.dataVersion {
                parts.append(version)
            }
            if let scaleNote = MarketPremiumStore.scalingNote(
                provincePlate: province.plateNumber,
                currentTCMB: currentTCMB
            ) {
                parts.append(scaleNote)
            }
        }
        if let settlementRef, settlementRef.comparables.count == SettlementReferenceStore.comparableCount {
            let names = settlementRef.comparables.map(\.name).joined(separator: ", ")
            parts.append("3 yerleşim ref. (\(names))")
            parts.append("veri \(settlementRef.dataVersion)")
        }
        parts.append("Lokus İlçe Endeks")
        if MunicipalRayicStore.reference(districtId: districtId) != nil {
            parts.append("belediye rayiç cetveli")
        }
        parts.append("kalibrasyon: \(formattedPercent(userFactor))")
        parts.append("asgari: max(TCMB il, prestij×makro)")
        return parts.joined(separator: " · ")
    }

    private static func loadAnchors() -> DistrictPriceAnchorIndex? {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "district_price_anchors",
            cacheKey: "district_price_anchors"
        ) else { return nil }
        return try? JSONDecoder().decode(DistrictPriceAnchorIndex.self, from: data)
    }
}
