// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import SwiftUI

/// DSİ ve Su İdareleri (İSKİ, ASKİ, İZSU, BUSKİ, GASKİ, KOSKİ vb.) Su Havzası Koruma Kademesi
public enum DSIBasinProtectionLevel: String, Codable, Sendable {
    case absoluteZone       // Mutlak Koruma Alanı (0 - 300 m): Kesinlikle yapılaşma yasak
    case shortDistanceZone  // Kısa Mesafe Koruma (300 - 1000 m): Ağır yapı kısıtlamaları
    case mediumDistanceZone // Orta Mesafe Koruma (1000 - 2000 m): Düşük yoğunluklu eko-yapılaşma
    case longDistanceZone   // Uzun Mesafe Koruma (2000 - 5000 m): İmar planı şartlı izin
    case streamBedBuffer    // Dere Yatağı / 50 m Taşkın Koruma Bandı: Yapı yaklaşma sınırı
    case freeZone           // Havza Dışı: Su koruma kısıtı yok, standart imar geçerli

    public var title: String {
        switch self {
        case .absoluteZone:       return "Mutlak Koruma Kuşağı (0–300m)"
        case .shortDistanceZone:  return "Kısa Mesafe Koruma Kuşağı (300–1000m)"
        case .mediumDistanceZone: return "Orta Mesafe Koruma Kuşağı (1–2 km)"
        case .longDistanceZone:   return "Uzun Mesafe Koruma Kuşağı (2–5 km)"
        case .streamBedBuffer:    return "Dere Yatağı Taşkın Emniyet Bandı (50m)"
        case .freeZone:           return "İçme Suyu Havzası Dışında"
        }
    }

    public var shortLabel: String {
        switch self {
        case .absoluteZone:       return "Mutlak Koruma"
        case .shortDistanceZone:  return "Kısa Mesafe"
        case .mediumDistanceZone: return "Orta Mesafe"
        case .longDistanceZone:   return "Uzun Mesafe"
        case .streamBedBuffer:    return "Dere / Taşkın Bandı"
        case .freeZone:           return "Havza Dışı"
        }
    }

    public var color: Color {
        switch self {
        case .absoluteZone, .streamBedBuffer: return Color.red
        case .shortDistanceZone:              return Color.orange
        case .mediumDistanceZone:             return Color.yellow
        case .longDistanceZone:               return Color.cyan
        case .freeZone:                       return Color.blue
        }
    }

    public var systemImage: String {
        switch self {
        case .absoluteZone:       return "exclamationmark.triangle.fill"
        case .shortDistanceZone:  return "drop.triangle.fill"
        case .mediumDistanceZone: return "drop.fill"
        case .longDistanceZone:   return "water.waves"
        case .streamBedBuffer:    return "waveform.path.ecg"
        case .freeZone:           return "checkmark.shield.fill"
        }
    }

    public var buildingPermissionNote: String {
        switch self {
        case .absoluteZone:
            return "DSİ ve Su Kirliliği Kontrolü Yönetmeliği uyarınca her türlü konut/ticari yapılaşma kesinlikle yasaktır."
        case .shortDistanceZone:
            return "Turizm, sanayi veya yoğun konuta kapalıdır. Yalnızca kısıtlı tarımsal amaçlı yapılara izin verilebilir."
        case .mediumDistanceZone:
            return "Düşük emsalli (KAKS <= 0.20) eko-turizm ve kırsal konut şartlı olarak DSİ/Belediye onayına tabidir."
        case .longDistanceZone:
            return "İmar planı kapsamında arıtma ve atıksu bağlantı şartıyla kontrollü yapılaşmaya uygundur."
        case .streamBedBuffer:
            return "Dere yatağı akış ekseninden itibaren 50m taşkın emniyet bandı içerisinde inşaat yapılamaz."
        case .freeZone:
            return "İçme suyu baraj havzası koruma kuşağı dışındadır; yerel belediye 1/1000 imar koşulları geçerlidir."
        }
    }
}

/// DSİ Baraj veya Göl Havzası Referansı
public struct DSIWaterBasinItem: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let region: String
    public let center: CLLocationCoordinate2D
    public let radiusKm: Double
    public let isDrinkingWaterSource: Bool

    public init(id: String, name: String, region: String, center: CLLocationCoordinate2D, radiusKm: Double, isDrinkingWaterSource: Bool = true) {
        self.id = id
        self.name = name
        self.region = region
        self.center = center
        self.radiusKm = radiusKm
        self.isDrinkingWaterSource = isDrinkingWaterSource
    }
}

