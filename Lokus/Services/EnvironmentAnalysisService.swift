// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// İklim ve çevresel manzara analizi.
enum EnvironmentAnalysisService {
    private static let climateCache: [String: ClimateProfile] = loadClimateIndex()
    private static let waterIndex: WaterLandscapeIndex? = loadWaterIndex()
    private static let districtCenterIndex: [String: DistrictCenter] = loadDistrictCenters()

    private struct DistrictCenter: Codable {
        let lat: Double
        let lng: Double
        let label: String
    }

    private struct DistrictCenterIndex: Codable {
        let centers: [String: DistrictCenter]
    }

    static func analyze(
        coordinate: CLLocationCoordinate2D,
        provinceName: String,
        districtName: String,
        poi: GeoPOIData? = nil,
        infrastructure: GeoInfrastructureData? = nil
    ) -> RegionEnvironmentProfile {
        let geoReport = GeographicProximityAnalyzer.analyze(at: coordinate)
        let facilityReport = PublicFacilityProximityAnalyzer.analyze(
            at: coordinate,
            provinceName: provinceName,
            districtName: districtName
        )
        let climate = climate(for: provinceName)
        let landscape = landscapeFeatures(at: coordinate, climate: climate, districtName: districtName, geoReport: geoReport)
        let terrain = analyzeTerrainProximity(
            coordinate: coordinate,
            provinceName: provinceName,
            districtName: districtName,
            poi: poi,
            infrastructure: infrastructure,
            geoReport: geoReport,
            facilityReport: facilityReport
        )
        let (coastKm, coastName) = nearestCoast(from: geoReport, coordinate: coordinate)
        var profile = RegionEnvironmentProfile(
            climate: climate,
            landscapeFeatures: landscape,
            terrainProximityFeatures: terrain,
            nearestCoastKm: coastKm,
            nearestCoastName: coastName,
            geographicProximity: geoReport,
            purchaseDecisionFactors: []
        )
        return profile.with(publicFacilities: facilityReport)
    }

    /// Coğrafi arazi yakınlık analizi — su, dağ, orman, şehir ve POI.
    static func analyzeTerrainProximity(
        coordinate: CLLocationCoordinate2D,
        provinceName: String,
        districtName: String,
        poi: GeoPOIData?,
        infrastructure: GeoInfrastructureData?,
        geoReport: GeographicProximityReport? = nil,
        facilityReport: PublicFacilityProximityReport? = nil
    ) -> [TerrainProximityFeature] {
        let hasPublicTransport = infrastructure?.topluTasima == true
        var features: [TerrainProximityFeature] = []

        let report = geoReport ?? GeographicProximityAnalyzer.analyze(at: coordinate)
        if let report {
            features.append(contentsOf: GeographicProximityAnalyzer.terrainFeatures(from: report))
        } else {
            features.append(waterProximity(at: coordinate, category: .sea))
            features.append(waterProximity(at: coordinate, category: .lake))
            features.append(waterProximity(at: coordinate, category: .river))
            features.append(landformProximity(at: coordinate, category: .mountain))
            features.append(forestProximity(at: coordinate, districtName: districtName, poi: poi))
        }

        features.append(urbanProximity(
            at: coordinate,
            provinceName: provinceName,
            districtName: districtName
        ))
        features.append(roadProximity(infrastructure: infrastructure))

        if let facilityReport {
            features.append(contentsOf: PublicFacilityProximityAnalyzer.terrainFeatures(from: facilityReport))
            if let poi {
                features.append(poiProximity(poi: poi, category: .mall, items: mallCandidates(from: poi.marketler)))
                features.append(poiProximity(poi: poi, category: .park, items: poi.parklar))
                if hasPublicTransport {
                    features.append(poiProximity(poi: poi, category: .transit, items: poi.duraklar))
                } else {
                    features.append(transitUnavailableFeature())
                }
            } else if hasPublicTransport {
                features.append(estimatedUrbanAmenity(category: .mall, districtName: districtName))
                features.append(estimatedUrbanAmenity(category: .park, districtName: districtName))
                features.append(estimatedUrbanAmenity(category: .transit, districtName: districtName))
            } else {
                features.append(estimatedUrbanAmenity(category: .mall, districtName: districtName))
                features.append(estimatedUrbanAmenity(category: .park, districtName: districtName))
                features.append(transitUnavailableFeature())
            }
        } else if let poi {
            features.append(poiProximity(poi: poi, category: .hospital, items: poi.hastaneler))
            features.append(poiProximity(poi: poi, category: .mall, items: mallCandidates(from: poi.marketler)))
            features.append(poiProximity(poi: poi, category: .school, items: poi.okullar))
            features.append(poiProximity(poi: poi, category: .park, items: poi.parklar))
            if hasPublicTransport {
                features.append(poiProximity(poi: poi, category: .transit, items: poi.duraklar))
            } else {
                features.append(transitUnavailableFeature())
            }
        } else if hasPublicTransport {
            features.append(estimatedUrbanAmenity(category: .hospital, districtName: districtName))
            features.append(estimatedUrbanAmenity(category: .mall, districtName: districtName))
            features.append(estimatedUrbanAmenity(category: .school, districtName: districtName))
            features.append(estimatedUrbanAmenity(category: .park, districtName: districtName))
            features.append(estimatedUrbanAmenity(category: .transit, districtName: districtName))
        } else {
            features.append(estimatedUrbanAmenity(category: .hospital, districtName: districtName))
            features.append(estimatedUrbanAmenity(category: .mall, districtName: districtName))
            features.append(estimatedUrbanAmenity(category: .school, districtName: districtName))
            features.append(estimatedUrbanAmenity(category: .park, districtName: districtName))
            features.append(transitUnavailableFeature())
        }

        return features
    }

