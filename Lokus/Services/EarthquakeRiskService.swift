// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Zemin sınıfı tahmini — resmi etüt yerine geçmez; coğrafi yakınlıktan türetilir.
enum SoilRiskClass: String, Equatable {
    case firm = "Sert / kaya eğilimli"
    case medium = "Orta sertlik"
    case soft = "Yumuşak / sediment"
    case verySoft = "Çok yumuşak / alüvyon"

    var shortLabel: String {
        switch self {
        case .firm: "Sert"
        case .medium: "Orta"
        case .soft: "Yumuşak"
        case .verySoft: "Alüvyon"
        }
    }

    /// Fay mesafesine uygulanan risk çarpanı (>1 riski artırır).
    var multiplier: Double {
        switch self {
        case .firm: 0.88
        case .medium: 1.0
        case .soft: 1.28
        case .verySoft: 1.45
        }
    }
}

/// Fay mesafesi + zemin çarpanı ile birleşik deprem riski.
struct EarthquakeRiskAssessment: Equatable {
    let faultName: String
    let faultSystem: String
    let faultMagnitude: String
    let faultDescription: String
    let distanceKm: Double
    let soilClass: SoilRiskClass
    let soilMultiplier: Double
    let soilFactors: [String]
    let effectiveDistanceKm: Double
    let baseRisk: RiskLevel
    let adjustedRisk: RiskLevel
    let advisory: String
    let faultAnalysis: FaultProximityReport?

    var soilSummary: String {
        if soilFactors.isEmpty {
            return "\(soilClass.rawValue) (çarpan ×\(String(format: "%.2f", soilMultiplier)))"
        }
        return "\(soilClass.rawValue) · \(soilFactors.joined(separator: "; "))"
    }
}

enum EarthquakeRiskService {
    /// Coğrafi yakınlıktan zemin sınıfı ve çarpan üretir.
    static func soilAssessment(
        geographic: GeographicProximityReport?,
        terrainFeatures: [TerrainProximityFeature] = []
    ) -> (SoilRiskClass, Double, [String]) {
        var score = 0.0
        var factors: [String] = []

        if let stream = geographic?.nearestStream, stream.effectiveDistanceKm <= 3 {
            score += 2.2
            factors.append(String(format: "Dere/çay ~%.1f km — alüvyon/yumuşak zemin eğilimi", stream.effectiveDistanceKm))
        } else if let river = geographic?.nearestRiver, river.effectiveDistanceKm <= 8 {
            score += river.effectiveDistanceKm <= 3 ? 2.0 : 1.4
            factors.append(String(format: "Nehir ~%.1f km — alüvyon zemin etkisi", river.effectiveDistanceKm))
        }

        if let coast = geographic?.nearestCoast, coast.effectiveDistanceKm <= 5 {
            score += coast.effectiveDistanceKm <= 2 ? 1.6 : 1.1
            factors.append(String(format: "Kıyı ~%.1f km — sediment/zayıf zemin", coast.effectiveDistanceKm))
        } else if let lake = geographic?.nearestLake, lake.effectiveDistanceKm <= 5 {
            score += 1.0
            factors.append(String(format: "Göl ~%.1f km — gevşek zemin eğilimi", lake.effectiveDistanceKm))
        }

        if let mountain = geographic?.nearestMountain, mountain.effectiveDistanceKm <= 12 {
            score -= mountain.effectiveDistanceKm <= 5 ? 1.4 : 0.8
            factors.append(String(format: "Dağlık alan ~%.1f km — daha sert zemin eğilimi", mountain.effectiveDistanceKm))
        }

        // Arazi kartındaki vurgu satırları (dere yatağı vb.)
        for feature in terrainFeatures where feature.isHighlight {
            if feature.category == .river || feature.id.contains("river") || feature.id.contains("stream") {
                score += 0.4
            }
        }

        let soilClass: SoilRiskClass
        switch score {
        case ..<(-0.4): soilClass = .firm
        case ..<0.8: soilClass = .medium
        case ..<1.8: soilClass = .soft
        default: soilClass = .verySoft
        }

        if factors.isEmpty {
            factors.append("Bölgesel coğrafyadan orta zemin varsayımı")
        }

        return (soilClass, soilClass.multiplier, Array(factors.prefix(3)))
    }

    /// Fay + zemin birleşik risk değerlendirmesi.
    static func assess(
        distanceKm: Double,
        fault: FaultLine,
        faultAnalysis: FaultProximityReport?,
        geographic: GeographicProximityReport?,
        terrainFeatures: [TerrainProximityFeature] = []
    ) -> EarthquakeRiskAssessment {
        let (soilClass, multiplier, factors) = soilAssessment(
            geographic: geographic,
            terrainFeatures: terrainFeatures
        )
        let base = RiskLevel.from(distanceKm: distanceKm)
        let effective = max(0.1, distanceKm / multiplier)
        let adjusted = RiskLevel.from(distanceKm: effective)

        let advisory = combinedAdvisory(
            distanceKm: distanceKm,
            effectiveKm: effective,
            base: base,
            adjusted: adjusted,
            soilClass: soilClass,
            fault: fault
        )

        return EarthquakeRiskAssessment(
            faultName: fault.name,
            faultSystem: fault.systemLabel,
            faultMagnitude: fault.magnitude,
            faultDescription: fault.description,
            distanceKm: distanceKm,
            soilClass: soilClass,
            soilMultiplier: multiplier,
            soilFactors: factors,
            effectiveDistanceKm: effective,
            baseRisk: base,
            adjustedRisk: adjusted,
            advisory: advisory,
            faultAnalysis: faultAnalysis
        )
    }

    /// Lokus Skoru bileşeni için etkili mesafe (zemin çarpanlı).
    static func effectiveFaultDistanceKm(
        distanceKm: Double?,
        geographic: GeographicProximityReport?,
        terrainFeatures: [TerrainProximityFeature] = []
    ) -> Double? {
        guard let distanceKm else { return nil }
        let (_, multiplier, _) = soilAssessment(geographic: geographic, terrainFeatures: terrainFeatures)
        return max(0.1, distanceKm / multiplier)
    }

    private static func combinedAdvisory(
        distanceKm: Double,
        effectiveKm: Double,
        base: RiskLevel,
        adjusted: RiskLevel,
        soilClass: SoilRiskClass,
        fault: FaultLine
    ) -> String {
        let distanceBit: String
        if distanceKm < 5 {
            distanceBit = "\(fault.systemLabel) çok yakın (\(String(format: "%.1f", distanceKm)) km)"
        } else if distanceKm < 50 {
            distanceBit = "Aktif fay etkisi bandı (\(String(format: "%.0f", distanceKm)) km)"
        } else if distanceKm < 100 {
            distanceBit = "Orta mesafe fay (\(String(format: "%.0f", distanceKm)) km)"
        } else {
            distanceBit = "Faydan uzak (\(String(format: "%.0f", distanceKm)) km)"
        }

        let soilBit = "Zemin: \(soilClass.shortLabel) (×\(String(format: "%.2f", soilClass.multiplier)))"
        let riskBit: String
        if adjusted != base {
            riskBit = "Fay riski \(base.rawValue) → zeminle \(adjusted.rawValue) (etkin \(String(format: "%.0f", effectiveKm)) km)"
        } else {
            riskBit = "Birleşik risk: \(adjusted.rawValue)"
        }

        return "\(distanceBit). \(soilBit). \(riskBit). Resmi zemin etüdü yerine geçmez."
    }
}