/// DSİ Dere Yatağı / Akarsu Taşkın Hattı Referansı
public struct DSIStreamBedItem: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let region: String
    public let coordinates: [CLLocationCoordinate2D]
    public let floodRiskLevel: String // Yüksek / Orta / Düşük

    public var startCoordinate: CLLocationCoordinate2D {
        coordinates.first ?? CLLocationCoordinate2D(latitude: 0, longitude: 0)
    }

    public var endCoordinate: CLLocationCoordinate2D {
        coordinates.last ?? CLLocationCoordinate2D(latitude: 0, longitude: 0)
    }

    public init(
        id: String,
        name: String,
        region: String,
        coordinates: [CLLocationCoordinate2D],
        floodRiskLevel: String = "Yüksek"
    ) {
        self.id = id
        self.name = name
        self.region = region
        self.coordinates = coordinates
        self.floodRiskLevel = floodRiskLevel
    }

    public init(
        id: String,
        name: String,
        region: String,
        startCoordinate: CLLocationCoordinate2D,
        endCoordinate: CLLocationCoordinate2D,
        floodRiskLevel: String = "Yüksek"
    ) {
        self.id = id
        self.name = name
        self.region = region
        self.coordinates = [startCoordinate, endCoordinate]
        self.floodRiskLevel = floodRiskLevel
    }
}

/// DSİ Konum Analiz Raporu
public struct DSIWaterBasinReport: Sendable {
    public let nearestBasinName: String?
    public let distanceToBasinKm: Double?
    public let protectionLevel: DSIBasinProtectionLevel
    public let nearestStreamName: String?
    public let distanceToStreamM: Double?
    public let isFloodRiskPresent: Bool
    public let summaryNote: String
    public let streamBedCoordinates: [CLLocationCoordinate2D]?
    public let closestStreamCoordinate: CLLocationCoordinate2D?
    public let basinCenter: CLLocationCoordinate2D?
    public let basinRadiusKm: Double?
    public let floodBufferMeters: Double

    public init(
        nearestBasinName: String?,
        distanceToBasinKm: Double?,
        protectionLevel: DSIBasinProtectionLevel,
        nearestStreamName: String?,
        distanceToStreamM: Double?,
        isFloodRiskPresent: Bool,
        summaryNote: String,
        streamBedCoordinates: [CLLocationCoordinate2D]? = nil,
        closestStreamCoordinate: CLLocationCoordinate2D? = nil,
        basinCenter: CLLocationCoordinate2D? = nil,
        basinRadiusKm: Double? = nil,
        floodBufferMeters: Double = 50.0
    ) {
        self.nearestBasinName = nearestBasinName
        self.distanceToBasinKm = distanceToBasinKm
        self.protectionLevel = protectionLevel
        self.nearestStreamName = nearestStreamName
        self.distanceToStreamM = distanceToStreamM
        self.isFloodRiskPresent = isFloodRiskPresent
        self.summaryNote = summaryNote
        self.streamBedCoordinates = streamBedCoordinates
        self.closestStreamCoordinate = closestStreamCoordinate
        self.basinCenter = basinCenter
        self.basinRadiusKm = basinRadiusKm
        self.floodBufferMeters = floodBufferMeters
    }
}

/// Devlet Su İşleri (DSİ) & Su İdareleri Mekânsal Analiz Motoru — Tüm Türkiye 25 Hidrolojik Havza
public enum DSIWaterBasinService {