    private static func transitUnavailableFeature() -> TerrainProximityFeature {
        TerrainProximityFeature(
            id: "terrain-transit-unavailable",
            category: .transit,
            title: "Toplu taşıma durağı",
            detail: "Altyapı kaydına göre toplu taşıma hattı yok — otobüs durağı bilgisi gösterilmiyor",
            distanceKm: nil,
            icon: "bus.fill",
            isHighlight: false,
            certainty: .high
        )
    }

    private static func climate(for provinceName: String) -> ClimateProfile {
        let key = GeoUtils.normalize(provinceName)
        if let match = climateCache[key] { return match }
        return ClimateProfile(
            plateNumber: 0,
            name: provinceName,
            climateType: "Geçiş İklimi",
            summerDescription: "Sıcak-yazılık yazlar",
            winterDescription: "Ilıman-soğuk kışlar",
            annualPrecipitationMm: 600,
            avgSummerTempC: 28,
            avgWinterTempC: 5
        )
    }

    private static func landscapeFeatures(
        at coordinate: CLLocationCoordinate2D,
        climate: ClimateProfile,
        districtName: String,
        geoReport: GeographicProximityReport?
    ) -> [LandscapeFeature] {
        var features: [LandscapeFeature] = []

        features.append(
            LandscapeFeature(
                id: "climate-type",
                category: .climate,
                title: climate.climateType,
                detail: "Yıllık ortalama yağış: \(climate.annualPrecipitationMm) mm",
                icon: "cloud.sun.fill",
                isHighlight: false
            )
        )

        features.append(
            LandscapeFeature(
                id: "summer",
                category: .climate,
                title: "Yaz: \(Int(climate.avgSummerTempC))°C ort.",
                detail: climate.summerDescription,
                icon: "sun.max.fill",
                isHighlight: false
            )
        )

        features.append(
            LandscapeFeature(
                id: "winter",
                category: .climate,
                title: "Kış: \(Int(climate.avgWinterTempC))°C ort.",
                detail: climate.winterDescription,
                icon: "snowflake",
                isHighlight: false
            )
        )

        if climate.annualPrecipitationMm >= 900 {
            features.append(
                LandscapeFeature(
                    id: "rain-high",
                    category: .climate,
                    title: "Yüksek yağışlı bölge",
                    detail: "Kış aylarında yoğun yağış ve nem beklenebilir.",
                    icon: "cloud.rain.fill",
                    isHighlight: false
                )
            )
        } else if climate.annualPrecipitationMm <= 450 {
            features.append(
                LandscapeFeature(
                    id: "rain-low",
                    category: .climate,
                    title: "Kurak / yarı kurak eğilim",
                    detail: "Yaz kuraklığı ve düşük yağış dikkate alınmalı.",
                    icon: "sun.dust.fill",
                    isHighlight: false
                )
            )
        }

        if let report = geoReport {
            if let coast = report.nearestCoast, coast.effectiveDistanceKm <= 25 {
                let km = coast.effectiveDistanceKm
                features.append(
                    LandscapeFeature(
                        id: "sea-view",
                        category: .sea,
                        title: km <= 5 ? "Deniz / kıyı yakınlığı" : "Kıyı bölgesine yakın",
                        detail: "\(coast.feature.name) — \(String(format: "%.1f", km)) km",
                        icon: "water.waves",
                        isHighlight: km <= 5
                    )
                )
            }
            if let lake = report.nearestLake, lake.effectiveDistanceKm <= 12 {
                let km = lake.effectiveDistanceKm
                features.append(
                    LandscapeFeature(
                        id: "lake-\(lake.feature.id)",
                        category: .lake,
                        title: km <= 3 ? "Göl manzarası potansiyeli" : "Göl yakınlığı",
                        detail: "\(lake.feature.name) — \(String(format: "%.1f", km)) km",
                        icon: "drop.fill",
                        isHighlight: km <= 3
                    )
                )
            }
            if let river = report.nearestRiver, river.effectiveDistanceKm <= 5 {
                let km = river.effectiveDistanceKm
                features.append(
                    LandscapeFeature(
                        id: "river-\(river.feature.id)",
                        category: .river,
                        title: km <= 1 ? "Nehir yakını" : "Akarsu yakınlığı",
                        detail: "\(river.feature.name) — \(String(format: "%.1f", km)) km",
                        icon: "arrow.left.and.right.text.vertical",
                        isHighlight: km <= 1
                    )
                )
            }
            if let stream = report.nearestStream, stream.effectiveDistanceKm <= 3 {
                let km = stream.effectiveDistanceKm
                features.append(
                    LandscapeFeature(
                        id: "stream-\(stream.feature.id)",
                        category: .river,
                        title: "Dere / çay yakınlığı",
                        detail: "\(stream.feature.name) — \(String(format: "%.1f", km)) km",
                        icon: "drop.triangle.fill",
                        isHighlight: km <= 1
                    )
                )
            }
            if let mountain = report.nearestMountain, mountain.effectiveDistanceKm <= 20 {
                let km = mountain.effectiveDistanceKm
                features.append(
                    LandscapeFeature(
                        id: "mountain-\(mountain.feature.id)",
                        category: .mountain,
                        title: km <= 8 ? "Dağ manzarası potansiyeli" : "Dağlık çevre",
                        detail: "\(mountain.feature.name) — \(String(format: "%.0f", km)) km",
                        icon: "mountain.2.fill",
                        isHighlight: km <= 8
                    )
                )
            }
            if let forest = report.nearestForest, forest.effectiveDistanceKm <= 15 {
                let km = forest.effectiveDistanceKm
                features.append(
                    LandscapeFeature(
                        id: "forest-\(forest.feature.id)",
                        category: .forest,
                        title: km <= 4 ? "Orman / yeşil alan yakınlığı" : "Ormanlık bölgeye yakın",
                        detail: "\(forest.feature.name) — \(String(format: "%.1f", km)) km",
                        icon: "tree.fill",
                        isHighlight: km <= 4
                    )
                )
            }
        } else if let water = waterIndex {
            if let (km, name) = nearestFeature(in: water.coastlineSamples, to: coordinate) {
                if km <= 5 {
                    features.append(
                        LandscapeFeature(
                            id: "sea-view",
                            category: .sea,
                            title: "Deniz / kıyı yakınlığı",
                            detail: "\(name) — yaklaşık \(String(format: "%.1f", km)) km",
                            icon: "water.waves",
                            isHighlight: true
                        )
                    )
                } else if km <= 25 {
                    features.append(
                        LandscapeFeature(
                            id: "coast-near",
                            category: .coast,
                            title: "Kıyı bölgesine yakın",
                            detail: "\(name) — \(String(format: "%.0f", km)) km",
                            icon: "sailboat.fill",
                            isHighlight: false
                        )
                    )
                }
            }

            if let (km, name) = nearestFeature(in: water.lakes, to: coordinate), km <= 12 {
                features.append(
                    LandscapeFeature(
                        id: "lake-\(name)",
                        category: .lake,
                        title: km <= 3 ? "Göl manzarası potansiyeli" : "Göl yakınlığı",
                        detail: "\(name) — \(String(format: "%.1f", km)) km",
                        icon: "drop.fill",
                        isHighlight: km <= 3
                    )
                )
            }

            if let (km, name) = nearestFeature(in: water.rivers, to: coordinate), km <= 3 {
                features.append(
                    LandscapeFeature(
                        id: "river-\(name)",
                        category: .river,
                        title: km <= 1 ? "Dere yatağı / nehir yakını" : "Nehir / dere yakınlığı",
                        detail: "\(name) — \(String(format: "%.1f", km)) km. Taşkın riski için resmi haritalara bakın.",
                        icon: "arrow.left.and.right.text.vertical",
                        isHighlight: km <= 1
                    )
                )
            }

            if let (km, name) = nearestFeature(in: water.mountainZones, to: coordinate), km <= 20 {
                features.append(
                    LandscapeFeature(
                        id: "mountain-\(name)",
                        category: .mountain,
                        title: km <= 8 ? "Dağ manzarası potansiyeli" : "Dağlık çevre",
                        detail: "\(name) — \(String(format: "%.0f", km)) km",
                        icon: "mountain.2.fill",
                        isHighlight: km <= 8
                    )
                )
            }

            if let (km, name) = nearestFeature(in: water.allForestZones, to: coordinate), km <= 15 {
                features.append(
                    LandscapeFeature(
                        id: "forest-\(name)",
                        category: .forest,
                        title: km <= 4 ? "Orman / yeşil alan yakınlığı" : "Ormanlık bölgeye yakın",
                        detail: "\(name) — \(String(format: "%.1f", km)) km",
                        icon: "tree.fill",
                        isHighlight: km <= 4
                    )
                )
            }
        }

        let lowered = districtName.lowercased()
        if lowered.contains("yayla") || lowered.contains("dağ") {
            features.append(
                LandscapeFeature(
                    id: "name-mountain",
                    category: .mountain,
                    title: "Yayla / dağlık yerleşim",
                    detail: "Yerleşim adından dağlık veya yayla karakteri çıkarılıyor.",
                    icon: "mountain.2.fill",
                    isHighlight: true
                )
            )
        }

        return features
    }

