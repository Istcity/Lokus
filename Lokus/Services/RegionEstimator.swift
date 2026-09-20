// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı

import CoreLocation
import Foundation

/// İl/ilçe/yerleşim meta verisinden gayrimenkul profili türetir.
enum RegionEstimator {
    /// Koordinat çevresinde PriceEngine ile tahmini profil üretir.
    static func estimateVillageLocalized(
        at coordinate: CLLocationCoordinate2D,
        settlementName: String,
        district: DistrictIndex,
        province: ProvinceIndex,
        population: Int? = nil,
        dataSource: SettlementDataSource,
        apiSettlementName: String? = nil,
        isSettlementNeighborhood: Bool = true,
        settlementApiId: Int? = nil
    ) -> Village {
        let price = PriceEngine.estimateLocalized(
            at: coordinate,
            settlementName: settlementName,
            district: district,
            province: province,
            population: population,
            isSettlementNeighborhood: isSettlementNeighborhood,
            settlementApiId: settlementApiId
        )

        var base = estimateVillageCore(
            settlementName: settlementName,
            district: district,
            province: province,
            population: population,
            dataSource: dataSource,
            apiSettlementName: apiSettlementName,
            isSettlementNeighborhood: isSettlementNeighborhood,
            housePrice: price.housePricePerM2,
            landPrice: price.landPricePerM2
        )

        let localizedNote = "Lokus Endeks — 3 yerleşim referans ort. + TCMB EVDS + ilçe profili."
        base = Village(
            name: base.name,
            housePricePerM2: price.housePricePerM2,
            landPricePerM2: price.landPricePerM2,
            zoning: base.zoning,
            infrastructure: base.infrastructure,
            notes: base.notes.replacingOccurrences(
                of: "İmar ve fiyatlar tahminidir;",
                with: "\(localizedNote) İmar ve fiyatlar tahminidir;"
            )
        )
        return base
    }

    /// İlçe seçiminde referans fiyat çapası.
    static func estimateVillageForDistrict(
        district: DistrictIndex,
        province: ProvinceIndex,
        settlementName: String? = nil
    ) -> Village {
        let price = PriceEngine.estimate(
            coordinate: nil,
            settlementName: settlementName ?? district.name,
            district: district,
            province: province
        )

        var base = estimateVillageCore(
            settlementName: settlementName ?? district.name,
            district: district,
            province: province,
            dataSource: .localIndex,
            housePrice: price.housePricePerM2,
            landPrice: price.landPricePerM2
        )

        return Village(
            name: base.name,
            housePricePerM2: price.housePricePerM2,
            landPricePerM2: price.landPricePerM2,
            zoning: base.zoning,
            infrastructure: base.infrastructure,
            notes: base.notes + " İlçe fiyat çapası referansı."
        )
    }

    static func priceEstimate(
        at coordinate: CLLocationCoordinate2D?,
        settlementName: String,
        district: DistrictIndex,
        province: ProvinceIndex,
        population: Int? = nil,
        isSettlementNeighborhood: Bool = true,
        settlementApiId: Int? = nil
    ) -> PriceEstimate {
        if let coordinate {
            return PriceEngine.estimateLocalized(
                at: coordinate,
                settlementName: settlementName,
                district: district,
                province: province,
                population: population,
                isSettlementNeighborhood: isSettlementNeighborhood,
                settlementApiId: settlementApiId
            )
        }
        return PriceEngine.estimate(
            coordinate: nil,
            settlementName: settlementName,
            district: district,
            province: province,
            population: population,
            isSettlementNeighborhood: isSettlementNeighborhood,
            settlementContext: PriceEngine.SettlementPricingContext(
                districtId: district.apiId,
                provincePlate: province.plateNumber,
                settlementApiId: settlementApiId,
                settlementName: settlementName,
                coordinate: nil
            )
        )
    }

    /// Tahmini köy/mahalle profili üretir.
    static func estimateVillage(
        settlementName: String,
        district: DistrictIndex,
        province: ProvinceIndex,
        population: Int? = nil,
        dataSource: SettlementDataSource,
        apiSettlementName: String? = nil,
        isSettlementNeighborhood: Bool = true
    ) -> Village {
        let price = PriceEngine.estimate(
            coordinate: nil,
            settlementName: settlementName,
            district: district,
            province: province,
            population: population,
            isSettlementNeighborhood: isSettlementNeighborhood
        )
        return estimateVillageCore(
            settlementName: settlementName,
            district: district,
            province: province,
            population: population,
            dataSource: dataSource,
            apiSettlementName: apiSettlementName,
            isSettlementNeighborhood: isSettlementNeighborhood,
            housePrice: price.housePricePerM2,
            landPrice: price.landPricePerM2
        )
    }