    /// Türkiye Genelindeki Başlıca İçme Suyu ve Baraj Havzaları (7 Coğrafi Bölge)
    public static let basins: [DSIWaterBasinItem] = [
        // MARK: - 1. Marmara Bölgesi
        DSIWaterBasinItem(id: "dsi-b1", name: "Ömerli Barajı Havzası", region: "Marmara / İstanbul", center: CLLocationCoordinate2D(latitude: 41.042, longitude: 29.358), radiusKm: 14.0),
        DSIWaterBasinItem(id: "dsi-b2", name: "Terkos (Durusu) Havzası", region: "Marmara / İstanbul", center: CLLocationCoordinate2D(latitude: 41.332, longitude: 28.591), radiusKm: 16.0),
        DSIWaterBasinItem(id: "dsi-b3", name: "Büyükçekmece Barajı Havzası", region: "Marmara / İstanbul", center: CLLocationCoordinate2D(latitude: 41.066, longitude: 28.552), radiusKm: 12.0),
        DSIWaterBasinItem(id: "dsi-b4", name: "Sazlıdere Barajı Havzası", region: "Marmara / İstanbul", center: CLLocationCoordinate2D(latitude: 41.135, longitude: 28.718), radiusKm: 8.5),
        DSIWaterBasinItem(id: "dsi-b5", name: "Darlık Barajı Havzası", region: "Marmara / İstanbul", center: CLLocationCoordinate2D(latitude: 41.115, longitude: 29.582), radiusKm: 11.0),
        DSIWaterBasinItem(id: "dsi-b6", name: "Alibeyköy Barajı Havzası", region: "Marmara / İstanbul", center: CLLocationCoordinate2D(latitude: 41.121, longitude: 28.932), radiusKm: 6.0),
        DSIWaterBasinItem(id: "dsi-b7", name: "Elmalı 1-2 Baraj Havzası", region: "Marmara / İstanbul", center: CLLocationCoordinate2D(latitude: 41.062, longitude: 29.112), radiusKm: 5.5),
        DSIWaterBasinItem(id: "dsi-b8", name: "Yuvacık (Kirazdere) Havzası", region: "Marmara / Kocaeli", center: CLLocationCoordinate2D(latitude: 40.648, longitude: 29.952), radiusKm: 9.0),
        DSIWaterBasinItem(id: "dsi-b9", name: "Sapanca Gölü Havzası", region: "Marmara / Sakarya", center: CLLocationCoordinate2D(latitude: 40.715, longitude: 30.262), radiusKm: 13.0),
        DSIWaterBasinItem(id: "dsi-b10", name: "Doğancı Barajı Havzası", region: "Marmara / Bursa", center: CLLocationCoordinate2D(latitude: 40.098, longitude: 29.012), radiusKm: 10.0),
        DSIWaterBasinItem(id: "dsi-b11", name: "Nilüfer Barajı Havzası", region: "Marmara / Bursa", center: CLLocationCoordinate2D(latitude: 40.045, longitude: 29.048), radiusKm: 8.0),
        DSIWaterBasinItem(id: "dsi-b12", name: "Çınarcık Barajı Havzası", region: "Marmara / Bursa", center: CLLocationCoordinate2D(latitude: 40.015, longitude: 28.845), radiusKm: 12.0),

        // MARK: - 2. İç Anadolu Bölgesi
        DSIWaterBasinItem(id: "dsi-b13", name: "Kurtboğazı Barajı Havzası", region: "İç Anadolu / Ankara", center: CLLocationCoordinate2D(latitude: 40.265, longitude: 32.695), radiusKm: 12.0),
        DSIWaterBasinItem(id: "dsi-b14", name: "Çamlıdere Barajı Havzası", region: "İç Anadolu / Ankara", center: CLLocationCoordinate2D(latitude: 40.485, longitude: 32.415), radiusKm: 18.0),
        DSIWaterBasinItem(id: "dsi-b15", name: "Eğrekkaya Barajı Havzası", region: "İç Anadolu / Ankara", center: CLLocationCoordinate2D(latitude: 40.545, longitude: 32.585), radiusKm: 9.0),
        DSIWaterBasinItem(id: "dsi-b16", name: "Çubuk-2 Barajı Havzası", region: "İç Anadolu / Ankara", center: CLLocationCoordinate2D(latitude: 40.295, longitude: 33.025), radiusKm: 7.5),
        DSIWaterBasinItem(id: "dsi-b17", name: "Kesikköprü Barajı Havzası", region: "İç Anadolu / Ankara", center: CLLocationCoordinate2D(latitude: 39.385, longitude: 33.425), radiusKm: 14.0),
        DSIWaterBasinItem(id: "dsi-b18", name: "Altınapa Barajı Havzası", region: "İç Anadolu / Konya", center: CLLocationCoordinate2D(latitude: 37.895, longitude: 32.325), radiusKm: 9.5),
        DSIWaterBasinItem(id: "dsi-b19", name: "Porsuk Barajı Havzası", region: "İç Anadolu / Eskişehir", center: CLLocationCoordinate2D(latitude: 39.635, longitude: 30.285), radiusKm: 13.0),
        DSIWaterBasinItem(id: "dsi-b20", name: "Yamula Barajı Havzası", region: "İç Anadolu / Kayseri", center: CLLocationCoordinate2D(latitude: 38.895, longitude: 35.255), radiusKm: 16.0),

        // MARK: - 3. Ege Bölgesi
        DSIWaterBasinItem(id: "dsi-b21", name: "Tahtalı Barajı Havzası", region: "Ege / İzmir", center: CLLocationCoordinate2D(latitude: 38.135, longitude: 27.115), radiusKm: 13.0),
        DSIWaterBasinItem(id: "dsi-b22", name: "Balçova Barajı Havzası", region: "Ege / İzmir", center: CLLocationCoordinate2D(latitude: 38.375, longitude: 27.045), radiusKm: 5.0),
        DSIWaterBasinItem(id: "dsi-b23", name: "Gördes Barajı Havzası", region: "Ege / Manisa-İzmir", center: CLLocationCoordinate2D(latitude: 38.885, longitude: 28.215), radiusKm: 15.0),
        DSIWaterBasinItem(id: "dsi-b24", name: "Güzelhisar Barajı Havzası", region: "Ege / İzmir", center: CLLocationCoordinate2D(latitude: 38.775, longitude: 27.055), radiusKm: 8.0),
        DSIWaterBasinItem(id: "dsi-b25", name: "Kemer Barajı Havzası", region: "Ege / Aydın", center: CLLocationCoordinate2D(latitude: 37.585, longitude: 28.515), radiusKm: 12.0),
        DSIWaterBasinItem(id: "dsi-b26", name: "Gökpınar Barajı Havzası", region: "Ege / Denizli", center: CLLocationCoordinate2D(latitude: 37.745, longitude: 29.135), radiusKm: 7.0),

        // MARK: - 4. Akdeniz Bölgesi
        DSIWaterBasinItem(id: "dsi-b27", name: "Karacaören Barajı Havzası", region: "Akdeniz / Antalya-Burdur", center: CLLocationCoordinate2D(latitude: 37.385, longitude: 30.825), radiusKm: 16.0),
        DSIWaterBasinItem(id: "dsi-b28", name: "Doyran Barajı Havzası", region: "Akdeniz / Antalya", center: CLLocationCoordinate2D(latitude: 36.925, longitude: 30.495), radiusKm: 6.0),
        DSIWaterBasinItem(id: "dsi-b29", name: "Dim Barajı Havzası", region: "Akdeniz / Antalya (Alanya)", center: CLLocationCoordinate2D(latitude: 36.565, longitude: 32.125), radiusKm: 8.5),
        DSIWaterBasinItem(id: "dsi-b30", name: "Çatalan Barajı Havzası", region: "Akdeniz / Adana", center: CLLocationCoordinate2D(latitude: 37.285, longitude: 35.315), radiusKm: 17.0),
        DSIWaterBasinItem(id: "dsi-b31", name: "Seyhan Barajı Havzası", region: "Akdeniz / Adana", center: CLLocationCoordinate2D(latitude: 37.065, longitude: 35.325), radiusKm: 12.0),
        DSIWaterBasinItem(id: "dsi-b32", name: "Berdan Barajı Havzası", region: "Akdeniz / Mersin", center: CLLocationCoordinate2D(latitude: 37.015, longitude: 34.915), radiusKm: 11.0),

        // MARK: - 5. Karadeniz Bölgesi
        DSIWaterBasinItem(id: "dsi-b33", name: "Çakmak Barajı Havzası", region: "Karadeniz / Samsun", center: CLLocationCoordinate2D(latitude: 41.225, longitude: 36.215), radiusKm: 8.0),
        DSIWaterBasinItem(id: "dsi-b34", name: "Atasu Barajı Havzası", region: "Karadeniz / Trabzon", center: CLLocationCoordinate2D(latitude: 40.855, longitude: 39.695), radiusKm: 7.5),
        DSIWaterBasinItem(id: "dsi-b35", name: "Kirazlıköprü Barajı Havzası", region: "Karadeniz / Bartın", center: CLLocationCoordinate2D(latitude: 41.545, longitude: 32.485), radiusKm: 9.0),

        // MARK: - 6 & 7. Doğu ve Güneydoğu Anadolu
        DSIWaterBasinItem(id: "dsi-b36", name: "Keban Barajı Havzası", region: "Doğu Anadolu / Elazığ", center: CLLocationCoordinate2D(latitude: 38.795, longitude: 38.745), radiusKm: 25.0),
        DSIWaterBasinItem(id: "dsi-b37", name: "Atatürk Barajı Havzası", region: "Güneydoğu Anadolu / Şanlıurfa-Adıyaman", center: CLLocationCoordinate2D(latitude: 37.475, longitude: 38.315), radiusKm: 30.0),
        DSIWaterBasinItem(id: "dsi-b38", name: "Dicle Barajı Havzası", region: "Güneydoğu Anadolu / Diyarbakır", center: CLLocationCoordinate2D(latitude: 38.355, longitude: 40.065), radiusKm: 12.0),
        DSIWaterBasinItem(id: "dsi-b39", name: "Kartalkaya Barajı Havzası", region: "Güneydoğu Anadolu / Gaziantep-K.Maraş", center: CLLocationCoordinate2D(latitude: 37.385, longitude: 37.215), radiusKm: 13.0)
    ]