    private static func nearestCoast(
        from geoReport: GeographicProximityReport?,
        coordinate: CLLocationCoordinate2D
    ) -> (Double?, String?) {
        if let coast = geoReport?.nearestCoast {
            return (coast.effectiveDistanceKm, coast.feature.name)
        }
        guard let water = waterIndex,
              let (km, name) = nearestFeature(in: water.coastlineSamples, to: coordinate) else {
            return (nil, nil)
        }
        return (km, name)
    }

    private static func nearestCoast(to coordinate: CLLocationCoordinate2D) -> (Double?, String?) {
        nearestCoast(from: nil, coordinate: coordinate)
    }

    // MARK: - Terrain proximity

    private static let provinceMetroCenters: [String: (lat: Double, lng: Double, label: String)] = [
        "istanbul": (41.0082, 28.9784, "İstanbul merkezi"),
        "ankara": (39.9334, 32.8597, "Ankara merkezi"),
        "izmir": (38.4237, 27.1428, "İzmir merkezi"),
        "bursa": (40.1885, 29.0610, "Bursa merkezi"),
        "antalya": (36.8969, 30.7133, "Antalya merkezi"),
    ]

    private static func waterProximity(
        at coordinate: CLLocationCoordinate2D,
        category: TerrainProximityFeature.Category
    ) -> TerrainProximityFeature {
        guard let water = waterIndex else {
            return placeholder(category: category, reason: "Su/kıyı verisi yüklenemedi")
        }

        switch category {
        case .sea:
            let (km, name) = nearestFeature(in: water.coastlineSamples, to: coordinate) ?? (999, "Kıyı")
            let condition = seaCondition(km: km)
            return TerrainProximityFeature(
                id: "terrain-sea",
                category: .sea,
                title: "Denize yakınlık",
                detail: "\(name) — \(formatKm(km)). \(condition)",
                distanceKm: km,
                icon: "water.waves",
                isHighlight: km <= 2,
                certainty: km <= 25 ? .high : .medium
            )
        case .lake:
            let nearest = nearestFeature(in: water.lakes, to: coordinate)
            let km = nearest?.0 ?? 999
            let name = nearest?.1 ?? "Göl"
            return TerrainProximityFeature(
                id: "terrain-lake",
                category: .lake,
                title: "Göllere yakınlık",
                detail: nearest != nil
                    ? "\(name) — \(formatKm(km)). \(lakeCondition(km: km))"
                    : "Yakın çevrede kayıtlı göl bulunmuyor",
                distanceKm: nearest != nil ? km : nil,
                icon: "drop.fill",
                isHighlight: km <= 3,
                certainty: nearest != nil ? .high : .medium
            )
        case .river:
            let nearest = nearestFeature(in: water.rivers, to: coordinate)
            let km = nearest?.0 ?? 999
            let name = nearest?.1 ?? "Akarsu"
            return TerrainProximityFeature(
                id: "terrain-river",
                category: .river,
                title: "Derelere / akarsulara yakınlık",
                detail: nearest != nil
                    ? "\(name) — \(formatKm(km)). \(riverCondition(km: km))"
                    : "Yakın çevrede kayıtlı akarsu bulunmuyor",
                distanceKm: nearest != nil ? km : nil,
                icon: "arrow.left.and.right.text.vertical",
                isHighlight: km <= 1,
                certainty: nearest != nil ? .high : .medium
            )
        default:
            return placeholder(category: category, reason: "Desteklenmeyen su kategorisi")
        }
    }

