// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Satın alma kararını etkileyen coğrafi ve çevresel faktörler.
enum PurchaseDecisionInsightsService {
    static func build(
        geographic: GeographicProximityReport?,
        infrastructure: Infrastructure?,
        poi: GeoPOIData?,
        priceEstimate: PriceEstimate?,
        zoning: ZoningInfo?,
        nearestFaultKm: Double?,
        climate: ClimateProfile?,
        urbanDistanceKm: Double?,
        publicFacilities: PublicFacilityProximityReport? = nil,
        terrainFeatures: [TerrainProximityFeature] = []
    ) -> [PurchaseDecisionFactor] {
        var factors: [PurchaseDecisionFactor] = []

        if let geographic {
            factors.append(contentsOf: geographicFactors(from: geographic))
        }
        factors.append(contentsOf: accessFactors(
            infrastructure: infrastructure,
            poi: poi,
            publicFacilities: publicFacilities,
            urbanDistanceKm: urbanDistanceKm
        ))
        factors.append(contentsOf: riskFactors(
            geographic: geographic,
            nearestFaultKm: nearestFaultKm,
            climate: climate,
            terrainFeatures: terrainFeatures
        ))
        factors.append(contentsOf: valueFactors(priceEstimate: priceEstimate, zoning: zoning))
        factors.append(contentsOf: lifestyleFactors(geographic: geographic, climate: climate, poi: poi))

        return factors.sorted { lhs, rhs in
            if lhs.group != rhs.group {
                return groupOrder(lhs.group) < groupOrder(rhs.group)
            }
            return sentimentOrder(lhs.sentiment) < sentimentOrder(rhs.sentiment)
        }
    }

    private static func groupOrder(_ group: PurchaseDecisionFactor.Group) -> Int {
        switch group {
        case .geography: 0
        case .access: 1
        case .lifestyle: 2
        case .value: 3
        case .risk: 4
        }
    }

    private static func sentimentOrder(_ sentiment: PurchaseDecisionFactor.Sentiment) -> Int {
        switch sentiment {
        case .positive: 0
        case .neutral: 1
        case .caution: 2
        case .negative: 3
        }
    }