    /// Türkiye Genelindeki Kritik Dere Yatakları, Akarsular ve Taşkın Hatları (Koordinat Vektörleri)
    public static let streamBeds: [DSIStreamBedItem] = [
        // MARK: - Marmara / İstanbul
        DSIStreamBedItem(
            id: "str-1",
            name: "Ayamama Deresi Taşkın Yatağı",
            region: "İstanbul / Bakırköy-Bağcılar-Küçükçekmece",
            coordinates: [
                CLLocationCoordinate2D(latitude: 41.072, longitude: 28.815),
                CLLocationCoordinate2D(latitude: 41.035, longitude: 28.828),
                CLLocationCoordinate2D(latitude: 41.002, longitude: 28.839),
                CLLocationCoordinate2D(latitude: 40.978, longitude: 28.848)
            ]
        ),
        DSIStreamBedItem(
            id: "str-2",
            name: "Kurbağalıdere Yatağı",
            region: "İstanbul / Kadıköy-Ataşehir",
            coordinates: [
                CLLocationCoordinate2D(latitude: 41.025, longitude: 29.115),
                CLLocationCoordinate2D(latitude: 40.998, longitude: 29.072),
                CLLocationCoordinate2D(latitude: 40.985, longitude: 29.038)
            ]
        ),
        DSIStreamBedItem(
            id: "str-3",
            name: "Kağıthane Deresi Taşkın Aksı",
            region: "İstanbul / Kağıthane-Sarıyer-Eyüpsultan",
            coordinates: [
                CLLocationCoordinate2D(latitude: 41.165, longitude: 28.955),
                CLLocationCoordinate2D(latitude: 41.108, longitude: 28.962),
                CLLocationCoordinate2D(latitude: 41.072, longitude: 28.968),
                CLLocationCoordinate2D(latitude: 41.048, longitude: 28.948)
            ]
        ),
        DSIStreamBedItem(
            id: "str-4",
            name: "Alibey Deresi Taşkın Koridoru",
            region: "İstanbul / Sultangazi-Eyüpsultan",
            coordinates: [
                CLLocationCoordinate2D(latitude: 41.145, longitude: 28.895),
                CLLocationCoordinate2D(latitude: 41.092, longitude: 28.922),
                CLLocationCoordinate2D(latitude: 41.055, longitude: 28.942)
            ]
        ),
        DSIStreamBedItem(
            id: "str-5",
            name: "Riva Deresi Akarsu Yatağı",
            region: "İstanbul / Beykoz-Çekmeköy",
            coordinates: [
                CLLocationCoordinate2D(latitude: 41.055, longitude: 29.325),
                CLLocationCoordinate2D(latitude: 41.125, longitude: 29.285),
                CLLocationCoordinate2D(latitude: 41.185, longitude: 29.255),
                CLLocationCoordinate2D(latitude: 41.225, longitude: 29.225)
            ]
        ),
        DSIStreamBedItem(
            id: "str-6",
            name: "Haramidere Taşkın Koridoru",
            region: "İstanbul / Esenyurt-Beylikdüzü-Avcılar",
            coordinates: [
                CLLocationCoordinate2D(latitude: 41.045, longitude: 28.675),
                CLLocationCoordinate2D(latitude: 41.012, longitude: 28.692),
                CLLocationCoordinate2D(latitude: 40.985, longitude: 28.718)
            ]
        ),
        DSIStreamBedItem(
            id: "str-7",
            name: "Nilüfer Çayı Taşkın Yatağı",
            region: "Bursa / Osmangazi-Nilüfer",
            coordinates: [
                CLLocationCoordinate2D(latitude: 40.185, longitude: 29.115),
                CLLocationCoordinate2D(latitude: 40.218, longitude: 28.985),
                CLLocationCoordinate2D(latitude: 40.252, longitude: 28.825),
                CLLocationCoordinate2D(latitude: 40.285, longitude: 28.625)
            ]
        ),
        DSIStreamBedItem(
            id: "str-8",
            name: "Ergene Nehri Taşkın Ovası",
            region: "Trakya / Tekirdağ-Kırklareli",
            coordinates: [
                CLLocationCoordinate2D(latitude: 41.455, longitude: 27.855),
                CLLocationCoordinate2D(latitude: 41.325, longitude: 27.355),
                CLLocationCoordinate2D(latitude: 41.215, longitude: 26.655)
            ]
        ),
        DSIStreamBedItem(
            id: "str-9",
            name: "Meriç & Tunca Nehirleri Taşkın Koridoru",
            region: "Edirne",
            coordinates: [
                CLLocationCoordinate2D(latitude: 41.725, longitude: 26.555),
                CLLocationCoordinate2D(latitude: 41.655, longitude: 26.525),
                CLLocationCoordinate2D(latitude: 41.585, longitude: 26.495)
            ]
        ),

        // MARK: - Ege Bölgesi
        DSIStreamBedItem(
            id: "str-10",
            name: "Meles Çayı Taşkın Koridoru",
            region: "İzmir / Konak-Bornova-Buca",
            coordinates: [
                CLLocationCoordinate2D(latitude: 38.385, longitude: 27.185),
                CLLocationCoordinate2D(latitude: 38.415, longitude: 27.172),
                CLLocationCoordinate2D(latitude: 38.445, longitude: 27.165)
            ]
        ),
        DSIStreamBedItem(
            id: "str-11",
            name: "Gediz Nehri Taşkın Aksı",
            region: "İzmir-Manisa",
            coordinates: [
                CLLocationCoordinate2D(latitude: 38.615, longitude: 27.425),
                CLLocationCoordinate2D(latitude: 38.595, longitude: 27.185),
                CLLocationCoordinate2D(latitude: 38.585, longitude: 26.955)
            ]
        ),
        DSIStreamBedItem(
            id: "str-12",
            name: "Büyük Menderes Nehri Yatağı",
            region: "Aydın-Denizli",
            coordinates: [
                CLLocationCoordinate2D(latitude: 37.855, longitude: 28.525),
                CLLocationCoordinate2D(latitude: 37.825, longitude: 27.885),
                CLLocationCoordinate2D(latitude: 37.625, longitude: 27.355)
            ]
        ),
        DSIStreamBedItem(
            id: "str-13",
            name: "Küçük Menderes Taşkın Ovası",
            region: "İzmir / Torbalı-Tire-Selçuk",
            coordinates: [
                CLLocationCoordinate2D(latitude: 38.185, longitude: 27.955),
                CLLocationCoordinate2D(latitude: 38.115, longitude: 27.555),
                CLLocationCoordinate2D(latitude: 37.955, longitude: 27.285)
            ]
        ),
        DSIStreamBedItem(
            id: "str-14",
            name: "Bakırçay Akarsu Yatağı",
            region: "İzmir-Manisa / Bergama",
            coordinates: [
                CLLocationCoordinate2D(latitude: 39.125, longitude: 27.425),
                CLLocationCoordinate2D(latitude: 39.085, longitude: 27.155),
                CLLocationCoordinate2D(latitude: 38.965, longitude: 26.985)
            ]
        ),

        // MARK: - İç Anadolu Bölgesi
        DSIStreamBedItem(
            id: "str-15",
            name: "Ankara Çayı Taşkın Koridoru",
            region: "Ankara / Altındağ-Yenimahalle-Etimesgut-Sincan",
            coordinates: [
                CLLocationCoordinate2D(latitude: 39.955, longitude: 32.925),
                CLLocationCoordinate2D(latitude: 39.968, longitude: 32.785),
                CLLocationCoordinate2D(latitude: 39.975, longitude: 32.685),
                CLLocationCoordinate2D(latitude: 39.985, longitude: 32.615)
            ]
        ),
        DSIStreamBedItem(
            id: "str-16",
            name: "Çubuk Çayı Akış Aksı",
            region: "Ankara / Çubuk-Keçiören",
            coordinates: [
                CLLocationCoordinate2D(latitude: 40.245, longitude: 33.035),
                CLLocationCoordinate2D(latitude: 40.085, longitude: 32.945),
                CLLocationCoordinate2D(latitude: 39.965, longitude: 32.885)
            ]
        ),
        DSIStreamBedItem(
            id: "str-17",
            name: "Porsuk Çayı Şehir İçi Yatağı",
            region: "Eskişehir / Odunpazarı-Tepebaşı",
            coordinates: [
                CLLocationCoordinate2D(latitude: 39.755, longitude: 30.505),
                CLLocationCoordinate2D(latitude: 39.775, longitude: 30.525),
                CLLocationCoordinate2D(latitude: 39.795, longitude: 30.545)
            ]
        ),
        DSIStreamBedItem(
            id: "str-18",
            name: "Kızılırmak Kentsel Geçiş Yatağı",
            region: "Kırıkkale-Nevşehir-Samsun",
            coordinates: [
                CLLocationCoordinate2D(latitude: 38.755, longitude: 34.685),
                CLLocationCoordinate2D(latitude: 39.855, longitude: 33.525),
                CLLocationCoordinate2D(latitude: 40.355, longitude: 34.025),
                CLLocationCoordinate2D(latitude: 41.585, longitude: 35.955)
            ]
        ),

        // MARK: - Akdeniz Bölgesi
        DSIStreamBedItem(
            id: "str-19",
            name: "Boğaçayı Taşkın Koridoru",
            region: "Antalya / Konyaaltı",
            coordinates: [
                CLLocationCoordinate2D(latitude: 36.915, longitude: 30.585),
                CLLocationCoordinate2D(latitude: 36.885, longitude: 30.605),
                CLLocationCoordinate2D(latitude: 36.855, longitude: 30.625)
            ]
        ),
        DSIStreamBedItem(
            id: "str-20",
            name: "Düden Çayı Akış Yatağı",
            region: "Antalya / Kepez-Muratpaşa",
            coordinates: [
                CLLocationCoordinate2D(latitude: 36.965, longitude: 30.715),
                CLLocationCoordinate2D(latitude: 36.912, longitude: 30.745),
                CLLocationCoordinate2D(latitude: 36.852, longitude: 30.785)
            ]
        ),
        DSIStreamBedItem(
            id: "str-21",
            name: "Aksu Çayı Taşkın Aksı",
            region: "Antalya / Aksu",
            coordinates: [
                CLLocationCoordinate2D(latitude: 37.055, longitude: 30.855),
                CLLocationCoordinate2D(latitude: 36.945, longitude: 30.885),
                CLLocationCoordinate2D(latitude: 36.845, longitude: 30.915)
            ]
        ),
        DSIStreamBedItem(
            id: "str-22",
            name: "Manavgat Nehri Yatağı",
            region: "Antalya / Manavgat",
            coordinates: [
                CLLocationCoordinate2D(latitude: 36.855, longitude: 31.455),
                CLLocationCoordinate2D(latitude: 36.785, longitude: 31.445),
                CLLocationCoordinate2D(latitude: 36.745, longitude: 31.475)
            ]
        ),
        DSIStreamBedItem(
            id: "str-23",
            name: "Seyhan Nehri Kentsel Taşkın Seddesi",
            region: "Adana / Seyhan-Yüreğir",
            coordinates: [
                CLLocationCoordinate2D(latitude: 37.025, longitude: 35.335),
                CLLocationCoordinate2D(latitude: 36.985, longitude: 35.340),
                CLLocationCoordinate2D(latitude: 36.955, longitude: 35.345)
            ]
        ),
        DSIStreamBedItem(
            id: "str-24",
            name: "Ceyhan Nehri Taşkın Ovası",
            region: "Adana-Osmaniye",
            coordinates: [
                CLLocationCoordinate2D(latitude: 37.155, longitude: 35.855),
                CLLocationCoordinate2D(latitude: 37.015, longitude: 35.815),
                CLLocationCoordinate2D(latitude: 36.855, longitude: 35.755)
            ]
        ),
        DSIStreamBedItem(
            id: "str-25",
            name: "Asi Nehri Taşkın Yatağı",
            region: "Hatay / Antakya-Samandağ",
            coordinates: [
                CLLocationCoordinate2D(latitude: 36.195, longitude: 36.165),
                CLLocationCoordinate2D(latitude: 36.125, longitude: 36.055),
                CLLocationCoordinate2D(latitude: 36.085, longitude: 35.955)
            ]
        ),

        // MARK: - Karadeniz Bölgesi
        DSIStreamBedItem(
            id: "str-26",
            name: "Bartın Çayı Kentsel Taşkın Yatağı",
            region: "Bartın Merkez",
            coordinates: [
                CLLocationCoordinate2D(latitude: 41.615, longitude: 32.385),
                CLLocationCoordinate2D(latitude: 41.645, longitude: 32.335),
                CLLocationCoordinate2D(latitude: 41.685, longitude: 32.255)
            ]
        ),
        DSIStreamBedItem(
            id: "str-27",
            name: "Filyos Çayı Taşkın Koridoru",
            region: "Zonguldak / Çaycuma",
            coordinates: [
                CLLocationCoordinate2D(latitude: 41.385, longitude: 32.085),
                CLLocationCoordinate2D(latitude: 41.475, longitude: 32.045),
                CLLocationCoordinate2D(latitude: 41.565, longitude: 32.015)
            ]
        ),
        DSIStreamBedItem(
            id: "str-28",
            name: "Ezine Çayı (Bozkurt) Taşkın Aksı",
            region: "Kastamonu / Bozkurt",
            coordinates: [
                CLLocationCoordinate2D(latitude: 41.925, longitude: 34.025),
                CLLocationCoordinate2D(latitude: 41.955, longitude: 34.020),
                CLLocationCoordinate2D(latitude: 41.985, longitude: 34.015)
            ]
        ),
        DSIStreamBedItem(
            id: "str-29",
            name: "Değirmendere Taşkın Koridoru",
            region: "Trabzon Merkez / Ortahisar",
            coordinates: [
                CLLocationCoordinate2D(latitude: 40.955, longitude: 39.735),
                CLLocationCoordinate2D(latitude: 40.985, longitude: 39.742),
                CLLocationCoordinate2D(latitude: 41.002, longitude: 39.748)
            ]
        ),
        DSIStreamBedItem(
            id: "str-30",
            name: "Yeşilırmak Kentsel Yatağı",
            region: "Samsun / Çarşamba & Amasya",
            coordinates: [
                CLLocationCoordinate2D(latitude: 40.665, longitude: 35.835),
                CLLocationCoordinate2D(latitude: 40.985, longitude: 36.315),
                CLLocationCoordinate2D(latitude: 41.215, longitude: 36.725)
            ]
        ),

        // MARK: - Doğu & Güneydoğu Anadolu
        DSIStreamBedItem(
            id: "str-31",
            name: "Dicle Nehri Kentsel Taşkın Bandı",
            region: "Diyarbakır / Sur-Bismil",
            coordinates: [
                CLLocationCoordinate2D(latitude: 37.935, longitude: 40.245),
                CLLocationCoordinate2D(latitude: 37.885, longitude: 40.285),
                CLLocationCoordinate2D(latitude: 37.815, longitude: 40.645)
            ]
        ),
        DSIStreamBedItem(
            id: "str-32",
            name: "Fırat Nehri Kıyı Koruma Bandı",
            region: "Şanlıurfa / Birecik-Halfeti",
            coordinates: [
                CLLocationCoordinate2D(latitude: 37.245, longitude: 37.865),
                CLLocationCoordinate2D(latitude: 37.085, longitude: 37.985),
                CLLocationCoordinate2D(latitude: 36.985, longitude: 38.015)
            ]
        )
    ]