    private static func landformProximity(
        at coordinate: CLLocationCoordinate2D,
        category: TerrainProximityFeature.Category
    ) -> TerrainProximityFeature {
        guard let water = waterIndex else {
            return placeholder(category: category, reason: "Arazi verisi yüklenemedi")
        }
        let nearest = nearestFeature(in: water.mountainZones, to: coordinate)
        let km = nearest?.0 ?? 999
        let name = nearest?.1 ?? "Dağlık alan"
        return TerrainProximityFeature(
            id: "terrain-mountain",
            category: .mountain,
            title: "Dağlık alanlara yakınlık",
            detail: nearest != nil
                ? "\(name) — \(formatKm(km)). \(mountainCondition(km: km))"
                : "Yakın çevrede belirgin dağlık bölge kaydı yok",
            distanceKm: nearest != nil ? km : nil,
            icon: "mountain.2.fill",
            isHighlight: km <= 8,
            certainty: nearest != nil ? .high : .medium
        )
    }

    private static func forestProximity(
        at coordinate: CLLocationCoordinate2D,
        districtName: String,
        poi: GeoPOIData?
    ) -> TerrainProximityFeature {
        let forestFromIndex = waterIndex.flatMap { nearestFeature(in: $0.allForestZones, to: coordinate) }
        let mountainKm = waterIndex.flatMap { nearestFeature(in: $0.mountainZones, to: coordinate)?.0 }
        let parkCount = poi?.parklar.filter { $0.distanceM <= 1500 }.count ?? 0
        let lowered = districtName.lowercased()
        let nameForestHint = lowered.contains("orman") || lowered.contains("mesire")

        let km: Double?
        let detail: String
        let certainty: TerrainProximityFeature.Certainty

        if let forestFromIndex, forestFromIndex.0 <= 8 {
            km = forestFromIndex.0
            detail = "\(forestFromIndex.1) — \(formatKm(km!)). \(forestCondition(km: km!))"
            certainty = .high
        } else if nameForestHint {
            km = 0.5
            detail = "Yerleşim adından yeşil alan / orman karakteri çıkarılıyor"
            certainty = .medium
        } else if parkCount >= 2, let poi {
            km = Double(poi.parklar.map(\.distanceM).min() ?? 500) / 1000.0
            detail = "Çoklu park alanı — \(formatKm(km!)). \(forestCondition(km: km!))"
            certainty = .high
        } else if let mountainKm, mountainKm <= 12 {
            km = mountainKm * 0.6
            detail = "Dağlık çevre eğilimi — \(formatKm(km!)). \(forestCondition(km: km!))"
            certainty = .medium
        } else if let park = poi?.parklar.min(by: { $0.distanceM < $1.distanceM }) {
            km = Double(park.distanceM) / 1000.0
            detail = "\(park.name) — \(formatKm(km!)). \(forestCondition(km: km!))"
            certainty = .high
        } else if let forestFromIndex {
            km = forestFromIndex.0
            detail = "\(forestFromIndex.1) — \(formatKm(forestFromIndex.0)). \(forestCondition(km: forestFromIndex.0))"
            certainty = .medium
        } else {
            km = nil
            detail = "Yakın çevrede belirgin orman alanı kaydı yok — kentsel bitki örtüsü baskın"
            certainty = .low
        }

        return TerrainProximityFeature(
            id: "terrain-forest",
            category: .forest,
            title: "Ormanlara yakınlık",
            detail: detail,
            distanceKm: km,
            icon: "tree.fill",
            isHighlight: (km ?? 99) <= 3,
            certainty: certainty
        )
    }

