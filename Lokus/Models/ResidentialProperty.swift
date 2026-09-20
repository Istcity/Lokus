// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation
import CoreLocation

/// Konut Gayrimenkul Modeli (Oda Sayısı, Yaş, Kira Getirisi ve Amortisman Yılı Odaklı)
public struct ResidentialProperty: Property, Equatable, Hashable, Sendable {
    public let id: UUID
    public let coordinate: CLLocationCoordinate2D
    public let price: Double
    public let locationName: String
    public let category: PropertyCategory = .residential

    // Konut Spesifik Alanlar
    public let roomCount: String         // Örn: "3+1", "2+1"
    public let buildingAge: Int          // Örn: 3 yıl
    public let rentalYieldYears: Double  // Amortisman süresi / Kira çarpanı yılı (örn: 16.5 yıl)
    public let monthlyRentEstimate: Double // Tahmini aylık kira getirisi (₺)
    public let grossArea: Double         // Brüt m²

    public init(
        id: UUID = UUID(),
        coordinate: CLLocationCoordinate2D,
        price: Double,
        locationName: String,
        roomCount: String,
        buildingAge: Int,
        rentalYieldYears: Double,
        monthlyRentEstimate: Double,
        grossArea: Double
    ) {
        self.id = id
        self.coordinate = coordinate
        self.price = price
        self.locationName = locationName
        self.roomCount = roomCount
        self.buildingAge = buildingAge
        self.rentalYieldYears = rentalYieldYears
        self.monthlyRentEstimate = monthlyRentEstimate
        self.grossArea = grossArea
    }

    public var unitPricePerM2: Double {
        grossArea > 0 ? (price / grossArea) : 0
    }

    public static func == (lhs: ResidentialProperty, rhs: ResidentialProperty) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