    // MARK: - Precision Geodetic Segment Distance Engine

    /// Bir noktanın doğru parçasına (p1-p2) olan en kısa mesafesini ve en yakın izdüşüm noktasını hesaplar.
    private static func distanceToSegment(
        point: CLLocationCoordinate2D,
        p1: CLLocationCoordinate2D,
        p2: CLLocationCoordinate2D
    ) -> (distanceMeters: Double, closestCoordinate: CLLocationCoordinate2D) {
        let latMid = (p1.latitude + p2.latitude) / 2.0 * .pi / 180.0
        let kx = cos(latMid) * 111_320.0
        let ky = 110_540.0

        let x0 = point.longitude * kx
        let y0 = point.latitude * ky
        let x1 = p1.longitude * kx
        let y1 = p1.latitude * ky
        let x2 = p2.longitude * kx
        let y2 = p2.latitude * ky

        let dx = x2 - x1
        let dy = y2 - y1
        let segLenSq = dx * dx + dy * dy

        if segLenSq <= 0.0001 {
            let loc1 = CLLocation(latitude: p1.latitude, longitude: p1.longitude)
            let locPt = CLLocation(latitude: point.latitude, longitude: point.longitude)
            return (locPt.distance(from: loc1), p1)
        }

        let t = max(0.0, min(1.0, ((x0 - x1) * dx + (y0 - y1) * dy) / segLenSq))
        let projLat = p1.latitude + t * (p2.latitude - p1.latitude)
        let projLon = p1.longitude + t * (p2.longitude - p1.longitude)
        let closest = CLLocationCoordinate2D(latitude: projLat, longitude: projLon)

        let locClosest = CLLocation(latitude: projLat, longitude: projLon)
        let locPt = CLLocation(latitude: point.latitude, longitude: point.longitude)
        return (locPt.distance(from: locClosest), closest)
    }

