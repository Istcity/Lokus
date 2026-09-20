// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Türkiye coğrafi referans verisi — statik, uygulama içinde saklanır.
enum GeographicReferenceStore {
    private static let index: TurkeyGeographyIndex? = loadIndex()
    private static var featuresByCategory: [GeographicFeature.Category: [GeographicFeature]] = {
        guard let index else { return [:] }
        return Dictionary(grouping: index.features, by: \.category)
    }()

    static var isLoaded: Bool { index != nil }

    static var featureCount: Int { index?.featureCount ?? 0 }

    static func features(in category: GeographicFeature.Category) -> [GeographicFeature] {
        featuresByCategory[category] ?? []
    }

    static func allFeatures() -> [GeographicFeature] {
        index?.features ?? []
    }

    private static func loadIndex() -> TurkeyGeographyIndex? {
        // Bundle'daki zengin coğrafya setini tercih et; eski seyrek cache yanlış mesafe üretir.
        if let bundled = loadBundledGeography(), bundled.featureCount >= 80 {
            return bundled
        }
        if let data = VerifiedDataStore.shared.loadData(key: "turkey_geography"),
           let decoded = try? JSONDecoder().decode(TurkeyGeographyIndex.self, from: data),
           decoded.featureCount >= 80 {
            return decoded
        }
        if let bundled = loadBundledGeography() {
            return bundled
        }
        return loadLegacyWaterLandscape()
    }

    private static func loadBundledGeography() -> TurkeyGeographyIndex? {
        guard let url = Bundle.main.url(forResource: "turkey_geography", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(TurkeyGeographyIndex.self, from: data) else {
            return nil
        }
        return decoded
    }

    /// Geriye dönük: turkey_geography yoksa water_landscape'den dönüştür.
    private static func loadLegacyWaterLandscape() -> TurkeyGeographyIndex? {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "water_landscape",
            cacheKey: "water_landscape"
        ),
              let legacy = try? JSONDecoder().decode(WaterLandscapeIndex.self, from: data) else {
            return nil
        }

        var features: [GeographicFeature] = []
        var counter = 0
        func append(_ items: [WaterLandscapeIndex.PointFeature], category: GeographicFeature.Category) {
            for item in items {
                counter += 1
                features.append(
                    GeographicFeature(
                        id: "legacy-\(category.rawValue)-\(counter)",
                        name: item.name,
                        category: category,
                        lat: item.lat,
                        lng: item.lng,
                        radiusKm: item.radiusKm,
                        subcategory: nil,
                        region: nil
                    )
                )
            }
        }
        append(legacy.coastlineSamples, category: .coast)
        append(legacy.lakes, category: .lake)
        append(legacy.rivers, category: .river)
        append(legacy.mountainZones, category: .mountain)
        append(legacy.allForestZones, category: .forest)

        return TurkeyGeographyIndex(
            version: "legacy",
            source: "water_landscape legacy",
            lastUpdated: "legacy",
            featureCount: features.count,
            features: features
        )
    }
}
