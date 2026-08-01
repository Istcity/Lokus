// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Backend `/api/query` yanıt kök modeli.
struct LocationAnalysisResult: Codable, Equatable {
    let parcel: GeoParcelInfo?
    let zoning: GeoZoningInfo?
    let infrastructure: GeoInfrastructureData
    let poi: GeoPOIData
    let dataSources: [GeoDataSource]
    let cached: Bool?

    enum CodingKeys: String, CodingKey {
        case parcel, zoning, infrastructure, poi
        case dataSources = "data_sources"
        case cached
    }
}

struct GeoParcelInfo: Codable, Equatable {
    let ada: String?
    let parsel: String?
    let yuzolcum: Double?
    let malikOzet: String?
    let il: String?
    let ilce: String?
    let mahalle: String?
    let confidenceLevel: GeoConfidenceLevel?

    enum CodingKeys: String, CodingKey {
        case ada, parsel, yuzolcum, il, ilce, mahalle
        case malikOzet = "malik_ozet"
        case confidenceLevel = "confidence_level"
    }
}

struct GeoZoningInfo: Codable, Equatable {
    let planNotu: String?
    let taks: Double?
    let kaks: Double?
    let yapilasmaTuru: String?
    let maxKat: String?
    let sonGuncelleme: String?
    let confidenceLevel: GeoConfidenceLevel?

    enum CodingKeys: String, CodingKey {
        case taks, kaks
        case planNotu = "plan_notu"
        case yapilasmaTuru = "yapilasma_turu"
        case maxKat = "max_kat"
        case sonGuncelleme = "son_guncelleme"
        case confidenceLevel = "confidence_level"
    }
}

struct GeoInfrastructureData: Codable, Equatable {
    let yol: Bool
    let su: Bool
    let elektrik: Bool
    let dogalgaz: Bool
    let fiber: Bool
    let topluTasima: Bool

    enum CodingKeys: String, CodingKey {
        case yol, su, elektrik, dogalgaz, fiber
        case topluTasima = "toplu_tasima"
    }
}

struct GeoPOIData: Codable, Equatable {
    let okullar: [GeoPOIItem]
    let hastaneler: [GeoPOIItem]
    let marketler: [GeoPOIItem]
    let parklar: [GeoPOIItem]
    let duraklar: [GeoPOIItem]
}

struct GeoPOIItem: Codable, Equatable, Identifiable {
    var id: String { "\(name)-\(distanceM)" }
    let name: String
    let category: String
    let distanceM: Int
    let lat: Double
    let lng: Double

    enum CodingKeys: String, CodingKey {
        case name, category, lat, lng
        case distanceM = "distance_m"
    }
}

struct GeoDataSource: Codable, Equatable, Identifiable {
    var id: String { "\(katman)-\(kaynak)" }
    let katman: String
    let kaynak: String
    let guncellemeTarihi: String
    let lisans: String?

    enum CodingKeys: String, CodingKey {
        case katman, kaynak, lisans
        case guncellemeTarihi = "guncelleme_tarihi"
    }
}

enum GeoConfidenceLevel: String, Codable {
    case high, medium, low

    var label: String {
        switch self {
        case .high: "Yüksek güven"
        case .medium: "Orta güven"
        case .low: "Düşük güven — resmi kaynağı doğrulayın"
        }
    }
}

extension GeoInfrastructureData {
    var asInfrastructure: Infrastructure {
        Infrastructure(
            electricity: elektrik,
            water: su,
            naturalGas: dogalgaz,
            road: yol,
            internet: fiber || topluTasima,
            publicTransport: topluTasima,
            fiber: fiber
        )
    }

    init(from infrastructure: Infrastructure) {
        self.init(
            yol: infrastructure.road,
            su: infrastructure.water,
            elektrik: infrastructure.electricity,
            dogalgaz: infrastructure.naturalGas,
            fiber: infrastructure.fiber,
            topluTasima: infrastructure.publicTransport
        )
    }
}

enum MapOverlayType: String, CaseIterable, Identifiable {
    case zoning
    case parcels
    case infrastructure
    case faultLines
    case highVoltageLines
    case rentalYield

    var id: String { rawValue }

    var title: String {
        switch self {
        case .zoning: "İmar"
        case .parcels: "Parsel"
        case .infrastructure: "Altyapı"
        case .faultLines: "Deprem Riski"
        case .highVoltageLines: "Yüksek Gerilim"
        case .rentalYield: "Kira Getirisi"
        }
    }

    var icon: String {
        switch self {
        case .zoning: "building.2"
        case .parcels: "square.grid.3x3"
        case .infrastructure: "bolt"
        case .faultLines: "waveform.path.ecg"
        case .highVoltageLines: "bolt.horizontal.fill"
        case .rentalYield: "percent"
        }
    }

    var subtitle: String {
        switch self {
        case .zoning: "İmar planı poligonları"
        case .parcels: "Ada / parsel sınırları"
        case .infrastructure: "Yol, su, enerji hatları"
        case .faultLines: "Aktif fay + zemin riski için mesafe"
        case .highVoltageLines: "380/154 kV iletim hatları ve geçiş noktaları"
        case .rentalYield: "İlçe bazlı tahmini kira getirisi (%)"
        }
    }
}

/// Harita altlık görünümü — standart, uydu veya hibrit.
enum MapBaseStyle: String, CaseIterable, Identifiable, Codable {
    case standard
    case satellite
    case hybrid

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: "Standart"
        case .satellite: "Uydu"
        case .hybrid: "Hibrit"
        }
    }

    var subtitle: String {
        switch self {
        case .standard: "Yol, bina ve arazi — gerçekçi yükseklik"
        case .satellite: "Uydu görüntüsü"
        case .hybrid: "Uydu + yol ve etiketler"
        }
    }

    var icon: String {
        switch self {
        case .standard: "map"
        case .satellite: "globe.americas.fill"
        case .hybrid: "square.2.layers.3d"
        }
    }

    private static let storageKey = "lokus_map_base_style"

    static func loadSaved() -> MapBaseStyle {
        guard let raw = UserDefaults.standard.string(forKey: storageKey),
              let style = MapBaseStyle(rawValue: raw) else {
            return .standard
        }
        return style
    }

    func save() {
        UserDefaults.standard.set(rawValue, forKey: Self.storageKey)
    }
}
