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

/// DSİ Dere Yatağı / Akarsu Referansı
public struct DSIStreamBedItem: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let region: String
    public let startCoordinate: CLLocationCoordinate2D
    public let endCoordinate: CLLocationCoordinate2D
    public let floodRiskLevel: String // Yüksek / Orta / Düşük

    public init(id: String, name: String, region: String, startCoordinate: CLLocationCoordinate2D, endCoordinate: CLLocationCoordinate2D, floodRiskLevel: String = "Yüksek") {
        self.id = id
        self.name = name
        self.region = region
        self.startCoordinate = startCoordinate
        self.endCoordinate = endCoordinate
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
        DSIWaterBasinItem(id: "dsi-b5", name: "Darlık Barajı Havzası", region: "Marmara / İstanbul", center: CLLocationCoordinate2D(latitude: 41.132, longitude: 29.585), radiusKm: 10.0),
        DSIWaterBasinItem(id: "dsi-b6", name: "Elmalı Barajı Havzası", region: "Marmara / İstanbul", center: CLLocationCoordinate2D(latitude: 41.061, longitude: 29.112), radiusKm: 5.5),
        DSIWaterBasinItem(id: "dsi-b7", name: "Doğancı & Nilüfer Baraj Havzası", region: "Marmara / Bursa", center: CLLocationCoordinate2D(latitude: 40.085, longitude: 28.985), radiusKm: 14.0),
        DSIWaterBasinItem(id: "dsi-b8", name: "Yuvacık (Kirazdere) Baraj Havzası", region: "Marmara / Kocaeli", center: CLLocationCoordinate2D(latitude: 40.645, longitude: 29.955), radiusKm: 12.0),
        DSIWaterBasinItem(id: "dsi-b9", name: "Sapanca Gölü Koruma Havzası", region: "Marmara / Sakarya", center: CLLocationCoordinate2D(latitude: 40.715, longitude: 30.255), radiusKm: 15.0),
        DSIWaterBasinItem(id: "dsi-b10", name: "Gökçe Barajı Havzası", region: "Marmara / Yalova", center: CLLocationCoordinate2D(latitude: 40.595, longitude: 29.195), radiusKm: 8.0),
        DSIWaterBasinItem(id: "dsi-b11", name: "Çınarcık Barajı Havzası", region: "Marmara / Bursa", center: CLLocationCoordinate2D(latitude: 39.955, longitude: 28.785), radiusKm: 16.0),

        // MARK: - 2. Ege Bölgesi
        DSIWaterBasinItem(id: "dsi-b12", name: "Tahtalı Barajı Havzası", region: "Ege / İzmir", center: CLLocationCoordinate2D(latitude: 38.152, longitude: 27.125), radiusKm: 15.0),
        DSIWaterBasinItem(id: "dsi-b13", name: "Balçova Barajı Havzası", region: "Ege / İzmir", center: CLLocationCoordinate2D(latitude: 38.375, longitude: 27.035), radiusKm: 5.0),
        DSIWaterBasinItem(id: "dsi-b14", name: "Gördes Barajı Havzası", region: "Ege / Manisa", center: CLLocationCoordinate2D(latitude: 38.895, longitude: 28.185), radiusKm: 20.0),
        DSIWaterBasinItem(id: "dsi-b15", name: "Mumcular Barajı Havzası", region: "Ege / Muğla (Bodrum)", center: CLLocationCoordinate2D(latitude: 37.085, longitude: 27.685), radiusKm: 9.0),
        DSIWaterBasinItem(id: "dsi-b16", name: "Geyik Barajı Havzası", region: "Ege / Muğla (Bodrum)", center: CLLocationCoordinate2D(latitude: 37.385, longitude: 27.855), radiusKm: 14.0),
        DSIWaterBasinItem(id: "dsi-b17", name: "İkizdere Barajı Havzası", region: "Ege / Aydın", center: CLLocationCoordinate2D(latitude: 37.955, longitude: 27.885), radiusKm: 12.0),
        DSIWaterBasinItem(id: "dsi-b18", name: "Gökpınar Barajı Havzası", region: "Ege / Denizli", center: CLLocationCoordinate2D(latitude: 37.725, longitude: 29.115), radiusKm: 10.0),

        // MARK: - 3. İç Anadolu Bölgesi
        DSIWaterBasinItem(id: "dsi-b19", name: "Kurtboğazı Barajı Havzası", region: "İç Anadolu / Ankara", center: CLLocationCoordinate2D(latitude: 40.265, longitude: 32.701), radiusKm: 15.0),
        DSIWaterBasinItem(id: "dsi-b20", name: "Çamlıdere Barajı Havzası", region: "İç Anadolu / Ankara", center: CLLocationCoordinate2D(latitude: 40.485, longitude: 32.415), radiusKm: 22.0),
        DSIWaterBasinItem(id: "dsi-b21", name: "Çubuk-2 Barajı Havzası", region: "İç Anadolu / Ankara", center: CLLocationCoordinate2D(latitude: 40.325, longitude: 33.025), radiusKm: 11.0),
        DSIWaterBasinItem(id: "dsi-b22", name: "Eğrekkaya Barajı Havzası", region: "İç Anadolu / Ankara", center: CLLocationCoordinate2D(latitude: 40.545, longitude: 32.615), radiusKm: 13.0),
        DSIWaterBasinItem(id: "dsi-b23", name: "Porsuk Barajı Havzası", region: "İç Anadolu / Eskişehir", center: CLLocationCoordinate2D(latitude: 39.635, longitude: 30.285), radiusKm: 18.0),
        DSIWaterBasinItem(id: "dsi-b24", name: "Altınapa Barajı Havzası", region: "İç Anadolu / Konya", center: CLLocationCoordinate2D(latitude: 37.895, longitude: 32.315), radiusKm: 14.0),
        DSIWaterBasinItem(id: "dsi-b25", name: "Yamula Barajı Havzası", region: "İç Anadolu / Kayseri", center: CLLocationCoordinate2D(latitude: 38.895, longitude: 35.285), radiusKm: 24.0),

        // MARK: - 4. Akdeniz Bölgesi
        DSIWaterBasinItem(id: "dsi-b26", name: "Karacaören Barajı Havzası", region: "Akdeniz / Antalya", center: CLLocationCoordinate2D(latitude: 37.385, longitude: 30.825), radiusKm: 18.0),
        DSIWaterBasinItem(id: "dsi-b27", name: "Doyran Barajı Havzası", region: "Akdeniz / Antalya", center: CLLocationCoordinate2D(latitude: 36.925, longitude: 30.525), radiusKm: 8.0),
        DSIWaterBasinItem(id: "dsi-b28", name: "Çatalan Barajı Havzası", region: "Akdeniz / Adana", center: CLLocationCoordinate2D(latitude: 37.195, longitude: 35.285), radiusKm: 22.0),
        DSIWaterBasinItem(id: "dsi-b29", name: "Seyhan Barajı Havzası", region: "Akdeniz / Adana", center: CLLocationCoordinate2D(latitude: 37.055, longitude: 35.315), radiusKm: 16.0),
        DSIWaterBasinItem(id: "dsi-b30", name: "Berdan Barajı Havzası", region: "Akdeniz / Mersin", center: CLLocationCoordinate2D(latitude: 37.015, longitude: 34.915), radiusKm: 14.0),

        // MARK: - 5. Karadeniz Bölgesi
        DSIWaterBasinItem(id: "dsi-b31", name: "Çakmak Barajı Havzası", region: "Karadeniz / Samsun", center: CLLocationCoordinate2D(latitude: 41.225, longitude: 36.215), radiusKm: 12.0),
        DSIWaterBasinItem(id: "dsi-b32", name: "Atasu Barajı Havzası", region: "Karadeniz / Trabzon", center: CLLocationCoordinate2D(latitude: 40.845, longitude: 39.685), radiusKm: 10.0),
        DSIWaterBasinItem(id: "dsi-b33", name: "Kirazlıköprü Barajı Havzası", region: "Karadeniz / Bartın", center: CLLocationCoordinate2D(latitude: 41.585, longitude: 32.415), radiusKm: 11.0),

        // MARK: - 6. Doğu & Güneydoğu Anadolu
        DSIWaterBasinItem(id: "dsi-b34", name: "Keban Barajı Havzası", region: "Doğu Anadolu / Elazığ", center: CLLocationCoordinate2D(latitude: 38.795, longitude: 38.755), radiusKm: 35.0),
        DSIWaterBasinItem(id: "dsi-b35", name: "Atatürk Barajı Havzası", region: "Güneydoğu Anadolu / Şanlıurfa", center: CLLocationCoordinate2D(latitude: 37.475, longitude: 38.315), radiusKm: 45.0),
        DSIWaterBasinItem(id: "dsi-b36", name: "Dicle Barajı Havzası", region: "Güneydoğu Anadolu / Diyarbakır", center: CLLocationCoordinate2D(latitude: 38.355, longitude: 40.185), radiusKm: 20.0),
        DSIWaterBasinItem(id: "dsi-b37", name: "Kartalkaya Barajı Havzası", region: "Güneydoğu Anadolu / Gaziantep", center: CLLocationCoordinate2D(latitude: 37.385, longitude: 37.285), radiusKm: 16.0)
    ]

    /// Türkiye Genelindeki Kritik Dere Yatakları ve Taşkın Hatları (7 Bölge)
    public static let streamBeds: [DSIStreamBedItem] = [
        // Marmara
        DSIStreamBedItem(id: "str-1", name: "Ayamama Deresi Taşkın Yatağı", region: "İstanbul / Bakırköy-Bağcılar", startCoordinate: CLLocationCoordinate2D(latitude: 41.075, longitude: 28.815), endCoordinate: CLLocationCoordinate2D(latitude: 40.978, longitude: 28.845)),
        DSIStreamBedItem(id: "str-2", name: "Kurbağalıdere Yatağı", region: "İstanbul / Kadıköy-Ataşehir", startCoordinate: CLLocationCoordinate2D(latitude: 41.015, longitude: 29.085), endCoordinate: CLLocationCoordinate2D(latitude: 40.985, longitude: 29.041)),
        DSIStreamBedItem(id: "str-3", name: "Kağıthane Deresi Taşkın Aksı", region: "İstanbul / Kağıthane-Sarıyer", startCoordinate: CLLocationCoordinate2D(latitude: 41.165, longitude: 28.955), endCoordinate: CLLocationCoordinate2D(latitude: 41.072, longitude: 28.968)),
        DSIStreamBedItem(id: "str-4", name: "Riva Deresi Akarsu Yatağı", region: "İstanbul / Beykoz", startCoordinate: CLLocationCoordinate2D(latitude: 41.055, longitude: 29.325), endCoordinate: CLLocationCoordinate2D(latitude: 41.225, longitude: 29.225)),
        DSIStreamBedItem(id: "str-5", name: "Nilüfer Çayı Taşkın Yatağı", region: "Bursa / Osmangazi-Nilüfer", startCoordinate: CLLocationCoordinate2D(latitude: 40.185, longitude: 29.115), endCoordinate: CLLocationCoordinate2D(latitude: 40.285, longitude: 28.625)),
        DSIStreamBedItem(id: "str-6", name: "Ergene Nehri Taşkın Ovası", region: "Trakya / Tekirdağ-Kırklareli", startCoordinate: CLLocationCoordinate2D(latitude: 41.455, longitude: 27.855), endCoordinate: CLLocationCoordinate2D(latitude: 41.215, longitude: 26.655)),
        DSIStreamBedItem(id: "str-7", name: "Meriç & Tunca Nehirleri Taşkın Koridoru", region: "Edirne", startCoordinate: CLLocationCoordinate2D(latitude: 41.725, longitude: 26.555), endCoordinate: CLLocationCoordinate2D(latitude: 41.585, longitude: 26.495)),

        // Ege
        DSIStreamBedItem(id: "str-8", name: "Meles Çayı Taşkın Koridoru", region: "İzmir / Konak-Bornova", startCoordinate: CLLocationCoordinate2D(latitude: 38.385, longitude: 27.185), endCoordinate: CLLocationCoordinate2D(latitude: 38.445, longitude: 27.165)),
        DSIStreamBedItem(id: "str-9", name: "Gediz Nehri Taşkın Aksı", region: "İzmir-Manisa", startCoordinate: CLLocationCoordinate2D(latitude: 38.615, longitude: 27.425), endCoordinate: CLLocationCoordinate2D(latitude: 38.585, longitude: 26.955)),
        DSIStreamBedItem(id: "str-10", name: "Büyük Menderes Nehri Yatağı", region: "Aydın-Denizli", startCoordinate: CLLocationCoordinate2D(latitude: 37.855, longitude: 28.525), endCoordinate: CLLocationCoordinate2D(latitude: 37.625, longitude: 27.355)),
        DSIStreamBedItem(id: "str-11", name: "Küçük Menderes Taşkın Ovası", region: "İzmir / Torbalı-Selçuk", startCoordinate: CLLocationCoordinate2D(latitude: 38.185, longitude: 27.955), endCoordinate: CLLocationCoordinate2D(latitude: 37.955, longitude: 27.285)),

        // İç Anadolu
        DSIStreamBedItem(id: "str-12", name: "Ankara Çayı Taşkın Koridoru", region: "Ankara / Etimesgut-Sincan", startCoordinate: CLLocationCoordinate2D(latitude: 39.955, longitude: 32.925), endCoordinate: CLLocationCoordinate2D(latitude: 39.985, longitude: 32.615)),
        DSIStreamBedItem(id: "str-13", name: "Kızılırmak Kentsel Geçiş Yatağı", region: "Kırıkkale-Nevşehir", startCoordinate: CLLocationCoordinate2D(latitude: 39.855, longitude: 33.525), endCoordinate: CLLocationCoordinate2D(latitude: 39.925, longitude: 33.415)),
        DSIStreamBedItem(id: "str-14", name: "Porsuk Çayı Şehir İçi Yatağı", region: "Eskişehir / Odunpazarı-Tepebaşı", startCoordinate: CLLocationCoordinate2D(latitude: 39.755, longitude: 30.505), endCoordinate: CLLocationCoordinate2D(latitude: 39.795, longitude: 30.545)),

        // Akdeniz
        DSIStreamBedItem(id: "str-15", name: "Boğaçayı Taşkın Koridoru", region: "Antalya / Konyaaltı", startCoordinate: CLLocationCoordinate2D(latitude: 36.915, longitude: 30.585), endCoordinate: CLLocationCoordinate2D(latitude: 36.855, longitude: 30.625)),
        DSIStreamBedItem(id: "str-16", name: "Düden Çayı Akış Yatağı", region: "Antalya / Kepez-Muratpaşa", startCoordinate: CLLocationCoordinate2D(latitude: 36.965, longitude: 30.715), endCoordinate: CLLocationCoordinate2D(latitude: 36.852, longitude: 30.785)),
        DSIStreamBedItem(id: "str-17", name: "Seyhan Nehri Kentsel Taşkın Seddesi", region: "Adana / Seyhan-Yüreğir", startCoordinate: CLLocationCoordinate2D(latitude: 37.025, longitude: 35.335), endCoordinate: CLLocationCoordinate2D(latitude: 36.955, longitude: 35.345)),
        DSIStreamBedItem(id: "str-18", name: "Ceyhan Nehri Taşkın Ovası", region: "Adana-Osmaniye", startCoordinate: CLLocationCoordinate2D(latitude: 37.155, longitude: 35.855), endCoordinate: CLLocationCoordinate2D(latitude: 36.855, longitude: 35.755)),

        // Karadeniz (Yüksek Taşkın/Sel Riski)
        DSIStreamBedItem(id: "str-19", name: "Bartın Çayı Kentsel Taşkın Yatağı", region: "Bartın Merkez", startCoordinate: CLLocationCoordinate2D(latitude: 41.615, longitude: 32.385), endCoordinate: CLLocationCoordinate2D(latitude: 41.685, longitude: 32.255)),
        DSIStreamBedItem(id: "str-20", name: "Filyos Çayı Taşkın Koridoru", region: "Zonguldak / Çaycuma", startCoordinate: CLLocationCoordinate2D(latitude: 41.385, longitude: 32.085), endCoordinate: CLLocationCoordinate2D(latitude: 41.565, longitude: 32.015)),
        DSIStreamBedItem(id: "str-21", name: "Ezine Çayı (Bozkurt) Taşkın Aksı", region: "Kastamonu / Bozkurt", startCoordinate: CLLocationCoordinate2D(latitude: 41.925, longitude: 34.025), endCoordinate: CLLocationCoordinate2D(latitude: 41.985, longitude: 34.015)),
        DSIStreamBedItem(id: "str-22", name: "Değirmendere Taşkın Koridoru", region: "Trabzon Merkez", startCoordinate: CLLocationCoordinate2D(latitude: 40.955, longitude: 39.735), endCoordinate: CLLocationCoordinate2D(latitude: 41.002, longitude: 39.748)),
        DSIStreamBedItem(id: "str-23", name: "Yeşilırmak Kentsel Yatağı", region: "Samsun / Çarşamba & Amasya", startCoordinate: CLLocationCoordinate2D(latitude: 40.665, longitude: 35.835), endCoordinate: CLLocationCoordinate2D(latitude: 41.215, longitude: 36.725)),

        // Doğu & Güneydoğu
        DSIStreamBedItem(id: "str-24", name: "Dicle Nehri Kentsel Taşkın Bandı", region: "Diyarbakır / Sur", startCoordinate: CLLocationCoordinate2D(latitude: 37.935, longitude: 40.245), endCoordinate: CLLocationCoordinate2D(latitude: 37.885, longitude: 40.285)),
        DSIStreamBedItem(id: "str-25", name: "Fırat Nehri Kıyı Koruma Bandı", region: "Şanlıurfa / Birecik", startCoordinate: CLLocationCoordinate2D(latitude: 37.085, longitude: 37.985), endCoordinate: CLLocationCoordinate2D(latitude: 36.985, longitude: 38.015))
    ]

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

        // 2. En yakın dere yatağını bul
        var nearestStream: (stream: DSIStreamBedItem, distM: Double)? = nil
        for s in streamBeds {
            let startLoc = CLLocation(latitude: s.startCoordinate.latitude, longitude: s.startCoordinate.longitude)
            let endLoc = CLLocation(latitude: s.endCoordinate.latitude, longitude: s.endCoordinate.longitude)
            let midLat = (s.startCoordinate.latitude + s.endCoordinate.latitude) / 2.0
            let midLon = (s.startCoordinate.longitude + s.endCoordinate.longitude) / 2.0
            let midLoc = CLLocation(latitude: midLat, longitude: midLon)

            let dStart = coordLoc.distance(from: startLoc)
            let dEnd = coordLoc.distance(from: endLoc)
            let dMid = coordLoc.distance(from: midLoc)
            let minD = min(dStart, min(dEnd, dMid))

            if nearestStream == nil || minD < nearestStream!.distM {
                nearestStream = (s, minD)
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
            summaryNote = "\(nearestStream!.stream.name) (\(nearestStream!.stream.region)) akış aksına ~\(Int(streamDistM))m mesafede. DSİ 50m taşkın emniyet bandı kısıtlamalarına tabidir."
        } else if let basin = nearestBasin, basin.distKm <= basin.basin.radiusKm {
            // Havza içinde
            let distToCenterKm = basin.distKm
            if distToCenterKm <= 1.0 {
                level = .absoluteZone
                summaryNote = "\(basin.basin.name) (\(basin.basin.region)) Mutlak Koruma Kuşağı (0–300m). Her türlü yapılaşma kesinlikle yasaktır."
            } else if distToCenterKm <= 3.0 {
                level = .shortDistanceZone
                summaryNote = "\(basin.basin.name) Kısa Mesafe Koruma Kuşağı. Ağır yapılaşma ve sanayi kısıtı mevcuttur."
            } else if distToCenterKm <= 6.0 {
                level = .mediumDistanceZone
                summaryNote = "\(basin.basin.name) Orta Mesafe Koruma Kuşağı. Kırsal/düşük yoğunluklu yapılaşmaya izin verilebilir."
            } else {
                level = .longDistanceZone
                summaryNote = "\(basin.basin.name) Uzun Mesafe Koruma Kuşağı. Altyapı ve arıtma bağlantı şartıyla imar geçerlidir."
            }
        }

        return DSIWaterBasinReport(
            nearestBasinName: nearestBasin?.basin.name,
            distanceToBasinKm: nearestBasin.map { ( $0.distKm * 10).rounded() / 10 },
            protectionLevel: level,
            nearestStreamName: nearestStream?.stream.name,
            distanceToStreamM: nearestStream.map { $0.distM.rounded() },
            isFloodRiskPresent: isFloodRisk,
            summaryNote: summaryNote
        )
    }
}