    private static func geographicFactors(from report: GeographicProximityReport) -> [PurchaseDecisionFactor] {
        var items: [PurchaseDecisionFactor] = []

        if let coast = report.nearestCoast {
            let km = coast.effectiveDistanceKm
            let sentiment: PurchaseDecisionFactor.Sentiment
            let summary: String
            if km <= 2 {
                sentiment = .positive
                summary = "Kıyıya çok yakın — manzara primi ve turizm potansiyeli"
            } else if km <= 8 {
                sentiment = .positive
                summary = "Kıyı bölgesine yakın — deniz etkisi ve yaz kullanımı"
            } else if km <= 25 {
                sentiment = .neutral
                summary = "Kıyıya orta mesafe — günübirlik erişim mümkün"
            } else {
                sentiment = .neutral
                summary = "İç bölge konumu — kıyı primi sınırlı"
            }
            items.append(PurchaseDecisionFactor(
                id: "geo-coast",
                title: "Deniz / kıyı yakınlığı",
                summary: summary,
                detail: "\(coast.feature.name) — \(formatKm(km)). Tuzlu hava, nem ve rüzgâr etkisini değerlendirin.",
                sentiment: sentiment,
                group: .geography,
                icon: "water.waves"
            ))
        }

        if let lake = report.nearestLake, lake.effectiveDistanceKm <= 15 {
            let km = lake.effectiveDistanceKm
            items.append(PurchaseDecisionFactor(
                id: "geo-lake",
                title: "Göl yakınlığı",
                summary: km <= 3 ? "Göl manzarası ve rekreasyon avantajı" : "Göl bölgesine erişilebilir konum",
                detail: "\(lake.feature.name) — \(formatKm(km)). Su kaynağı ve görsel değer artışı sağlayabilir.",
                sentiment: km <= 5 ? .positive : .neutral,
                group: .geography,
                icon: "drop.fill"
            ))
        }

        if let river = report.nearestRiver, river.effectiveDistanceKm <= 5 {
            let km = river.effectiveDistanceKm
            items.append(PurchaseDecisionFactor(
                id: "geo-river",
                title: "Nehir / akarsu yakınlığı",
                summary: km <= 1 ? "Taşkın riski değerlendirilmeli" : "Su kaynağı yakını — sulama ve peyzaj avantajı",
                detail: "\(river.feature.name) — \(formatKm(km)). Resmi taşkın haritası ve imar çapı kontrol edilmeli.",
                sentiment: km <= 1 ? .caution : .neutral,
                group: .risk,
                icon: "arrow.left.and.right.text.vertical"
            ))
        }

        if let stream = report.nearestStream, stream.effectiveDistanceKm <= 2 {
            let km = stream.effectiveDistanceKm
            items.append(PurchaseDecisionFactor(
                id: "geo-stream",
                title: "Dere yatağı yakınlığı",
                summary: km <= 0.8 ? "Dere yatağı çok yakın — drenaj ve taşkın riski" : "Dere bölgesine yakın",
                detail: "\(stream.feature.name) — \(formatKm(km)). Bodrum nem, altyapı ve heyelan açısından saha kontrolü önerilir.",
                sentiment: km <= 0.8 ? .caution : .neutral,
                group: .risk,
                icon: "drop.triangle.fill"
            ))
        }

        if let mountain = report.nearestMountain, mountain.effectiveDistanceKm <= 20 {
            let km = mountain.effectiveDistanceKm
            items.append(PurchaseDecisionFactor(
                id: "geo-mountain",
                title: "Dağlık arazi etkisi",
                summary: km <= 8 ? "Manzara avantajı — eğim ve yapı maliyeti artabilir" : "Dağlık çevre — iklim ve manzara etkisi",
                detail: "\(mountain.feature.name) — \(formatKm(km)). Eğimli arazide temel ve istinat duvarı maliyetini hesaba katın.",
                sentiment: km <= 8 ? .neutral : .neutral,
                group: .geography,
                icon: "mountain.2.fill"
            ))
        }

        if let forest = report.nearestForest, forest.effectiveDistanceKm <= 10 {
            let km = forest.effectiveDistanceKm
            items.append(PurchaseDecisionFactor(
                id: "geo-forest",
                title: "Orman / yeşil alan",
                summary: km <= 3 ? "Hava kalitesi ve doğa erişimi güçlü" : "Yeşil çevre etkisi orta düzeyde",
                detail: "\(forest.feature.name) — \(formatKm(km)). Yaz yangın riski ve haşere yoğunluğu mevsimsel değerlendirilmeli.",
                sentiment: km <= 4 ? .positive : .neutral,
                group: .lifestyle,
                icon: "tree.fill"
            ))
        }

        return items
    }