    private static func urbanProximity(
        at coordinate: CLLocationCoordinate2D,
        provinceName: String,
        districtName: String
    ) -> TerrainProximityFeature {
        let provinceKey = GeoUtils.normalize(provinceName)
        let districtKey = GeoUtils.normalize(districtName)
        let lookupKey = "\(provinceKey)|\(districtKey)"

        let center: (lat: Double, lng: Double, label: String)
        let certainty: TerrainProximityFeature.Certainty
        if let district = districtCenterIndex[lookupKey] {
            center = (district.lat, district.lng, district.label)
            certainty = .high
        } else if let metro = provinceMetroCenters[provinceKey] {
            center = metro
            certainty = .medium
        } else {
            center = (coordinate.latitude, coordinate.longitude, districtName)
            certainty = .low
        }

        let point = CLLocationCoordinate2D(latitude: center.lat, longitude: center.lng)
        let km = GeoUtils.haversineDistance(from: coordinate, to: point)

        return TerrainProximityFeature(
            id: "terrain-urban",
            category: .urbanCenter,
            title: "Şehire yakınlık",
            detail: "\(center.label) — \(formatKm(km)). \(urbanCondition(km: km))",
            distanceKm: km,
            icon: "building.2.fill",
            isHighlight: km <= 3,
            certainty: certainty
        )
    }

