// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Keşfet → Fizibilite aktarım paketi (parsel + fiyat + imar + konut metrikleri).
struct FeasibilityHandoff: Equatable {
    let coordinate: CLLocationCoordinate2D
    let village: Village
    let provinceName: String
    let districtName: String
    let settlementName: String
    let provincePlate: Int
    let districtId: Int
    let landAreaM2: Double?
    let parcelLabel: String?
    let priceEstimate: PriceEstimate?
    let grossAreaM2: Double?
    let monthlyRent: Double?
    let rentalYieldYears: Double?
    let roomCount: String?
    let buildingAge: Int?
    let createdAt: Date

    static func == (lhs: FeasibilityHandoff, rhs: FeasibilityHandoff) -> Bool {
        lhs.coordinate.latitude == rhs.coordinate.latitude
            && lhs.coordinate.longitude == rhs.coordinate.longitude
            && lhs.createdAt == rhs.createdAt
    }
}

enum FeasibilityContextStore {
    private static var pending: FeasibilityHandoff?

    @MainActor
    static func publish(_ handoff: FeasibilityHandoff) {
        pending = handoff
        let location = LocationViewModel.shared
        location.update(coordinate: handoff.coordinate, address: handoff.settlementName)
        location.provinceName = handoff.provinceName
        location.districtName = handoff.districtName
    }

    static func consume() -> FeasibilityHandoff? {
        defer { pending = nil }
        return pending
    }

    static func build(
        coordinate: CLLocationCoordinate2D,
        village: Village,
        settlement: ResolvedSettlement?,
        tkgm: TKGMParcelResult?,
        geoParcel: GeoParcelInfo?,
        priceEstimate: PriceEstimate?,
        residentialProperty: ResidentialProperty? = nil
    ) -> FeasibilityHandoff {
        let area = ParcelPricingService.parseAreaM2(tkgm: tkgm, geoParcel: geoParcel)
        let parcelLabel: String? = {
            if let tkgm { return "Ada \(tkgm.adaNo) / Parsel \(tkgm.parselNo)" }
            if let ada = geoParcel?.ada, let parsel = geoParcel?.parsel {
                return "Ada \(ada) / Parsel \(parsel)"
            }
            return nil
        }()

        return FeasibilityHandoff(
            coordinate: coordinate,
            village: village,
            provinceName: settlement?.provinceName ?? tkgm?.ilAd ?? "",
            districtName: settlement?.districtName ?? tkgm?.ilceAd ?? "",
            settlementName: settlement?.settlementName ?? tkgm?.mahalleAd ?? village.name,
            provincePlate: settlement?.provincePlate ?? 0,
            districtId: settlement?.districtId ?? 0,
            landAreaM2: area,
            parcelLabel: parcelLabel,
            priceEstimate: priceEstimate,
            grossAreaM2: residentialProperty?.grossArea ?? 135.0,
            monthlyRent: residentialProperty?.monthlyRentEstimate,
            rentalYieldYears: residentialProperty?.rentalYieldYears,
            roomCount: residentialProperty?.roomCount,
            buildingAge: residentialProperty?.buildingAge,
            createdAt: Date()
        )
    }

    @MainActor
    static func transferToFeasibility(
        coordinate: CLLocationCoordinate2D,
        village: Village,
        settlement: ResolvedSettlement?,
        tkgm: TKGMParcelResult?,
        geoParcel: GeoParcelInfo?,
        priceEstimate: PriceEstimate?,
        residentialProperty: ResidentialProperty? = nil
    ) {
        let handoff = build(
            coordinate: coordinate,
            village: village,
            settlement: settlement,
            tkgm: tkgm,
            geoParcel: geoParcel,
            priceEstimate: priceEstimate,
            residentialProperty: residentialProperty
        )
        publish(handoff)
        AppRouter.shared.openROI(at: coordinate)
    }
}