    private static func accessFactors(
        infrastructure: Infrastructure?,
        poi: GeoPOIData?,
        publicFacilities: PublicFacilityProximityReport?,
        urbanDistanceKm: Double?
    ) -> [PurchaseDecisionFactor] {
        var items: [PurchaseDecisionFactor] = []

        if let infra = infrastructure {
            let ratio = Double(infra.activeCount) / 7.0
            items.append(PurchaseDecisionFactor(
                id: "access-infra",
                title: "Altyapı erişimi",
                summary: ratio >= 0.7 ? "Güçlü altyapı — günlük yaşam kolaylığı" : "Kısmi altyapı — eksik kalemler maliyet doğurabilir",
                detail: "\(infra.activeCount)/7 hizmet mevcut. Elektrik, su, doğalgaz, yol, internet, toplu taşıma ve fiber değerlendirildi.",
                sentiment: ratio >= 0.7 ? .positive : (ratio >= 0.4 ? .neutral : .caution),
                group: .access,
                icon: "bolt.fill"
            ))
        }

        if let km = urbanDistanceKm {
            items.append(PurchaseDecisionFactor(
                id: "access-urban",
                title: "Şehir merkezine mesafe",
                summary: km <= 5 ? "Merkeze yakın — hizmetlere kolay erişim" : (km <= 15 ? "Banliyö konumu — denge" : "Kırsal eğilim — araç kullanımı gerekir"),
                detail: "İlçe merkezine \(formatKm(km)). Okul, sağlık, AVM ve iş merkezlerine erişim süresini hesaplayın.",
                sentiment: km <= 8 ? .positive : .neutral,
                group: .access,
                icon: "building.2.fill"
            ))
        }

        if let report = publicFacilities, let hospital = report.nearestHospital, hospital.distanceKm <= 25 {
            items.append(PurchaseDecisionFactor(
                id: "access-hospital",
                title: "Sağlık erişimi",
                summary: hospital.distanceKm <= 2 ? "Hastaneye yakın — acil durum avantajı" : "Sağlık hizmetine erişilebilir mesafe",
                detail: "\(hospital.facility.name) — \(formatKm(hospital.distanceKm)).",
                sentiment: hospital.distanceKm <= 3 ? .positive : .neutral,
                group: .access,
                icon: "cross.case.fill"
            ))
        } else if let poi, let hospital = poi.hastaneler.min(by: { $0.distanceM < $1.distanceM }), hospital.distanceM <= 5000 {
            let km = Double(hospital.distanceM) / 1000.0
            items.append(PurchaseDecisionFactor(
                id: "access-hospital",
                title: "Sağlık erişimi",
                summary: km <= 2 ? "Hastaneye yakın — acil durum avantajı" : "Sağlık hizmetine orta mesafe",
                detail: "\(hospital.name) — \(formatKm(km)).",
                sentiment: km <= 3 ? .positive : .neutral,
                group: .access,
                icon: "cross.case.fill"
            ))
        }

        if let report = publicFacilities, let school = report.nearestSchool, school.distanceKm <= 12 {
            items.append(PurchaseDecisionFactor(
                id: "access-school",
                title: "Eğitim erişimi",
                summary: school.distanceKm <= 1.5 ? "Okula yakın — aile alıcıları için artı" : "Okul bölgesine erişilebilir",
                detail: "\(school.facility.name) — \(formatKm(school.distanceKm)).",
                sentiment: school.distanceKm <= 2 ? .positive : .neutral,
                group: .access,
                icon: "graduationcap.fill"
            ))
        } else if let poi, let school = poi.okullar.min(by: { $0.distanceM < $1.distanceM }), school.distanceM <= 4000 {
            let km = Double(school.distanceM) / 1000.0
            items.append(PurchaseDecisionFactor(
                id: "access-school",
                title: "Eğitim erişimi",
                summary: km <= 1.5 ? "Okula yakın — aile alıcıları için artı" : "Okul bölgesine erişilebilir",
                detail: "\(school.name) — \(formatKm(km)).",
                sentiment: km <= 2 ? .positive : .neutral,
                group: .access,
                icon: "graduationcap.fill"
            ))
        }

        return items
    }

    private static func riskFactors(
        geographic: GeographicProximityReport?,
        nearestFaultKm: Double?,
        climate: ClimateProfile?,
        terrainFeatures: [TerrainProximityFeature] = []
    ) -> [PurchaseDecisionFactor] {
        var items: [PurchaseDecisionFactor] = []

        if let km = nearestFaultKm {
            let (soilClass, multiplier, soilFactors) = EarthquakeRiskService.soilAssessment(
                geographic: geographic,
                terrainFeatures: terrainFeatures
            )
            let effective = max(0.1, km / multiplier)
            let base = RiskLevel.from(distanceKm: km)
            let adjusted = RiskLevel.from(distanceKm: effective)

            let sentiment: PurchaseDecisionFactor.Sentiment
            let summary: String
            switch adjusted {
            case .low:
                sentiment = .positive
                summary = "Birleşik deprem riski düşük (etkin ≥100 km)"
            case .medium:
                sentiment = .caution
                summary = "Birleşik deprem riski orta — yapı denetimi ve zemin etüdü önemli"
            case .high:
                sentiment = .negative
                if km < 20 {
                    summary = "Aktif faya yakın + zemin etkisi — yüksek deprem riski"
                } else {
                    summary = "Birleşik deprem riski yüksek — zemin etüdü şart"
                }
            }

            let soilNote = soilFactors.first.map { " · \($0)" } ?? ""
            let riskShift = base != adjusted
                ? String(format: " Fay tabanı %@ → zeminle %@.", base.rawValue, adjusted.rawValue)
                : String(format: " Birleşik risk: %@.", adjusted.rawValue)

            items.append(PurchaseDecisionFactor(
                id: "risk-fault",
                title: "Deprem riski",
                summary: summary,
                detail: String(
                    format: "Fay %.1f km · zemin %@ (×%.2f) · etkin %.0f km.%@%@",
                    km,
                    soilClass.shortLabel,
                    multiplier,
                    effective,
                    riskShift,
                    soilNote
                ),
                sentiment: sentiment,
                group: .risk,
                icon: "waveform.path.ecg"
            ))
        }

        if let climate, climate.avgSummerTempC >= 32 {
            items.append(PurchaseDecisionFactor(
                id: "risk-heat",
                title: "Yaz sıcaklığı / iklim maliyeti",
                summary: "Sıcak yaz — soğutma (klima) maliyeti yüksek olabilir",
                detail: "Ortalama yaz sıcaklığı \(Int(climate.avgSummerTempC))°C. Enerji giderini kira/getiri hesabına ekleyin.",
                sentiment: .caution,
                group: .risk,
                icon: "sun.max.fill"
            ))
        }

        if let climate, climate.annualPrecipitationMm >= 900 {
            items.append(PurchaseDecisionFactor(
                id: "risk-rain",
                title: "Yağışlı iklim",
                summary: "Yüksek yağış — izolasyon ve drenaj önemli",
                detail: "Yıllık \(climate.annualPrecipitationMm) mm yağış. Nem, küf ve su yalıtımı maliyetlerini değerlendirin.",
                sentiment: .caution,
                group: .risk,
                icon: "cloud.rain.fill"
            ))
        }

        return items
    }

