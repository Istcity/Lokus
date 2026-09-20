// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import SwiftUI

// MARK: - GRUP A: Afet, Zemin ve Çevre Analizi Modelleri

/// 1. Zemin Sıvılaşması ve Eğim / Heyelan Riski
public struct SoilAndSlopeRisk: Sendable {
    public let slopePercentage: Double          // Örn: %8
    public let slopeCategory: String            // Düz (%0-5), Hafif (%5-15), Orta (%15-25), Dik Yamaç (>%25)
    public let soilType: String                 // Sert Zemin / Kayalık, Killi Zemin, Alüvyon / Dolgu
    public let liquefactionRisk: String         // Düşük, Orta, Yüksek
    public let retainingWallRequirement: Bool   // İstinat duvarı ihtiyacı var mı?
    public let riskScore: Int                   // 0 (Kötü) - 100 (Kaya / Düzlük Sağlam Zemin)
}

/// 2. Havalimanı Mania Planı & Uçuş Koridoru
public struct AirportObstacleAndNoise: Sendable {
    public let airportName: String?             // Örn: İstanbul Havalimanı (IST)
    public let distanceKm: Double?              // Örn: 12.4 km
    public let flightNoiseDecibel: Int          // Örn: 52 dB (Sessiz) veya 78 dB (Gürültülü iniş hattı)
    public let hasHeightRestriction: Bool       // Mania kotu kısıtlaması var mı?
    public let maxAllowedBuildingHeightM: Int?  // Örn: 36m (12 Kat)
    public let noiseCategory: String            // Sakin (<55 dB), Orta (55-65 dB), Yüksek (>65 dB)
}

/// 3. Karayolu / Otoyol Gürültü Desibeli
public struct HighwayNoiseProfile: Sendable {
    public let nearestHighwayName: String       // Örn: TEM Otoyolu / E-5 Karayolu
    public let distanceMeters: Int              // Örn: 180m
    public let estimatedDecibel: Int            // Örn: 68 dB
    public let noiseLevelCategory: String       // Düşük (<50 dB), Orta (50-65 dB), Yüksek (>65 dB)
    public let acousticComfortScore: Int        // 0-100 Akustik konfor puanı
}

/// 4. Hava Kalitesi İndeksi (ÇŞB HKİ & PM2.5 / PM10)
public struct AirQualityReport: Sendable {
    public let aqiIndex: Int                    // Örn: 38 (0-500)
    public let category: String                 // İyi (0-50), Orta (51-100), Hassas (101-150), Sağlıksız (151+)
    public let pm25Level: Double                // µg/m³
    public let pm10Level: Double                // µg/m³
    public let airPurityScore: Int              // 0-100 Temiz hava skoru
    public let dominantFactor: String           // Ozon / Trafik Emisyonu / Sanayi / Orman Havası
}

/// Grup A Taşıyıcı
public struct EnvironmentalDisasterGroup: Sendable {
    public let soilSlope: SoilAndSlopeRisk
    public let airportNoise: AirportObstacleAndNoise
    public let highwayNoise: HighwayNoiseProfile
    public let airQuality: AirQualityReport
    public let groupOverallScore: Int           // 0-100
}


// MARK: - GRUP B: Yaşam Kalitesi, Ulaşım ve Sosyal Donatı Modelleri

/// 5. 15 Dakikalık Şehir & Yürüme Skoru (Walkability)
public struct WalkabilityProfile: Sendable {
    public let score: Int                       // 0-100 (90+ Günlük her şey yürüme mesafesinde)
    public let category: String                 // "Yürüme Cenneti", "Çoğu İhtiyaç Yürüme", "Araç Gerekli"
    public let groceryWalkMin: Int              // Market yürüme dakikası
    public let pharmacyWalkMin: Int             // Eczane yürüme dakikası
    public let bakeryWalkMin: Int               // Fırın / Kafe yürüme dakikası
    public let parkWalkMin: Int                 // Park / Yeşil alan yürüme dakikası
}

/// 6. Raylı Sistem & Toplu Taşıma Entegrasyonu
public struct PublicTransitProfile: Sendable {
    public let nearestTransitName: String       // Örn: M2 Metro İstasyonu / Metrobüs
    public let transitType: String              // Metro, Metrobüs, Tramvay, Marmaray, Otobüs
    public let distanceMeters: Int              // Örn: 420m
    public let walkingTimeMinutes: Int          // Örn: 5 dk
    public let transitAccessibilityScore: Int   // 0-100
}