    private static func roadProximity(
        infrastructure: GeoInfrastructureData?
    ) -> TerrainProximityFeature {
        let hasRoad = infrastructure?.yol == true

        if hasRoad {
            return TerrainProximityFeature(
                id: "terrain-road",
                category: .road,
                title: "Yola yakınlık",
                detail: "Yol bağlantısı mevcut — araç erişimi uygun",
                distanceKm: 0.2,
                icon: "road.lanes",
                isHighlight: true,
                certainty: infrastructure != nil ? .high : .medium
            )
        }

        return TerrainProximityFeature(
            id: "terrain-road",
            category: .road,
            title: "Yola yakınlık",
            detail: "Yol altyapısı belirsiz — saha kontrolü önerilir",
            distanceKm: nil,
            icon: "road.lanes",
            isHighlight: false,
            certainty: .low
        )
    }

    private static func poiProximity(
        poi: GeoPOIData,
        category: TerrainProximityFeature.Category,
        items: [GeoPOIItem]
    ) -> TerrainProximityFeature {
        let meta = poiMeta(for: category)
        guard let nearest = items.min(by: { $0.distanceM < $1.distanceM }) else {
            return TerrainProximityFeature(
                id: "terrain-\(category.rawValue)",
                category: category,
                title: meta.title,
                detail: "Yakın çevrede kayıtlı \(meta.noun) bulunamadı",
                distanceKm: nil,
                icon: meta.icon,
                isHighlight: false,
                certainty: .medium
            )
        }

        let km = Double(nearest.distanceM) / 1000.0
        return TerrainProximityFeature(
            id: "terrain-\(category.rawValue)",
            category: category,
            title: meta.title,
            detail: "\(nearest.name) — \(formatKm(km)). \(meta.condition(km))",
            distanceKm: km,
            icon: meta.icon,
            isHighlight: km <= 1,
            certainty: .high
        )
    }

