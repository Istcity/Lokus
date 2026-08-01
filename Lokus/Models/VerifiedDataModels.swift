// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Doğrulanan veri alanı.
enum VerifiedDataDomain: String, Codable, CaseIterable, Identifiable, Hashable {
    case prices
    case faultLines
    case climate
    case settlement
    case geoLayers
    case weather

    var id: String { rawValue }

    var title: String {
        switch self {
        case .prices: "Fiyat Tahmini"
        case .faultLines: "Deprem Riski"
        case .climate: "İklim Verisi"
        case .settlement: "Yerleşim"
        case .geoLayers: "Parsel / İmar"
        case .weather: "Anlık Hava"
        }
    }
}

/// Tek bir doğrulama kaynağı.
struct VerificationSource: Identifiable, Equatable, Codable {
    var id: String { name }
    let name: String
    let valueDescription: String
    let fetchedAt: Date
    let isOfficial: Bool
}

/// Çok kaynaklı doğrulama sonucu.
struct VerifiedMetric: Equatable {
    let domain: VerifiedDataDomain
    let displayValue: String
    let sources: [VerificationSource]
    let agreementScore: Double
    let isVerified: Bool
    let note: String?

    var badgeText: String {
        if isVerified { return "Teyitli (\(sources.count) kaynak)" }
        return "Tahmini (\(sources.count) kaynak)"
    }
}

/// Seçili konum için güncel hava durumu.
struct CurrentWeatherSnapshot: Equatable, Codable {
    let temperatureC: Double
    let weatherCode: Int
    let conditionText: String
    let humidityPercent: Int?
    let precipitationMm: Double?
    let windSpeedKmh: Double?
    let fetchedAt: Date
    let provider: String

    var iconName: String {
        WMOWeatherCode.icon(for: weatherCode)
    }
}

/// Konum bazlı doğrulama özeti.
struct LocationVerificationSummary: Equatable {
    let metrics: [VerifiedMetric]
    let lastSyncAt: Date?
    let remoteDataVersion: String?

    var verifiedCount: Int {
        metrics.filter(\.isVerified).count
    }

    static let empty = LocationVerificationSummary(metrics: [], lastSyncAt: nil, remoteDataVersion: nil)
}

/// Uzak veri senkron manifesti.
struct DataSyncManifest: Codable {
    let version: String
    let updatedAt: String
    let files: [SyncFileEntry]

    struct SyncFileEntry: Codable {
        let key: String
        let path: String
        let sha256: String?
    }
}

/// WMO hava kodu çevirileri (Open-Meteo).
enum WMOWeatherCode {
    static func description(for code: Int) -> String {
        switch code {
        case 0: return "Açık"
        case 1: return "Az bulutlu"
        case 2: return "Parçalı bulutlu"
        case 3: return "Kapalı"
        case 45, 48: return "Sis"
        case 51, 53, 55: return "Çisenti"
        case 56, 57: return "Donan çisenti"
        case 61: return "Hafif yağmur"
        case 63: return "Yağmur"
        case 65: return "Kuvvetli yağmur"
        case 66, 67: return "Donan yağmur"
        case 71: return "Hafif kar"
        case 73: return "Kar"
        case 75: return "Yoğun kar"
        case 77: return "Kar taneleri"
        case 80: return "Sağanak (hafif)"
        case 81: return "Sağanak"
        case 82: return "Kuvvetli sağanak"
        case 85: return "Kar sağanağı (hafif)"
        case 86: return "Kar sağanağı"
        case 95: return "Gök gürültülü"
        case 96, 99: return "Dolu / fırtına"
        default: return "Hava durumu"
        }
    }

    static func icon(for code: Int) -> String {
        switch code {
        case 0: return "sun.max.fill"
        case 1, 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82: return "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86: return "cloud.snow.fill"
        case 95, 96, 99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }
}
