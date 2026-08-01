// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Statik hastane / okul kaydı (OSM, yılda 1 güncelleme).
struct PublicFacility: Codable, Identifiable, Equatable {
    enum Category: String, Codable {
        case hospital
        case school
    }

    let id: String
    let name: String
    let category: Category
    let subtype: String
    let lat: Double
    let lng: Double
    let province: String?
    let district: String?
    let source: String
}

struct TurkeyPublicFacilitiesIndex: Codable {
    let version: String
    let lastUpdated: String
    let source: String
    let hospitalCount: Int
    let schoolCount: Int
    let hospitals: [PublicFacility]
    let schools: [PublicFacility]
}

struct PublicFacilityMatch: Identifiable, Equatable {
    let facility: PublicFacility
    let distanceKm: Double

    var id: String { facility.id }
}

/// Seçili konuma göre en yakın sağlık ve eğitim tesisleri.
struct PublicFacilityProximityReport: Equatable {
    let nearestHospital: PublicFacilityMatch?
    let nearestSchool: PublicFacilityMatch?
    let nearbyHospitals: [PublicFacilityMatch]
    let nearbySchools: [PublicFacilityMatch]
    let hospitalsWithin5km: Int
    let hospitalsWithin15km: Int
    let schoolsWithin2km: Int
    let schoolsWithin5km: Int
    let dataVersion: String
    let lastUpdated: String
}
