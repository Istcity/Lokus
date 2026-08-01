// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT
// WARRANTY OF ANY KIND.

import CoreLocation
import Foundation

/// Coğrafi hesaplama yardımcıları.
enum GeoUtils {
    private static let earthRadiusKm = 6371.0

    /// Haversine formülü ile iki koordinat arası mesafeyi kilometre cinsinden hesaplar.
    static func haversineDistance(
        from: CLLocationCoordinate2D,
        to: CLLocationCoordinate2D
    ) -> Double {
        let lat1 = from.latitude * .pi / 180
        let lat2 = to.latitude * .pi / 180
        let deltaLat = (to.latitude - from.latitude) * .pi / 180
        let deltaLon = (to.longitude - from.longitude) * .pi / 180

        let a = sin(deltaLat / 2) * sin(deltaLat / 2)
            + cos(lat1) * cos(lat2) * sin(deltaLon / 2) * sin(deltaLon / 2)
        let c = 2 * atan2(sqrt(a), sqrt(1 - a))
        return earthRadiusKm * c
    }

    /// Türkçe karakterleri normalize ederek karşılaştırma için hazırlar.
    static func normalize(_ text: String) -> String {
        turkishAsciiKey(text)
    }

    /// Türkçe locale ile küçültme (İ→i, I→ı).
    static func turkishLowercased(_ text: String) -> String {
        text.lowercased(with: Locale(identifier: "tr_TR"))
    }

    /// Sahibinden URL ve idari anahtarlar için ASCII slug (`İstanbul` → `istanbul`, `Kadıköy` → `kadikoy`).
    static func turkishAsciiKey(_ text: String) -> String {
        let lowered = turkishLowercased(text.trimmingCharacters(in: .whitespacesAndNewlines))
        let mapped = lowered.map { asciiCharacter(for: $0) }.joined()
        return mapped.filter { $0.isLetter || $0.isNumber }
    }

    /// Sahibinden arama konumu — path slug dahil.
    struct SahibindenSearchLocation {
        let districtName: String
        let neighborhoodName: String?
        let pathSlug: String
    }

    /// Sahibinden il-ilçe[-mahalle] yol segmenti (`istanbul-besiktas-bebek`).
    static func sahibindenPathSlug(
        provinceName: String,
        districtName: String,
        neighborhoodName: String? = nil,
        coordinate: CLLocationCoordinate2D? = nil
    ) -> String {
        resolveSahibindenSearch(
            provinceName: provinceName,
            districtName: districtName,
            settlementName: neighborhoodName,
            coordinate: coordinate
        ).pathSlug
    }

    /// Konum + idari veriden Sahibinden yol segmenti üretir.
    static func resolveSahibindenSearch(
        provinceName: String,
        districtName: String,
        settlementName: String? = nil,
        coordinate: CLLocationCoordinate2D? = nil
    ) -> SahibindenSearchLocation {
        let provinceKey = turkishAsciiKey(provinceName)
        var resolvedDistrict = districtName.trimmingCharacters(in: .whitespacesAndNewlines)
        var resolvedNeighborhood: String?
        var forceNeighborhoodInPath = false

        if namesMatch(resolvedDistrict, provinceName) || resolvedDistrict == "—" || resolvedDistrict.isEmpty {
            resolvedDistrict = nearestDistrictName(
                provinceKey: provinceKey,
                coordinate: coordinate
            ) ?? resolvedDistrict
        }

        let districtKey = turkishAsciiKey(resolvedDistrict)
        if !isOfficialDistrict(provinceKey: provinceKey, districtKey: districtKey) {
            if let parent = sahibindenNeighborhoodParentDistricts[districtKey] {
                resolvedNeighborhood = resolvedDistrict
                resolvedDistrict = parent
                forceNeighborhoodInPath = true
            } else if let nearest = nearestDistrictName(
                provinceKey: provinceKey,
                coordinate: coordinate
            ) {
                if let settlementName, !namesMatch(settlementName, resolvedDistrict) {
                    resolvedNeighborhood = settlementName
                } else if !namesMatch(resolvedDistrict, provinceName) {
                    resolvedNeighborhood = resolvedDistrict
                }
                resolvedDistrict = nearest
                forceNeighborhoodInPath = resolvedNeighborhood != nil
            }
        }

        let location = resolveSahibindenLocation(
            provinceName: provinceName,
            districtName: resolvedDistrict,
            settlementName: settlementName ?? resolvedNeighborhood
        )
        resolvedDistrict = location.districtName
        if let neighborhood = location.neighborhoodName {
            resolvedNeighborhood = neighborhood
        }

        let districtSlug = sahibindenDistrictSlug(
            provinceName: provinceName,
            districtName: resolvedDistrict
        )

        var segments = [provinceKey, districtSlug]
        if forceNeighborhoodInPath || shouldIncludeNeighborhoodInPath(
            resolvedNeighborhood,
            districtSlug: districtSlug
        ) {
            if let neighborhood = resolvedNeighborhood,
               let slug = sahibindenNeighborhoodSlug(neighborhood),
               slug != districtSlug {
                segments.append(slug)
            }
        }

        if segments.count == 1 || districtSlug.isEmpty {
            segments = [provinceKey]
        }

        return SahibindenSearchLocation(
            districtName: resolvedDistrict,
            neighborhoodName: resolvedNeighborhood,
            pathSlug: segments.joined(separator: "-")
        )
    }

