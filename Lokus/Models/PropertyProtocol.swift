// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation
import CoreLocation

/// Tüm Lokus gayrimenkul modelleri için ortak taban protokolü
public protocol Property: Identifiable, Sendable {
    var id: UUID { get }
    var coordinate: CLLocationCoordinate2D { get }
    var price: Double { get }
    var locationName: String { get }
    var category: PropertyCategory { get }
    var formattedPrice: String { get }
}

public extension Property {
    var formattedPrice: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencySymbol = "₺"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: price)) ?? "₺\(Int(price))"
    }
}