/// 7. Eğitim & Sağlık Prestij İndeksi
public struct EducationHealthProfile: Sendable {
    public let nearestSchoolDistanceM: Int      // Örn: 350m
    public let nearestSchoolType: String        // Anadolu Lisesi / İlköğretim / Kolej
    public let nearestHospitalDistanceM: Int    // Örn: 1.200m
    public let nearestHospitalType: String      // Şehir Hastanesi / Devlet Hastanesi / Tıp Merkezi
    public let universityCampusNearby: Bool     // Yakında üniversite kampüsü var mı?
    public let socialInfrastructureScore: Int   // 0-100
}

/// Grup B Taşıyıcı
public struct LivabilityTransitGroup: Sendable {
    public let walkability: WalkabilityProfile
    public let transit: PublicTransitProfile
    public let educationHealth: EducationHealthProfile
    public let groupOverallScore: Int           // 0-100
}


// MARK: - GRUP C: Hukuki, İmar ve Yapısal Değer Modelleri

/// 8. 6306 Sayılı Kentsel Dönüşüm / Rezerv Yapı Alanı Statüsü
public struct UrbanRenewalStatus: Sendable {
    public let isReserveArea: Bool              // Rezerv yapı alanı ilan edilmiş mi?
    public let isRiskyArea: Bool                // Riskli alan statüsü var mı?
    public let renewalPriority: String          // "Yüksek Öncelikli Dönüşüm", "Kısmi Yenileme", "Dönüşüm Dışı"
    public let legalStatusNote: String          // Hak sahipliği ve kamulaştırma riski notu
}

/// 9. Sit ve Kültür Varlığı / Kıyı Kenar Koruma Kısıtları
public struct HeritageAndCoastlineProtection: Sendable {
    public let isUnderProtection: Bool          // Sit veya koruma altında mı?
    public let protectionType: String           // "Doğal Sit", "Arkeolojik Sit", "Tarihi Kentsel Sit", "Kıyı Kenar 100m", "Kısıtsız"
    public let constructionPermitStatus: String // "İnşaata İzinli", "Kurul İznine Tabi", "Yapılaşma Yasak"
    public let legalNote: String
}

/// 10. Bina Enerji Kimlik Belgesi (EKB) ve Isı Yalıtımı
public struct EnergyEfficiencyProfile: Sendable {
    public let estimatedEnergyClass: String     // A, B, C, D, E (A/B yüksek prim)
    public let hasThermalInsulation: Bool       // Isı yalıtımı var mı?
    public let annualEnergySavingsPercent: Int  // Örn: %35 tasarruf
    public let heatingType: String              // Doğalgaz Kombi / Merkezi Pay Ölçer / Isı Pompası
    public let greenBuildingRating: String      // "A+ Enerji Tasarruflu", "Standart", "Yalıtımsız Yüksek Fatura"
}

/// 11. Site İçi Donatı ve Sosyal Alan Skoru
public struct ComplexAmenitiesProfile: Sendable {
    public let parkingCapability: String        // "Kapalı Otopark (2 Araç)", "Açık Otopark", "Sokak Parkı"
    public let hasSecurity: Bool                // 7/24 Güvenlik
    public let hasElevator: Bool                // Çift Asansör / Standart
    public let hasPlaygroundAndGreen: Bool      // Çocuk Parkı ve Yeşil Alan
    public let overallAmenityScore: Int         // 0-100
}

/// Grup C Taşıyıcı
public struct LegalStructuralGroup: Sendable {
    public let urbanRenewal: UrbanRenewalStatus
    public let heritageProtection: HeritageAndCoastlineProtection
    public let energyEfficiency: EnergyEfficiencyProfile
    public let complexAmenities: ComplexAmenitiesProfile
    public let groupOverallScore: Int           // 0-100
}


// MARK: - 11 Faktör Ana Raporu

public struct HousingFactorsReport: Sendable {
    public let groupA: EnvironmentalDisasterGroup
    public let groupB: LivabilityTransitGroup
    public let groupC: LegalStructuralGroup
    public let compositeInvestmentScore: Int    // 0-100 genel lokasyon & konut yatırım puanı
}
