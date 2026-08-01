// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// İl düzeyinde iklim profili.
struct ClimateProfile: Codable, Equatable {
    let plateNumber: Int
    let name: String
    let climateType: String
    let summerDescription: String
    let winterDescription: String
    let annualPrecipitationMm: Int
    let avgSummerTempC: Double
    let avgWinterTempC: Double

    enum CodingKeys: String, CodingKey {
        case plateNumber, name, climateType, summerDescription, winterDescription
        case annualPrecipitationMm, avgSummerTempC, avgWinterTempC
    }
}

/// Çevresel / manzara özelliği.
struct LandscapeFeature: Identifiable, Equatable {
    enum Category: String {
        case sea, lake, river, mountain, climate, coast, forest
    }

    let id: String
    let category: Category
    let title: String
    let detail: String
    let icon: String
    let isHighlight: Bool
}

/// Arazi yapısı yakınlık özelliği — mesafe ve koşul metni.
struct TerrainProximityFeature: Identifiable, Equatable {
    enum Category: String, CaseIterable {
        case sea, lake, river, mountain, forest, urbanCenter, road, mall, hospital, school, transit, park, highVoltage

        var sectionTitle: String? {
            switch self {
            case .sea, .lake, .river: "Su ve kıyı"
            case .mountain, .forest: "Arazi ve bitki örtüsü"
            case .highVoltage: "Enerji altyapısı"
            case .road, .urbanCenter, .transit: "Ulaşım ve şehir"
            case .mall, .hospital, .school, .park: "Şehir imkanları"
            }
        }

        static var sectionOrder: [String] {
            ["Su ve kıyı", "Arazi ve bitki örtüsü", "Enerji altyapısı", "Ulaşım ve şehir", "Şehir imkanları"]
        }
    }

    enum Certainty: String, Equatable {
        case high, medium, low

        var label: String {
            switch self {
            case .high: "Yüksek güven"
            case .medium: "Orta güven"
            case .low: "Tahmini"
            }
        }
    }

    let id: String
    let category: Category
    let title: String
    let detail: String
    let distanceKm: Double?
    let icon: String
    let isHighlight: Bool
    let certainty: Certainty
}

/// 24 saatlik yağış uyarısı özeti.
struct PrecipitationAlert: Equatable {
    let hasAlert: Bool
    let maxPrecipitationMm: Double
    let maxProbabilityPercent: Int?
    let peakHour: Date?
    let summary: String
}

/// Seçili bölgenin iklim + coğrafi çevre özeti.
struct RegionEnvironmentProfile: Equatable {
    let climate: ClimateProfile
    let landscapeFeatures: [LandscapeFeature]
    var terrainProximityFeatures: [TerrainProximityFeature]
    let nearestCoastKm: Double?
    let nearestCoastName: String?
    var geographicProximity: GeographicProximityReport?
    var publicFacilities: PublicFacilityProximityReport?
    var purchaseDecisionFactors: [PurchaseDecisionFactor]
    var currentWeather: CurrentWeatherSnapshot?
    var precipitationAlert: PrecipitationAlert?
    var verification: LocationVerificationSummary?

    func with(currentWeather: CurrentWeatherSnapshot?) -> RegionEnvironmentProfile {
        var copy = self
        copy.currentWeather = currentWeather
        return copy
    }

    func with(precipitationAlert: PrecipitationAlert?) -> RegionEnvironmentProfile {
        var copy = self
        copy.precipitationAlert = precipitationAlert
        return copy
    }

    func with(verification: LocationVerificationSummary?) -> RegionEnvironmentProfile {
        var copy = self
        copy.verification = verification
        return copy
    }

    func with(terrainProximityFeatures: [TerrainProximityFeature]) -> RegionEnvironmentProfile {
        var copy = self
        copy.terrainProximityFeatures = terrainProximityFeatures
        return copy
    }

    func with(geographicProximity: GeographicProximityReport?) -> RegionEnvironmentProfile {
        var copy = self
        copy.geographicProximity = geographicProximity
        return copy
    }

    func with(purchaseDecisionFactors: [PurchaseDecisionFactor]) -> RegionEnvironmentProfile {
        var copy = self
        copy.purchaseDecisionFactors = purchaseDecisionFactors
        return copy
    }

    func with(publicFacilities: PublicFacilityProximityReport?) -> RegionEnvironmentProfile {
        var copy = self
        copy.publicFacilities = publicFacilities
        return copy
    }
}

struct ProvinceClimateIndex: Codable {
    let version: String
    let provinces: [ClimateProfile]
}

struct WaterLandscapeIndex: Codable {
    struct PointFeature: Codable {
        let name: String
        let lat: Double
        let lng: Double
        let radiusKm: Double?
    }

    let coastlineSamples: [PointFeature]
    let lakes: [PointFeature]
    let rivers: [PointFeature]
    let mountainZones: [PointFeature]
    let forestZones: [PointFeature]?

    var allForestZones: [PointFeature] {
        forestZones ?? []
    }
}
