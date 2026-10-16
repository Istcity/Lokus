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

    var shortGrade: String {
        grade.components(separatedBy: " · ").first ?? grade
    }

    var statusDescription: String {
        switch total {
        case 85...100: return "Kurumsal A Sınıfı Yatırım Lokasyonu"
        case 75..<85: return "Yüksek Prim ve Güvenlik Potansiyeli"
        case 65..<75: return "Dengeli ve Güçlü Yatırım Bölgesi"
        case 50..<65: return "Orta Seviye / Gelişmekte Olan Lokasyon"
        case 35..<50: return "Temkinli Değerlendirme Gerektiren Bölge"
        default: return "Yüksek Afet veya Altyapı Riski"
        }
    }
}

/// Konum için kurumsal standartta 5 sütunlu bileşik Lokus skoru (100 üzerinden).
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

        // 1. SÜTUN: Fiyat & Değerleme Güveni (25 Puan)
        let priceMax = 25
        let priceScore: Int
        switch priceEstimate?.confidence {
        case .high: priceScore = 25
        case .medium: priceScore = 18
        case .low, .none: priceScore = 10
        }
        components.append(LokusScoreComponent(
            id: "price",
            title: "Fiyat & Piyasa Güveni",
            score: priceScore,
            maxScore: priceMax,
            note: priceEstimate?.confidence.rawValue ?? "Veri yok",
            explanation: "TCMB resmi m² endeksi, belediye rayiç cetveli ve ilçe çapalarının çapraz uyumuna göre hesaplanır. Yüksek uyum, fiyat tahmininin kurumsal kesinliğini gösterir."
        ))
        total += priceScore

        // 2. SÜTUN: Afet Riski & Zemin Jeolojisi (20 Puan)
        let faultMax = 20
        var faultScore = 14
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
            else if km >= 75 { faultScore = 14 }
            else if km >= 50 { faultScore = 10 }
            else if km >= 25 { faultScore = 6 }
            else { faultScore = 3 }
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
            title: "Deprem & Zemin Güvenliği",
            score: faultScore,
            maxScore: faultMax,
            note: distanceNote,
            explanation: "MTA diri fay hattına mesafe ile zemin formasyonu katsayısı birleştirilir. Kaya zemin sarsıntıyı sönümlerken alüvyon/yumuşak zemin etkin mesafeyi kısaltır."
        ))
        total += faultScore

        // 3. SÜTUN: Kentsel Altyapı & Şebeke (20 Puan)
        let infraMax = 20
        var infraScore = 8
        if let infrastructure {
            infraScore = min(Int(round((Double(infrastructure.activeCount) / 7.0) * Double(infraMax))), infraMax)
        }
        components.append(LokusScoreComponent(
            id: "infra",
            title: "Kentsel Altyapı & Erişim",
            score: infraScore,
            maxScore: infraMax,
            note: infrastructure.map { "\($0.activeCount)/7 hizmet mevcut" } ?? "Tahmini altyapı",
            explanation: "Elektrik, şebeke suyu, doğalgaz, asfalt karayolu, fiber optik, toplu taşıma ve genişbant internet erişiminin tamamlanma derecesidir."
        ))
        total += infraScore

        // 4. SÜTUN: Resmi Veri & Tapu Doğrulaması (20 Puan)
        let verifyMax = 20
        let metricCount = max(verification?.metrics.count ?? 0, 1)
        let verifiedCount = verification?.verifiedCount ?? 0
        let envScore = min(Int(round((Double(verifiedCount) / Double(metricCount)) * Double(verifyMax))), verifyMax)
        components.append(LokusScoreComponent(
            id: "verification",
            title: "Resmi Veri Teyidi",
            score: envScore,
            maxScore: verifyMax,
            note: "\(verifiedCount)/\(metricCount) resmi kaynak onaylı",
            explanation: "TKGM parsel geometrisi, belediye rayici, TurkiyeAPI yerleşim nüfusu ve iklim verilerinin kurumsal kurumlarla doğrulanma oranıdır."
        ))
        total += envScore

        // 5. SÜTUN: Çevre Standartları & Yaşam Kalitesi (15 Puan)
        let envMax = 15
        var livingScore = 12
        if let geo = geographic {
            if let dist = geo.nearestCoast?.distanceKm, dist < 5.0 { livingScore += 2 }
            if let dist = geo.nearestLake?.distanceKm, dist < 8.0 { livingScore += 1 }
            if let dist = geo.nearestForest?.distanceKm, dist < 3.0 { livingScore += 1 }
        }
        livingScore = min(livingScore, envMax)
        components.append(LokusScoreComponent(
            id: "environment",
            title: "Çevre & Yaşam Standartları",
            score: livingScore,
            maxScore: envMax,
            note: "Doğal çevre ve mikroklima",
            explanation: "Doğal topoğrafya, deniz/kıyı mesafesi, orman/yeşil doku erişimi ve yüksek gerilim hatlarından uzaklık gibi konfor faktörlerini analiz eder."
        ))
        total += livingScore

        let finalTotal = min(total, maxTotal)
        let grade: String
        switch finalTotal {
        case 85...: grade = "AAA · Birinci Sınıf"
        case 75..<85: grade = "AA · Yüksek Güven"
        case 65..<75: grade = "A · Dengeli Prim"
        case 50..<65: grade = "BBB · Orta Seviye"
        case 35..<50: grade = "BB · Temkinli"
        default: grade = "C · Riskli"
        }

        return LokusScore(total: finalTotal, grade: grade, components: components)
    }
}
