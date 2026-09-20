// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Seçili koordinattan statik coğrafi öğelere mesafe analizi.
enum GeographicProximityAnalyzer {
    /// Kategori başına arama yarıçapı (km). Çok dar olursa (eski 4 kıyı noktası gibi)
    /// yanlış deniz/dağ eşleşmeleri oluşuyordu; artık en yakını her zaman bulmak için geniş.
    private static let categoryMaxKm: [GeographicFeature.Category: Double] = [
        .coast: 350,
        .lake: 250,
        .river: 180,
        .stream: 80,
        .mountain: 250,
        .forest: 200,
    ]

    static func analyze(at coordinate: CLLocationCoordinate2D) -> GeographicProximityReport? {
        guard GeographicReferenceStore.isLoaded else { return nil }

        var nearestByCategory: [GeographicFeature.Category: GeographicProximityMatch] = [:]
        var allMatches: [GeographicProximityMatch] = []

        for category in GeographicFeature.Category.allCases {
            let features = GeographicReferenceStore.features(in: category)
            // Önce sınırsız en yakını bul; çok uzaksa yalnızca makul yarıçap içinde göster.
            let absoluteBest = nearestMatch(in: features, to: coordinate, maxKm: .infinity)
            let maxKm = categoryMaxKm[category] ?? 200
            let best: GeographicProximityMatch?
            if let absoluteBest, absoluteBest.effectiveDistanceKm <= maxKm {
                best = absoluteBest
            } else if let absoluteBest, category == .coast || category == .mountain {
                // Deniz/dağ her zaman gösterilsin — iç bölgelerde de anlamlı.
                best = absoluteBest
            } else {
                best = nearestMatch(in: features, to: coordinate, maxKm: maxKm)
            }
            guard let best else { continue }
            nearestByCategory[category] = best
            allMatches.append(best)
        }

        let topMatches = allMatches.sorted { $0.effectiveDistanceKm < $1.effectiveDistanceKm }.prefix(8).map { $0 }

        return GeographicProximityReport(
            coordinateLat: coordinate.latitude,
            coordinateLng: coordinate.longitude,
            nearestByCategory: nearestByCategory,
            topMatches: topMatches,
            computedAt: Date()
        )
    }

    static func terrainFeatures(from report: GeographicProximityReport) -> [TerrainProximityFeature] {
        var features: [TerrainProximityFeature] = []

        if let coast = report.nearestCoast {
            features.append(coastTerrainFeature(coast))
        }
        if let lake = report.nearestLake {
            features.append(lakeTerrainFeature(lake))
        }
        if let river = report.nearestRiver {
            features.append(riverTerrainFeature(river, title: "Nehirlere yakınlık"))
        }
        if let stream = report.nearestStream {
            features.append(riverTerrainFeature(stream, title: "Derelere / çaylara yakınlık"))
        }
        if let mountain = report.nearestMountain {
            features.append(mountainTerrainFeature(mountain))
        }
        if let forest = report.nearestForest {
            features.append(forestTerrainFeature(forest))
        }

        return features
    }

    private static func nearestMatch(
        in features: [GeographicFeature],
        to coordinate: CLLocationCoordinate2D,
        maxKm: Double
    ) -> GeographicProximityMatch? {
        var best: GeographicProximityMatch?
        for feature in features {
            let point = CLLocationCoordinate2D(latitude: feature.lat, longitude: feature.lng)
            let raw = GeoUtils.haversineDistance(from: coordinate, to: point)
            // Kıyı/deniz noktalarında nokta doğrudan kıyı çizgisidir; suni yarıçap çıkarımı yapılmaz.
            let effective = feature.category == .coast ? raw : max(0, raw - (feature.radiusKm ?? 0))
            guard effective <= maxKm else { continue }
            if best == nil || effective < best!.effectiveDistanceKm {
                best = GeographicProximityMatch(
                    feature: feature,
                    distanceKm: raw,
                    effectiveDistanceKm: effective
                )
            }
        }
        return best
    }

    private static func coastTerrainFeature(_ match: GeographicProximityMatch) -> TerrainProximityFeature {
        let km = match.effectiveDistanceKm
        let seaLabel = match.feature.subcategory.map { coastLabel(for: $0) } ?? match.feature.name
        return TerrainProximityFeature(
            id: "geo-coast-\(match.feature.id)",
            category: .sea,
            title: "Denize / kıyıya yakınlık",
            detail: "\(seaLabel) — \(formatKm(km)). \(seaCondition(km: km))",
            distanceKm: km,
            icon: "water.waves",
            isHighlight: km <= 3,
            certainty: .high
        )
    }