    private static func estimateVillageCore(
        settlementName: String,
        district: DistrictIndex,
        province: ProvinceIndex,
        population: Int? = nil,
        dataSource: SettlementDataSource,
        apiSettlementName: String? = nil,
        isSettlementNeighborhood: Bool = true,
        housePrice: Double,
        landPrice: Double
    ) -> Village {
        let zoning = zoningProfile(
            for: district,
            province: province,
            settlementName: settlementName,
            population: population,
            isNeighborhood: isSettlementNeighborhood
        )
        let infrastructure = infrastructureProfile(
            for: district,
            province: province,
            population: population,
            isNeighborhood: isSettlementNeighborhood
        )
        let displayName = apiSettlementName ?? settlementName

        let popText = population.map { "Nüfus: \($0.formatted()) · " } ?? ""
        let settlementType = isSettlementNeighborhood ? "Mahalle" : "Köy"
        let sourceNote: String
        switch dataSource {
        case .apiVerified:
            sourceNote = "Resmi yerleşim kaydı (TurkiyeAPI) ile doğrulandı."
        case .hybrid:
            sourceNote = "Konum + API verisi birleştirildi."
        case .localIndex:
            sourceNote = "İlçe indeksinden türetildi."
        case .estimated:
            sourceNote = "Geocoder + bölgesel model ile tahmin edildi."
        }

        let notes = "\(popText)\(settlementType) · \(district.name), \(province.name) — \(sourceNote) İmar ve fiyatlar tahminidir; resmi çap belgesi yerine geçmez."

        return Village(
            name: displayName,
            housePricePerM2: housePrice,
            landPricePerM2: landPrice,
            zoning: zoning,
            infrastructure: infrastructure,
            notes: notes
        )
    }

    private static func zoningProfile(
        for district: DistrictIndex,
        province: ProvinceIndex,
        settlementName: String,
        population: Int?,
        isNeighborhood: Bool
    ) -> ZoningInfo {
        let base = districtZoningBase(for: district, province: province)
        var taks = base.taks
        var kaks = base.kaks
        var status = base.status
        var maxFloorCount = base.floorCount

        if isNeighborhood {
            if (district.neighborhoodCount ?? 0) >= 8 {
                kaks = min(kaks + 0.15, 2.0)
                maxFloorCount = min(maxFloorCount + 1, 8)
            }
            if let pop = population, pop > 12_000 {
                status = .commercial
                kaks = min(kaks + 0.10, 2.2)
                taks = min(taks + 0.05, 0.45)
            }
        } else {
            status = .agricultural
            taks = min(taks, 0.28)
            kaks = min(kaks, 0.70)
            maxFloorCount = min(maxFloorCount, 2)
            if let pop = population, pop < 400 {
                status = .undeveloped
                taks = 0.15
                kaks = 0.30
                maxFloorCount = 1
            }
        }

        if province.isMetropolitan == true, isNeighborhood {
            kaks = min(kaks + 0.08, 2.4)
            maxFloorCount = min(maxFloorCount + 1, 10)
        }

        let nameVariation = Double(abs(settlementName.hashValue % 9)) * 0.02 - 0.08
        taks = min(max(taks + nameVariation, 0.10), 0.50)
        kaks = min(max(kaks + nameVariation * 1.5, 0.25), 2.5)
        maxFloorCount = max(1, min(maxFloorCount + (abs(settlementName.hashValue) % 3) - 1, 12))

        return ZoningInfo(
            taks: (taks * 100).rounded() / 100,
            kaks: (kaks * 100).rounded() / 100,
            maxFloors: "\(maxFloorCount) Kat",
            status: status
        )
    }

    private struct DistrictZoningBase {
        let taks: Double
        let kaks: Double
        let status: ZoningStatus
        let floorCount: Int
    }

    private static func districtZoningBase(for district: DistrictIndex, province: ProvinceIndex) -> DistrictZoningBase {
        let urban = (district.neighborhoodCount ?? 0) >= 5
        let ruralHeavy = (district.villageCount ?? 0) > 10
            && (district.neighborhoodCount ?? 0) < 3

        if province.isMetropolitan == true, urban {
            return DistrictZoningBase(taks: 0.35, kaks: 1.50, status: .residential, floorCount: 6)
        }
        if urban {
            return DistrictZoningBase(taks: 0.30, kaks: 1.20, status: .residential, floorCount: 5)
        }
        if ruralHeavy {
            return DistrictZoningBase(taks: 0.22, kaks: 0.55, status: .agricultural, floorCount: 2)
        }
        return DistrictZoningBase(taks: 0.32, kaks: 0.90, status: .residential, floorCount: 3)
    }

    private static func infrastructureProfile(
        for district: DistrictIndex,
        province: ProvinceIndex,
        population: Int?,
        isNeighborhood: Bool
    ) -> Infrastructure {
        let districtPop = district.population ?? 0
        let settlementPop = population ?? districtPop
        let urban = districtPop > 30_000 || province.isMetropolitan == true

        let metropolitan = province.isMetropolitan == true
        let denseUrban = settlementPop > 8_000 && isNeighborhood

        return Infrastructure(
            electricity: true,
            water: settlementPop > 200 || isNeighborhood,
            naturalGas: (urban || denseUrban) && isNeighborhood && settlementPop > 2_500,
            road: true,
            internet: urban || settlementPop > 1_500 || isNeighborhood,
            publicTransport: metropolitan || (urban && isNeighborhood && settlementPop > 5_000),
            fiber: (metropolitan || denseUrban) && isNeighborhood && settlementPop > 3_000
        )
    }
}