    private static func estimatedUrbanAmenity(
        category: TerrainProximityFeature.Category,
        districtName: String
    ) -> TerrainProximityFeature {
        let meta = poiMeta(for: category)
        let lowered = districtName.lowercased()
        let urbanHint = lowered.contains("merkez") || lowered.contains("mah") || lowered.contains("cad")
        let detail = urbanHint
            ? "Kentsel yerleşim — \(meta.noun) erişimi muhtemel; harita sorgusu ile doğrulanabilir"
            : "POI verisi yok — harita sorgusu veya konum yenilemesi ile güncellenebilir"

        return TerrainProximityFeature(
            id: "terrain-\(category.rawValue)-est",
            category: category,
            title: meta.title,
            detail: detail,
            distanceKm: urbanHint ? 2.0 : nil,
            icon: meta.icon,
            isHighlight: false,
            certainty: urbanHint ? .medium : .low
        )
    }

    private static func mallCandidates(from markets: [GeoPOIItem]) -> [GeoPOIItem] {
        let avmKeywords = ["avm", "alışveriş", "alisveris", "mall", "carrefour", "migros", "forum", "optimum", "capacity"]
        let avm = markets.filter { item in
            let haystack = "\(item.name) \(item.category)".lowercased()
            return avmKeywords.contains { haystack.contains($0) }
        }
        if !avm.isEmpty { return avm }
        return markets.sorted { $0.distanceM > $1.distanceM }.prefix(1).map { $0 }
    }

    private struct POIMeta {
        let title: String
        let noun: String
        let icon: String
        let condition: (Double) -> String
    }

    private static func poiMeta(for category: TerrainProximityFeature.Category) -> POIMeta {
        switch category {
        case .hospital:
            return POIMeta(
                title: "Hastaneye yakınlık",
                noun: "hastane",
                icon: "cross.case.fill",
                condition: amenityCondition
            )
        case .mall:
            return POIMeta(
                title: "AVM yakınlığı",
                noun: "AVM / market",
                icon: "bag.fill",
                condition: amenityCondition
            )
        case .school:
            return POIMeta(
                title: "Okula yakınlık",
                noun: "okul",
                icon: "graduationcap.fill",
                condition: amenityCondition
            )
        case .park:
            return POIMeta(
                title: "Parka yakınlık",
                noun: "park",
                icon: "leaf.fill",
                condition: amenityCondition
            )
        case .transit:
            return POIMeta(
                title: "Toplu taşıma durağı",
                noun: "durak",
                icon: "bus.fill",
                condition: transitCondition
            )
        default:
            return POIMeta(title: category.rawValue, noun: "nokta", icon: "mappin", condition: { _ in "" })
        }
    }

    private static func placeholder(category: TerrainProximityFeature.Category, reason: String) -> TerrainProximityFeature {
        TerrainProximityFeature(
            id: "terrain-\(category.rawValue)-missing",
            category: category,
            title: category.rawValue,
            detail: reason,
            distanceKm: nil,
            icon: "questionmark.circle",
            isHighlight: false,
            certainty: .low
        )
    }

    private static func formatKm(_ km: Double) -> String {
        km < 10 ? String(format: "%.1f km", km) : String(format: "%.0f km", km)
    }