    private static func lakeTerrainFeature(_ match: GeographicProximityMatch) -> TerrainProximityFeature {
        let km = match.effectiveDistanceKm
        return TerrainProximityFeature(
            id: "geo-lake-\(match.feature.id)",
            category: .lake,
            title: "Göle yakınlık",
            detail: "\(match.feature.name) — \(formatKm(km)). \(lakeCondition(km: km))",
            distanceKm: km,
            icon: "drop.fill",
            isHighlight: km <= 3,
            certainty: .high
        )
    }

    private static func riverTerrainFeature(_ match: GeographicProximityMatch, title: String) -> TerrainProximityFeature {
        let km = match.effectiveDistanceKm
        let isStream = match.feature.category == .stream
        return TerrainProximityFeature(
            id: "geo-water-\(match.feature.id)",
            category: .river,
            title: title,
            detail: "\(match.feature.name) — \(formatKm(km)). \(isStream ? streamCondition(km: km) : riverCondition(km: km))",
            distanceKm: km,
            icon: isStream ? "drop.triangle.fill" : "arrow.left.and.right.text.vertical",
            isHighlight: km <= 1,
            certainty: .high
        )
    }

    private static func mountainTerrainFeature(_ match: GeographicProximityMatch) -> TerrainProximityFeature {
        let km = match.effectiveDistanceKm
        return TerrainProximityFeature(
            id: "geo-mountain-\(match.feature.id)",
            category: .mountain,
            title: "Dağlık alana yakınlık",
            detail: "\(match.feature.name) — \(formatKm(km)). \(mountainCondition(km: km))",
            distanceKm: km,
            icon: "mountain.2.fill",
            isHighlight: km <= 8,
            certainty: .high
        )
    }

    private static func forestTerrainFeature(_ match: GeographicProximityMatch) -> TerrainProximityFeature {
        let km = match.effectiveDistanceKm
        return TerrainProximityFeature(
            id: "geo-forest-\(match.feature.id)",
            category: .forest,
            title: "Orman / yeşil alana yakınlık",
            detail: "\(match.feature.name) — \(formatKm(km)). \(forestCondition(km: km))",
            distanceKm: km,
            icon: "tree.fill",
            isHighlight: km <= 4,
            certainty: .high
        )
    }

    private static func coastLabel(for subcategory: String) -> String {
        switch subcategory {
        case "black_sea": return "Karadeniz kıyısı"
        case "marmara": return "Marmara kıyısı"
        case "aegean": return "Ege kıyısı"
        case "mediterranean": return "Akdeniz kıyısı"
        default: return subcategory
        }
    }

    private static func formatKm(_ km: Double) -> String {
        km < 10 ? String(format: "%.1f km", km) : String(format: "%.0f km", km)
    }

    private static func seaCondition(km: Double) -> String {
        if km <= 0.5 { return "Kıyı bandına çok yakın — deniz etkisi yüksek" }
        if km <= 2 { return "Kıyı bandına yakın — manzara ve deniz etkisi güçlü" }
        if km <= 5 { return "Kıyıya erişilebilir mesafe — hafta sonu kullanımı uygun" }
        if km <= 15 { return "Kıyı bölgesine orta mesafe" }
        return "Kıyıdan uzak iç bölge"
    }

    private static func lakeCondition(km: Double) -> String {
        if km <= 2 { return "Göl çevresinde — su kaynağı ve manzara avantajı" }
        if km <= 8 { return "Göl bölgesine erişilebilir" }
        return "Göl bölgesinden uzak"
    }

    private static func riverCondition(km: Double) -> String {
        if km <= 1 { return "Nehir yakını — taşkın riski için resmi haritalara bakın" }
        if km <= 3 { return "Akarsu bölgesine yakın" }
        return "Nehir bölgesine orta mesafe"
    }

    private static func streamCondition(km: Double) -> String {
        if km <= 0.5 { return "Dere yatağı çok yakın — taşkın ve nem riski değerlendirilmeli" }
        if km <= 1.5 { return "Dere yakını — altyapı ve drenaj kontrolü önerilir" }
        return "Dere bölgesine erişilebilir mesafe"
    }

    private static func mountainCondition(km: Double) -> String {
        if km <= 5 { return "Dağlık arazi içinde — eğim ve manzara etkisi yüksek" }
        if km <= 15 { return "Dağlık çevre — relief etkisi orta" }
        return "Düz / alçak arazi baskın"
    }

    private static func forestCondition(km: Double) -> String {
        if km <= 1 { return "Orman etkisi güçlü — hava kalitesi avantajı" }
        if km <= 4 { return "Yeşil alan etkisi orta" }
        return "Kentsel bitki örtüsü baskın olabilir"
    }
}