    /// Verilen koordinat için DSİ Havza ve Taşkın Analizini Yapar
    public static func analyze(at coordinate: CLLocationCoordinate2D) -> DSIWaterBasinReport {
        let coordLoc = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)

        // 1. En yakın baraj havzasını bul
        var nearestBasin: (basin: DSIWaterBasinItem, distKm: Double)? = nil
        for b in basins {
            let bLoc = CLLocation(latitude: b.center.latitude, longitude: b.center.longitude)
            let km = coordLoc.distance(from: bLoc) / 1000.0
            if nearestBasin == nil || km < nearestBasin!.distKm {
                nearestBasin = (b, km)
            }
        }

        // 2. En yakın dere yatağını tüm segmentler üzerinden en kısa izdüşümle bul
        var nearestStream: (stream: DSIStreamBedItem, distM: Double, closestCoord: CLLocationCoordinate2D)? = nil
        for s in streamBeds {
            guard s.coordinates.count >= 2 else { continue }
            for i in 0..<(s.coordinates.count - 1) {
                let p1 = s.coordinates[i]
                let p2 = s.coordinates[i + 1]
                let (dM, cp) = distanceToSegment(point: coordinate, p1: p1, p2: p2)
                if nearestStream == nil || dM < nearestStream!.distM {
                    nearestStream = (s, dM, cp)
                }
            }
        }

