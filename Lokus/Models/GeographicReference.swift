// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Statik coğrafi referans özelliği — değişmeyen doğal unsurlar.
struct GeographicFeature: Codable, Identifiable, Equatable {
    enum Category: String, Codable, CaseIterable {
        case coast
        case lake
        case river
        case stream
        case mountain
        case forest

        var displayName: String {
            switch self {
            case .coast: "Deniz / Kıyı"
            case .lake: "Göl"
            case .river: "Nehir"
            case .stream: "Dere / Çay"
            case .mountain: "Dağ"
            case .forest: "Orman"
            }
        }

        var icon: String {
            switch self {
            case .coast: "water.waves"
            case .lake: "drop.fill"
            case .river: "arrow.left.and.right.text.vertical"
            case .stream: "drop.triangle.fill"
            case .mountain: "mountain.2.fill"
            case .forest: "tree.fill"
            }
        }
    }

    let id: String
    let name: String
    let category: Category
    let lat: Double
    let lng: Double
    let radiusKm: Double?
    let subcategory: String?
    let region: String?
}

struct TurkeyGeographyIndex: Codable {
    let version: String
    let source: String
    let lastUpdated: String
    let featureCount: Int
    let features: [GeographicFeature]
}

/// Seçili konumdan bir coğrafi öğeye mesafe eşleşmesi.
struct GeographicProximityMatch: Identifiable, Equatable {
    let feature: GeographicFeature
    let distanceKm: Double
    let effectiveDistanceKm: Double

    var id: String { feature.id }
}

/// Kategori bazlı yakınlık raporu.
struct GeographicProximityReport: Equatable {
    let coordinateLat: Double
    let coordinateLng: Double
    let nearestByCategory: [GeographicFeature.Category: GeographicProximityMatch]
    let topMatches: [GeographicProximityMatch]
    let computedAt: Date

    func nearest(_ category: GeographicFeature.Category) -> GeographicProximityMatch? {
        nearestByCategory[category]
    }

    var nearestCoast: GeographicProximityMatch? { nearest(.coast) }
    var nearestLake: GeographicProximityMatch? { nearest(.lake) }
    var nearestRiver: GeographicProximityMatch? { nearest(.river) }
    var nearestStream: GeographicProximityMatch? { nearest(.stream) }
    var nearestMountain: GeographicProximityMatch? { nearest(.mountain) }
    var nearestForest: GeographicProximityMatch? { nearest(.forest) }
}

/// Satın alma kararını etkileyen faktör.
struct PurchaseDecisionFactor: Identifiable, Equatable {
    enum Sentiment: String, Equatable {
        case positive
        case neutral
        case caution
        case negative

        var label: String {
            switch self {
            case .positive: "Olumlu"
            case .neutral: "Nötr"
            case .caution: "Dikkat"
            case .negative: "Olumsuz"
            }
        }

        var tint: String {
            switch self {
            case .positive: "SuccessGreen"
            case .neutral: "TextSecondary"
            case .caution: "WarningAmber"
            case .negative: "DangerRed"
            }
        }
    }

    enum Group: String, Equatable, CaseIterable {
        case geography = "Coğrafya"
        case access = "Erişim"
        case risk = "Risk"
        case value = "Değer"
        case lifestyle = "Yaşam"
    }

    let id: String
    let title: String
    let summary: String
    let detail: String
    let sentiment: Sentiment
    let group: Group
    let icon: String
}
