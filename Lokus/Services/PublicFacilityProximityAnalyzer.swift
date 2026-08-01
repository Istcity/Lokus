// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Statik hastane/okul listesinden konum yakınlığı hesaplar.
enum PublicFacilityProximityAnalyzer {
    private static let hospitalSearchKm = 40.0
    private static let schoolSearchKm = 15.0

    static func analyze(
        at coordinate: CLLocationCoordinate2D,
        provinceName: String?,
        districtName: String? = nil
    ) -> PublicFacilityProximityReport? {
        guard PublicFacilityReferenceStore.isLoaded else { return nil }

        var hospitals = PublicFacilityReferenceStore.hospitals(inProvince: provinceName)
        var schools = PublicFacilityReferenceStore.schools(inProvince: provinceName)

        if hospitals.count < 5 {
            hospitals = PublicFacilityReferenceStore.allHospitals()
        }
        if schools.count < 8 {
            schools = PublicFacilityReferenceStore.allSchools()
        }

        let hospitalMatches = rankedMatches(
            facilities: hospitals,
            at: coordinate,
            maxRadiusKm: hospitalSearchKm,
            limit: 12
        )
        let schoolMatches = rankedMatches(
            facilities: schools,
            at: coordinate,
            maxRadiusKm: schoolSearchKm,
            limit: 15
        )

        let hospitals5 = hospitalMatches.filter { $0.distanceKm <= 5 }.count
        let hospitals15 = hospitalMatches.filter { $0.distanceKm <= 15 }.count
        let schools2 = schoolMatches.filter { $0.distanceKm <= 2 }.count
        let schools5 = schoolMatches.filter { $0.distanceKm <= 5 }.count

        return PublicFacilityProximityReport(
            nearestHospital: hospitalMatches.first,
            nearestSchool: schoolMatches.first,
            nearbyHospitals: hospitalMatches,
            nearbySchools: schoolMatches,
            hospitalsWithin5km: hospitals5,
            hospitalsWithin15km: hospitals15,
            schoolsWithin2km: schools2,
            schoolsWithin5km: schools5,
            dataVersion: PublicFacilityReferenceStore.version,
            lastUpdated: PublicFacilityReferenceStore.lastUpdated
        )
    }

    /// Statik indeksten GeoPOI üretir (çevre hizmetleri / erişim kartları için).
    static func poiData(from report: PublicFacilityProximityReport) -> GeoPOIData {
        mergePOI(
            existing: GeoPOIData(
                okullar: [],
                hastaneler: [],
                marketler: [],
                parklar: [],
                duraklar: []
            ),
            report: report
        )
    }

    /// Mevcut POI ile statik hastane/okul birleşimi.
    static func mergedPOI(existing: GeoPOIData, report: PublicFacilityProximityReport?) -> GeoPOIData {
        mergePOI(existing: existing, report: report)
    }

    /// GeoPOIData ile birleştirme — statik kaynak öncelikli.
    static func mergePOI(
        existing: GeoPOIData,
        report: PublicFacilityProximityReport?
    ) -> GeoPOIData {
        guard let report else { return existing }

        let staticHospitals = report.nearbyHospitals.prefix(8).map { geoItem(from: $0, category: "hastane") }
        let staticSchools = report.nearbySchools.prefix(10).map { geoItem(from: $0, category: "okul") }

        return GeoPOIData(
            okullar: mergeItems(static: staticSchools, dynamic: existing.okullar),
            hastaneler: mergeItems(static: staticHospitals, dynamic: existing.hastaneler),
            marketler: existing.marketler,
            parklar: existing.parklar,
            duraklar: existing.duraklar
        )
    }

    static func terrainFeatures(from report: PublicFacilityProximityReport) -> [TerrainProximityFeature] {
        var features: [TerrainProximityFeature] = []

        if let hospital = report.nearestHospital {
            features.append(
                TerrainProximityFeature(
                    id: "facility-hospital",
                    category: .hospital,
                    title: "Sağlık tesisi",
                    detail: facilityDetail(hospital, noun: "hastane/klinik"),
                    distanceKm: hospital.distanceKm,
                    icon: "cross.case.fill",
                    isHighlight: hospital.distanceKm <= 3,
                    certainty: .high
                )
            )
        }

        if let school = report.nearestSchool {
            features.append(
                TerrainProximityFeature(
                    id: "facility-school",
                    category: .school,
                    title: "Eğitim tesisi",
                    detail: facilityDetail(school, noun: "okul"),
                    distanceKm: school.distanceKm,
                    icon: "graduationcap.fill",
                    isHighlight: school.distanceKm <= 1.5,
                    certainty: .high
                )
            )
        }

        return features
    }

    private static func rankedMatches(
        facilities: [PublicFacility],
        at coordinate: CLLocationCoordinate2D,
        maxRadiusKm: Double,
        limit: Int
    ) -> [PublicFacilityMatch] {
        var matches: [PublicFacilityMatch] = []
        matches.reserveCapacity(min(facilities.count, limit * 2))

        for facility in facilities {
            let point = CLLocationCoordinate2D(latitude: facility.lat, longitude: facility.lng)
            let km = GeoUtils.haversineDistance(from: coordinate, to: point)
            guard km <= maxRadiusKm else { continue }
            matches.append(PublicFacilityMatch(facility: facility, distanceKm: km))
        }

        matches.sort { $0.distanceKm < $1.distanceKm }
        if matches.count > limit {
            matches = Array(matches.prefix(limit))
        }
        return matches
    }

    private static func geoItem(from match: PublicFacilityMatch, category: String) -> GeoPOIItem {
        GeoPOIItem(
            name: match.facility.name,
            category: category,
            distanceM: Int(match.distanceKm * 1000),
            lat: match.facility.lat,
            lng: match.facility.lng
        )
    }

    private static func mergeItems(static staticItems: [GeoPOIItem], dynamic: [GeoPOIItem]) -> [GeoPOIItem] {
        guard !staticItems.isEmpty else { return dynamic }
        var seen = Set<String>()
        var merged: [GeoPOIItem] = []
        for item in staticItems {
            let key = item.name.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            merged.append(item)
        }
        for item in dynamic.sorted(by: { $0.distanceM < $1.distanceM }) {
            let key = item.name.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            merged.append(item)
            if merged.count >= 12 { break }
        }
        return merged
    }

    private static func facilityDetail(_ match: PublicFacilityMatch, noun: String) -> String {
        let location = [match.facility.district, match.facility.province]
            .compactMap { $0 }
            .joined(separator: ", ")
        let subtype = subtypeLabel(match.facility.subtype)
        let locText = location.isEmpty ? "" : " · \(location)"
        return "\(match.facility.name) (\(subtype))\(locText) — \(formatKm(match.distanceKm))"
    }

    private static func subtypeLabel(_ subtype: String) -> String {
        switch subtype {
        case "hospital": "hastane"
        case "clinic": "klinik"
        case "university": "üniversite"
        case "kindergarten": "anaokulu"
        default: "okul"
        }
    }

    private static func formatKm(_ km: Double) -> String {
        km < 10 ? String(format: "%.1f km", km) : String(format: "%.0f km", km)
    }
}