    private static func seaCondition(km: Double) -> String {
        if km <= 0.5 { return "Kıyı bandına çok yakın — deniz etkisi yüksek" }
        if km <= 2 { return "Kıyı bandına yakın — deniz etkisi yüksek" }
        if km <= 5 { return "Kıyıya erişilebilir mesafe" }
        if km <= 15 { return "Kıyı bölgesine orta mesafe" }
        return "Kıyıdan uzak iç bölge"
    }

    private static func lakeCondition(km: Double) -> String {
        if km <= 2 { return "Göl çevresinde — su kaynağı yakın" }
        if km <= 8 { return "Göl bölgesine erişilebilir" }
        return "Göl bölgesinden uzak"
    }

    private static func riverCondition(km: Double) -> String {
        if km <= 1 { return "Akarsu yakını — taşkın riski için resmi haritalara bakın" }
        if km <= 3 { return "Dere yatağı bölgesine yakın" }
        return "Akarsu bölgesine orta mesafe"
    }

    private static func mountainCondition(km: Double) -> String {
        if km <= 5 { return "Dağlık arazi içinde — eğim ve manzara etkisi yüksek" }
        if km <= 15 { return "Dağlık çevre — relief etkisi orta" }
        return "Düz / alçak arazi baskın"
    }

    private static func forestCondition(km: Double) -> String {
        if km <= 1 { return "Yeşil alan / orman etkisi güçlü" }
        if km <= 4 { return "Bitki örtüsü etkisi orta" }
        return "Kentsel yeşil alanlar sınırlı"
    }

    private static func urbanCondition(km: Double) -> String {
        if km <= 2 { return "Şehir merkezine çok yakın — yoğun kentsel doku" }
        if km <= 6 { return "Şehir merkezine yakın — gelişmiş imkanlar" }
        if km <= 15 { return "Banliyö / orta yoğunluk" }
        return "Şehir merkezinden uzak — kırsal eğilim"
    }

    private static func amenityCondition(km: Double) -> String {
        if km <= 0.5 { return "Yürüme mesafesinde" }
        if km <= 1.5 { return "Kısa mesafe — günlük erişim kolay" }
        if km <= 4 { return "Orta mesafe — araçla erişilebilir" }
        return "Uzak — planlı ulaşım gerekir"
    }

    private static func transitCondition(km: Double) -> String {
        if km <= 0.3 { return "Durağa çok yakın — toplu taşıma erişimi güçlü" }
        if km <= 0.8 { return "Yürüme mesafesinde durak" }
        return "Toplu taşıma için ek mesafe gerekir"
    }

    private static func nearestFeature(
        in items: [WaterLandscapeIndex.PointFeature],
        to coordinate: CLLocationCoordinate2D
    ) -> (Double, String)? {
        var best: (Double, String)?
        for item in items {
            let point = CLLocationCoordinate2D(latitude: item.lat, longitude: item.lng)
            var distance = GeoUtils.haversineDistance(from: coordinate, to: point)
            if let radius = item.radiusKm, radius > 0 {
                distance = max(0, distance - radius)
            }
            if best == nil || distance < best!.0 {
                best = (distance, item.name)
            }
        }
        return best
    }

    private static func loadClimateIndex() -> [String: ClimateProfile] {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "province_climate",
            cacheKey: "province_climate"
        ),
              let index = try? JSONDecoder().decode(ProvinceClimateIndex.self, from: data) else {
            return [:]
        }
        var map: [String: ClimateProfile] = [:]
        for province in index.provinces {
            map[GeoUtils.normalize(province.name)] = province
        }
        return map
    }

    private static func loadWaterIndex() -> WaterLandscapeIndex? {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "water_landscape",
            cacheKey: "water_landscape"
        ) else { return nil }
        return try? JSONDecoder().decode(WaterLandscapeIndex.self, from: data)
    }

    private static func loadDistrictCenters() -> [String: DistrictCenter] {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "district_centers",
            cacheKey: "district_centers"
        ),
              let index = try? JSONDecoder().decode(DistrictCenterIndex.self, from: data) else {
            return [:]
        }
        return index.centers
    }
}
