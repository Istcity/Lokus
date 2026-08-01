// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

struct LokusScoreComponent: Identifiable, Equatable {
    let id: String
    let title: String
    let score: Int
    let maxScore: Int
    let note: String
    let explanation: String
}

struct LokusScore: Equatable {
    let total: Int
    let grade: String
    let components: [LokusScoreComponent]

    var tint: String {
        if total >= 75 { return "SuccessGreen" }
        if total >= 50 { return "WarningAmber" }
        return "DangerRed"
    }
}

/// Konum için bileşik Lokus skoru (100 üzerinden).
enum LokusScoreService {
    static let maxTotal = 100

    static func compute(
        priceEstimate: PriceEstimate?,
        verification: LocationVerificationSummary?,
        infrastructure: Infrastructure?,
        nearestFaultKm: Double?,
        geographic: GeographicProximityReport? = nil,
        terrainFeatures: [TerrainProximityFeature] = []
    ) -> LokusScore {
        var components: [LokusScoreComponent] = []
        var total = 0

        let priceMax = 32
        let priceScore: Int
        switch priceEstimate?.confidence {
        case .high: priceScore = 32
        case .medium: priceScore = 22
        case .low, .none: priceScore = 11
        }
        components.append(LokusScoreComponent(
            id: "price",
            title: "Fiyat güveni",
            score: priceScore,
            maxScore: priceMax,
            note: priceEstimate?.confidence.rawValue ?? "Veri yok",
            explanation: "TCMB resmi m² fiyatı, ilçe çapası ve idari indeks kaynaklarının uyumuna göre hesaplanır. Yüksek güven, kaynakların birbirine yakın olduğunu gösterir."
        ))
        total += priceScore

        let verifyMax = 26
        let metricCount = max(verification?.metrics.count ?? 0, 1)
        let verifiedCount = verification?.verifiedCount ?? 0
        let envScore = min(Int((Double(verifiedCount) / Double(metricCount)) * Double(verifyMax)), verifyMax)
        components.append(LokusScoreComponent(
            id: "verification",
            title: "Veri teyidi",
            score: envScore,
            maxScore: verifyMax,
            note: "\(verifiedCount)/\(metricCount) alan teyitli",
            explanation: "Fiyat, iklim, deprem riski, yerleşim, parsel/imar ve anlık hava verilerinin çok kaynaklı doğrulama oranıdır. Detaylar Profil → Veri Teyidi bölümündedir."
        ))
        total += envScore

        let infraMax = 22
        var infraScore = 4
        if let infrastructure {
            infraScore = min(Int((Double(infrastructure.activeCount) / 7.0) * Double(infraMax)), infraMax)
        }
        components.append(LokusScoreComponent(
            id: "infra",
            title: "Altyapı",
            score: infraScore,
            maxScore: infraMax,
            note: infrastructure.map { "\($0.activeCount)/7 hizmet mevcut" } ?? "Tahmini",
            explanation: "Elektrik, su, doğalgaz, karayolu, fiber hat, toplu taşıma ve genişbant internet erişimine göre değerlendirilir. Her aktif hizmet puana katkı sağlar."
        ))
        total += infraScore

        let faultMax = 20
        var faultScore = 16
        let soil = EarthquakeRiskService.soilAssessment(
            geographic: geographic,
            terrainFeatures: terrainFeatures
        )
        let effectiveKm = EarthquakeRiskService.effectiveFaultDistanceKm(
            distanceKm: nearestFaultKm,
            geographic: geographic,
            terrainFeatures: terrainFeatures
        )
        if let km = effectiveKm {
            if km >= 120 { faultScore = 20 }
            else if km >= 100 { faultScore = 17 }
            else if km >= 75 { faultScore = 12 }
            else if km >= 50 { faultScore = 8 }
            else if km >= 20 { faultScore = 5 }
            else { faultScore = 2 }
        }
        let distanceNote: String = {
            guard let raw = nearestFaultKm, let effective = effectiveKm else { return "Bilinmiyor" }
            return String(
                format: "%.1f km · zemin %@ ×%.2f → etkin %.0f km",
                raw,
                soil.0.shortLabel,
                soil.1,
                effective
            )
        }()
        components.append(LokusScoreComponent(
            id: "fault",
            title: "Deprem riski",
            score: faultScore,
            maxScore: faultMax,
            note: distanceNote,
            explanation: "Aktif fay mesafesi ile coğrafi zemin çarpanı birleştirilir. Yumuşak/alüvyon zemin etkin mesafeyi kısaltır (risk artar); sert zemin azaltır. <50 km yüksek, 50–100 km orta, ≥100 km düşük."
        ))
        total += faultScore

        let grade: String
        switch total {
        case 80...: grade = "A"
        case 65..<80: grade = "B"
        case 50..<65: grade = "C"
        default: grade = "D"
        }

        return LokusScore(total: min(total, maxTotal), grade: grade, components: components)
    }
}