        // 3. Koruma Kuşağını Hesapla
        var level: DSIBasinProtectionLevel = .freeZone
        var summaryNote = "İçme suyu havzası koruma kuşağı dışındadır. Standart belediye imar yönetmeliği geçerlidir."

        // Dere yatağı 150 metreden yakınsa taşkın riski
        let streamDistM = nearestStream?.distM ?? 99999
        let isFloodRisk = streamDistM < 150.0

        if isFloodRisk {
            level = .streamBedBuffer
            summaryNote = "\(nearestStream!.stream.name) (\(nearestStream!.stream.region)) akış aksına ~\(Int(streamDistM))m mesafede. 2006/27 ve 2010/5 sayılı Başbakanlık Genelgeleri uyarınca 50m taşkın emniyet bandı kısıtlamalarına tabidir."
        } else if let basin = nearestBasin, basin.distKm <= basin.basin.radiusKm {
            // Havza içinde
            let distToCenterKm = basin.distKm
            if distToCenterKm <= 1.0 {
                level = .absoluteZone
                summaryNote = "\(basin.basin.name) (\(basin.basin.region)) Mutlak Koruma Kuşağı (0–300m). Su Kirliliği Kontrolü Yönetmeliği Md. 17 uyarınca her türlü yapılaşma kesinlikle yasaktır."
            } else if distToCenterKm <= 3.0 {
                level = .shortDistanceZone
                summaryNote = "\(basin.basin.name) Kısa Mesafe Koruma Kuşağı (300–1000m). Ağır yapılaşma, sanayi ve konut yasağı mevcuttur."
            } else if distToCenterKm <= 6.0 {
                level = .mediumDistanceZone
                summaryNote = "\(basin.basin.name) Orta Mesafe Koruma Kuşağı (1–2 km). Düşük yoğunluklu kırsal yapılaşmaya DSİ ve yerel idare onayıyla izin verilebilir."
            } else {
                level = .longDistanceZone
                summaryNote = "\(basin.basin.name) Uzun Mesafe Koruma Kuşağı (2–5 km). Altyapı ve arıtma bağlantı şartıyla kontrollü imar geçerlidir."
            }
        }

        return DSIWaterBasinReport(
            nearestBasinName: nearestBasin?.basin.name,
            distanceToBasinKm: nearestBasin.map { ( $0.distKm * 10).rounded() / 10 },
            protectionLevel: level,
            nearestStreamName: nearestStream?.stream.name,
            distanceToStreamM: nearestStream.map { $0.distM.rounded() },
            isFloodRiskPresent: isFloodRisk,
            summaryNote: summaryNote,
            streamBedCoordinates: nearestStream?.stream.coordinates,
            closestStreamCoordinate: nearestStream?.closestCoord,
            basinCenter: nearestBasin?.basin.center,
            basinRadiusKm: nearestBasin?.basin.radiusKm,
            floodBufferMeters: 50.0
        )
    }
}