    private static func valueFactors(priceEstimate: PriceEstimate?, zoning: ZoningInfo?) -> [PurchaseDecisionFactor] {
        var items: [PurchaseDecisionFactor] = []

        if let price = priceEstimate {
            let sentiment: PurchaseDecisionFactor.Sentiment
            switch price.confidence {
            case .high: sentiment = .positive
            case .medium: sentiment = .neutral
            case .low: sentiment = .caution
            }
            items.append(PurchaseDecisionFactor(
                id: "value-price",
                title: "Fiyat güvenilirliği",
                summary: "Tahmini konut m²: \(price.housePricePerM2.formatted()) ₺ — güven: \(price.confidence.rawValue)",
                detail: "Aralık \(price.lowHousePricePerM2.formatted())–\(price.highHousePricePerM2.formatted()) ₺/m². \(price.methodologyNote)",
                sentiment: sentiment,
                group: .value,
                icon: "banknote.fill"
            ))
        }

        if let zoning, zoning.kaks >= 1.2 {
            items.append(PurchaseDecisionFactor(
                id: "value-zoning",
                title: "İmar yoğunluğu (KAKS)",
                summary: "Yüksek KAKS — kat karşılığı veya yoğun yapılaşma potansiyeli",
                detail: "KAKS \(String(format: "%.2f", zoning.kaks)). Resmi imar durumunu belediyeden doğrulayın.",
                sentiment: .positive,
                group: .value,
                icon: "building.2"
            ))
        }

        return items
    }

    private static func lifestyleFactors(
        geographic: GeographicProximityReport?,
        climate: ClimateProfile?,
        poi: GeoPOIData?
    ) -> [PurchaseDecisionFactor] {
        var items: [PurchaseDecisionFactor] = []

        if let coast = geographic?.nearestCoast, coast.effectiveDistanceKm <= 5 {
            items.append(PurchaseDecisionFactor(
                id: "life-coast",
                title: "Kıyı yaşam tarzı",
                summary: "Denize yakın konum — tatil kiralama ve yazlık talebi potansiyeli",
                detail: "Kısa mesafe kıyı erişimi, Airbnb/ yazlık piyasasında talep artışı sağlayabilir.",
                sentiment: .positive,
                group: .lifestyle,
                icon: "sailboat.fill"
            ))
        }

        if let park = poi?.parklar.min(by: { $0.distanceM < $1.distanceM }), park.distanceM <= 1500 {
            items.append(PurchaseDecisionFactor(
                id: "life-park",
                title: "Yeşil alan erişimi",
                summary: "Park yakını — aileler ve yaşam kalitesi açısından artı",
                detail: "\(park.name) — \(formatKm(Double(park.distanceM) / 1000)).",
                sentiment: .positive,
                group: .lifestyle,
                icon: "leaf.fill"
            ))
        }

        if let climate, climate.avgWinterTempC <= 3 {
            items.append(PurchaseDecisionFactor(
                id: "life-winter",
                title: "Soğuk kış iklimi",
                summary: "Sert kış — ısıtma maliyeti ve kar yağışı planlanmalı",
                detail: "Ortalama kış \(Int(climate.avgWinterTempC))°C.",
                sentiment: .neutral,
                group: .lifestyle,
                icon: "snowflake"
            ))
        }

        return items
    }

    private static func formatKm(_ km: Double) -> String {
        km < 10 ? String(format: "%.1f km", km) : String(format: "%.0f km", km)
    }
}