    /// Geocoder bazen mahalle adını ilçe gibi döndürür (ör. Bebek → Beşiktaş).
    static func resolveSahibindenLocation(
        provinceName: String,
        districtName: String,
        settlementName: String? = nil
    ) -> (districtName: String, neighborhoodName: String?) {
        let provinceKey = turkishAsciiKey(provinceName)
        let districtKey = turkishAsciiKey(districtName)

        if isOfficialDistrict(provinceKey: provinceKey, districtKey: districtKey) {
            if let settlementName,
               !namesMatch(settlementName, districtName),
               shouldIncludeNeighborhoodInPath(settlementName, districtSlug: districtKey) {
                return (districtName, cleanedNeighborhoodName(settlementName))
            }
            return (districtName, nil)
        }

        if let parent = sahibindenNeighborhoodParentDistricts[districtKey] {
            return (parent, districtName)
        }

        if let settlementName,
           !namesMatch(settlementName, districtName),
           let parent = sahibindenNeighborhoodParentDistricts[turkishAsciiKey(settlementName)] {
            return (parent, cleanedNeighborhoodName(settlementName))
        }

        return (districtName, settlementName.map(cleanedNeighborhoodName))
    }

    /// Mahalle slug'ı (`Moda Mahallesi` → `moda`).
    static func sahibindenNeighborhoodSlug(_ name: String) -> String? {
        let cleaned = cleanedNeighborhoodName(name)
        guard !cleaned.isEmpty else { return nil }
        let slug = turkishAsciiKey(cleaned)
        guard slug.count >= 3, slug.count <= 24 else { return nil }
        guard slug.allSatisfy({ $0.isLetter }) else { return nil }
        let blocked = ["cadde", "sokak", "bulvar", "yolu", "caddesi", "sokagi", "bulvari"]
        guard !blocked.contains(where: { slug.contains($0) }) else { return nil }
        return slug
    }

    static func parentDistrict(forMislabeledNeighborhood name: String) -> String? {
        sahibindenNeighborhoodParentDistricts[turkishAsciiKey(name)]
    }

