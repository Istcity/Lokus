// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation
import CoreLocation

/// Arsa / Tarla Gayrimenkul Modeli (İmar Durumu, m² ve Ada/Parsel Odaklı)
public struct LandProperty: Property, Equatable, Hashable, Sendable {
    public let id: UUID
    public let coordinate: CLLocationCoordinate2D
    public let price: Double
    public let locationName: String
    public let category: PropertyCategory = .land

    // Arsa Spesifik Alanlar
    public let zoningStatus: ZoningStatus
    public let totalArea: Double         // Toplam alan (m²)
    public let parcelNumber: String      // Örn: "Ada 104 / Parsel 12"
    public let lastUpdatedDate: Date     // Son imar/kadastro teyit tarihi
    public let parcelPolygon: [CLLocationCoordinate2D]? // Parsel sınır poligonu

    public var unitPricePerM2: Double {
        totalArea > 0 ? price / totalArea : 0
    }

    public init(
        id: UUID = UUID(),
        coordinate: CLLocationCoordinate2D,
        price: Double,
        locationName: String,
        zoningStatus: ZoningStatus,
        totalArea: Double,
        parcelNumber: String,
        lastUpdatedDate: Date = Date(),
        parcelPolygon: [CLLocationCoordinate2D]? = nil
    ) {
        self.id = id
        self.coordinate = coordinate
        self.price = price
        self.locationName = locationName
        self.zoningStatus = zoningStatus
        self.totalArea = totalArea
        self.parcelNumber = parcelNumber
        self.lastUpdatedDate = lastUpdatedDate
        self.parcelPolygon = parcelPolygon
    }

    public static func == (lhs: LandProperty, rhs: LandProperty) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
