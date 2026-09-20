// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

enum InvestmentRiskTone: String {
    case green
    case amber
    case red

    var colorName: String {
        switch self {
        case .green: "SuccessGreen"
        case .amber: "WarningAmber"
        case .red: "DangerRed"
        }
    }

    var label: String {
        switch self {
        case .green: "Düşük risk"
        case .amber: "Orta risk"
        case .red: "Yüksek risk"
        }
    }
}

struct InvestmentRiskSummary: Equatable {
    let tone: InvestmentRiskTone
    let headline: String
    let bullets: [String]
}

enum InvestmentRiskSummaryBuilder {
    static func build(
        nearestFaultKm: Double?,
        faultAssessment: EarthquakeRiskAssessment?,
        zoning: ZoningInfo?,
        geoZoning: GeoZoningInfo?,
        priceEstimate: PriceEstimate?,
        housePricePerM2: Double?
    ) -> InvestmentRiskSummary {
        var score = 0 // 0 = düşük risk, yüksek = kötü
        var bullets: [String] = []

        // Deprem
        let faultKm = faultAssessment?.effectiveDistanceKm ?? nearestFaultKm
        if let km = faultKm {
            let risk = faultAssessment?.adjustedRisk ?? RiskLevel.from(distanceKm: km)
            switch risk {
            case .high:
                score += 3
                bullets.append(String(format: "Deprem: yüksek — fay ~%.0f km (etkin mesafe)", km))
            case .medium:
                score += 2
                bullets.append(String(format: "Deprem: orta — fay ~%.0f km", km))
            case .low:
                score += 0
                bullets.append(String(format: "Deprem: görece düşük — fay ~%.0f km", km))
            }
        } else {
            score += 1
            bullets.append("Deprem: fay mesafesi bilinmiyor — resmi etüt önerilir")
        }

        // İmar
        let statusRaw = zoning?.status.rawValue ?? geoZoning?.yapilasmaTuru
        let kaks = zoning?.kaks ?? geoZoning?.kaks
        if let status = zoning?.status {
            switch status {
            case .undeveloped, .agricultural, .unplanned:
                score += 2
                bullets.append("İmar: \(status.rawValue) — yapılaşma kısıtı / belirsizlik")
            case .regionalPlan:
                score += 1
                bullets.append("İmar: \(status.shortLabel) — uzun vadeli vizyon")
            case .residential, .commercial, .implementationPlan, .masterPlan:
                score += 0
                let kaksText = kaks.map { String(format: "KAKS %.2f" , $0) } ?? "KAKS —"
                bullets.append("İmar: \(status.shortLabel) · \(kaksText)")
            }
        } else if let statusRaw, !statusRaw.isEmpty {
            score += 1
            bullets.append("İmar: \(statusRaw) — resmi plandan doğrulayın")
        } else {
            score += 2
            bullets.append("İmar: veri yok — belediye / TKGM doğrulaması şart")
        }

        // Fiyat
        let price = priceEstimate?.housePricePerM2 ?? housePricePerM2
        if let price, price > 0 {
            let confidence = priceEstimate?.confidence
            switch confidence {
            case .high:
                score += 0
                bullets.append("Fiyat: \(Int(price).formatted()) ₺/m² · yüksek güven")
            case .medium:
                score += 1
                bullets.append("Fiyat: \(Int(price).formatted()) ₺/m² · orta güven")
            case .low, .none:
                score += 2
                bullets.append("Fiyat: \(Int(price).formatted()) ₺/m² · düşük güven / tahmini")
            }
        } else {
            score += 2
            bullets.append("Fiyat: m² tahmini yok — piyasa karşılaştırması yapın")
        }

        let tone: InvestmentRiskTone
        let headline: String
        switch score {
        case 0...2:
            tone = .green
            headline = "Yatırım riski görece düşük"
        case 3...5:
            tone = .amber
            headline = "Yatırım riski orta — dikkatli ilerleyin"
        default:
            tone = .red
            headline = "Yatırım riski yüksek — doğrulama şart"
        }

        return InvestmentRiskSummary(
            tone: tone,
            headline: headline,
            bullets: Array(bullets.prefix(3))
        )
    }
}