    private static func cleanedNeighborhoodName(_ name: String) -> String {
        var value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let suffixes = [
            " Mahallesi", " mahallesi", " Mah.", " mah.", " Mah", " mah",
            " Mh.", " mh.", " Mh", " mh", " Köyü", " köyü", " Köy", " köy",
        ]
        for suffix in suffixes {
            if value.hasSuffix(suffix) {
                value = String(value.dropLast(suffix.count))
                break
            }
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func shouldIncludeNeighborhoodInPath(_ name: String?, districtSlug: String) -> Bool {
        guard let name, let slug = sahibindenNeighborhoodSlug(name) else { return false }
        guard slug != districtSlug else { return false }
        let key = slug
        if sahibindenNeighborhoodParentDistricts[key] != nil { return true }
        if sahibindenKnownNeighborhoodSlugs.contains(key) { return true }
        return false
    }

    private static func nearestDistrictName(
        provinceKey: String,
        coordinate: CLLocationCoordinate2D?
    ) -> String? {
        guard let coordinate else { return nil }
        let candidates = DistrictCenterReferenceStore.nearest(
            to: coordinate,
            limit: 8,
            maxRadiusKm: 40
        )
        for candidate in candidates where candidate.key.hasPrefix("\(provinceKey)|") {
            if let (_, district) = AdministrativeDataStore.shared.district(fromCenterKey: candidate.key) {
                return district.name
            }
        }
        return nil
    }

    /// district_centers.json anahtarından ilçe slug'ı (`istanbul|kadikoy` → `kadikoy`).
    static func sahibindenDistrictSlug(provinceName: String, districtName: String) -> String {
        let provinceKey = turkishAsciiKey(provinceName)
        let districtKey = turkishAsciiKey(districtName)
        if let canonical = sahibindenDistrictSlugIndex["\(provinceKey)|\(districtKey)"] {
            return canonical
        }
        return districtKey
    }

    private static let sahibindenKnownNeighborhoodSlugs: Set<String> = [
        "bebek", "etiler", "ortakoy", "levent", "arnavutkoy", "nisantasi", "tesvikiye",
        "mecidiyekoy", "moda", "fenerbahce", "caddebostan", "suadiye", "bostanci",
        "florya", "yesilkoy", "atakoy", "feneryolu", "goztepe", "kozyatagi", "acibadem",
        "bostanci", "tarabya", "yenikoy", "istinye", "emirgan", "cihangir", "balat",
    ]

    private static let sahibindenDistrictSlugIndex: [String: String] = loadSahibindenDistrictSlugs()

    /// Mahalle adı ilçe sanıldığında gerçek ilçe eşlemesi (İstanbul odaklı).
    private static let sahibindenNeighborhoodParentDistricts: [String: String] = [
        "bebek": "Beşiktaş",
        "etiler": "Beşiktaş",
        "ortakoy": "Beşiktaş",
        "levent": "Beşiktaş",
        "visnezade": "Beşiktaş",
        "nisantasi": "Şişli",
        "tesvikiye": "Şişli",
        "mecidiyekoy": "Şişli",
        "moda": "Kadıköy",
        "fenerbahce": "Kadıköy",
        "caddebostan": "Kadıköy",
        "suadiye": "Kadıköy",
        "bostanci": "Kadıköy",
        "florya": "Bakırköy",
        "yesilkoy": "Bakırköy",
        "atakoy": "Bakırköy",
    ]

    private static func isOfficialDistrict(provinceKey: String, districtKey: String) -> Bool {
        sahibindenDistrictSlugIndex["\(provinceKey)|\(districtKey)"] != nil
    }

    private static func loadSahibindenDistrictSlugs() -> [String: String] {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "district_centers",
            cacheKey: "district_centers"
        ),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let centers = root["centers"] as? [String: Any] else {
            return [:]
        }

        var slugs: [String: String] = [:]
        slugs.reserveCapacity(centers.count)
        for key in centers.keys {
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            slugs[key] = parts[1]
        }
        return slugs
    }

    private static func asciiCharacter(for character: Character) -> String {
        switch character {
        case "ç", "Ç": return "c"
        case "ğ", "Ğ": return "g"
        case "ı", "I", "İ": return "i"
        case "ö", "Ö": return "o"
        case "ş", "Ş": return "s"
        case "ü", "Ü": return "u"
        case " ", "-", "'": return ""
        default: return String(character)
        }
    }

    /// Panoya / alt başlık için Unicode NFC — Türkçe karakterler korunur.
    static func turkishDisplayString(_ text: String) -> String {
        text.precomposedStringWithCanonicalMapping
    }

    /// İki yer adının eşleşip eşleşmediğini kontrol eder.
    static func namesMatch(_ lhs: String, _ rhs: String) -> Bool {
        let left = normalize(lhs)
        let right = normalize(rhs)
        return left == right || left.contains(right) || right.contains(left)
    }

    /// Bir noktanın fay hattı segmentine en yakın mesafesini km cinsinden hesaplar.
    static func distanceToSegment(
        point: CLLocationCoordinate2D,
        segmentStart: CLLocationCoordinate2D,
        segmentEnd: CLLocationCoordinate2D,
        samples: Int = 20
    ) -> Double {
        var minDistance = haversineDistance(from: point, to: segmentStart)
        minDistance = min(minDistance, haversineDistance(from: point, to: segmentEnd))

        guard samples > 1 else { return minDistance }

        for index in 1..<samples {
            let fraction = Double(index) / Double(samples - 1)
            let lat = segmentStart.latitude + (segmentEnd.latitude - segmentStart.latitude) * fraction
            let lon = segmentStart.longitude + (segmentEnd.longitude - segmentStart.longitude) * fraction
            let sample = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            minDistance = min(minDistance, haversineDistance(from: point, to: sample))
        }
        return minDistance
    }
}
