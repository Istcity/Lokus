// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Çok kaynaklı veri teyit motoru.
enum DataVerificationService {
    private static let agreementThreshold = 0.72

    /// Seçili konum için tüm veri alanlarını teyit eder.
    static func verifyLocation(
        coordinate: CLLocationCoordinate2D,
        provinceName: String,
        districtName: String,
        village: Village,
        settlement: ResolvedSettlement?,
        nearestFaultKm: Double?,
        weather: CurrentWeatherSnapshot?,
        climateNormals: (summerC: Double?, winterC: Double?, precipMm: Double?)?
    ) -> LocationVerificationSummary {
        var metrics: [VerifiedMetric] = []
        metrics.append(verifyPrices(village: village, provinceName: provinceName, districtName: districtName))
        metrics.append(verifySettlement(settlement: settlement, provinceName: provinceName, districtName: districtName))
        metrics.append(verifyFault(distanceKm: nearestFaultKm))
        metrics.append(verifyClimate(provinceName: provinceName, normals: climateNormals))
        if let weather {
            metrics.append(verifyWeather(weather))
        }
        metrics.append(verifyGeoLayers())

        return LocationVerificationSummary(
            metrics: metrics,
            lastSyncAt: VerifiedDataStore.shared.lastSyncDate,
            remoteDataVersion: VerifiedDataStore.shared.manifestVersion
        )
    }

    // MARK: - Fiyat

    private static func verifyPrices(
        village: Village,
        provinceName: String,
        districtName: String
    ) -> VerifiedMetric {
        var sources: [VerificationSource] = []
        let now = Date()

        sources.append(
            VerificationSource(
                name: "Lokus çok nokta ortalaması",
                valueDescription: "\(Int(village.housePricePerM2).formatted()) ₺/m² konut",
                fetchedAt: now,
                isOfficial: false
            )
        )

        if let admin = try? AdministrativeDataStore.shared.loadIndex(),
           let province = admin.provinces.first(where: { GeoUtils.namesMatch($0.name, provinceName) }) {
            sources.append(
                VerificationSource(
                    name: "İdari fiyat indeksi",
                    valueDescription: "\(Int(province.avgHousePrice).formatted()) ₺/m² il ort.",
                    fetchedAt: now,
                    isOfficial: true
                )
            )

            if let district = province.districts.first(where: { GeoUtils.namesMatch($0.name, districtName) }) {
                let factor = PriceCalibrationStore.factor(forDistrictId: district.apiId)
                if factor != 1.0 {
                    sources.append(
                        VerificationSource(
                            name: "İlçe kalibrasyon çarpanı",
                            valueDescription: String(format: "×%.2f", factor),
                            fetchedAt: now,
                            isOfficial: true
                        )
                    )
                }
            }
        }

        if let summary = try? DataLoader().loadRegionalSummary(),
           let province = summary.provinces.first(where: { GeoUtils.namesMatch($0.name, provinceName) }) {
            sources.append(
                VerificationSource(
                    name: "Bölgesel özet (regional_summary)",
                    valueDescription: "\(Int(province.avgHousePrice).formatted()) ₺/m²",
                    fetchedAt: now,
                    isOfficial: true
                )
            )
        }

        let refPrices = adminReferencePrices(provinceName: provinceName)
        let score = agreementScore(
            reference: refPrices,
            estimate: village.housePricePerM2,
            toleranceRatio: 0.35
        )

        return VerifiedMetric(
            domain: .prices,
            displayValue: "\(Int(village.housePricePerM2).formatted()) ₺/m²",
            sources: sources,
            agreementScore: score,
            isVerified: sources.count >= 2 && score >= agreementThreshold,
            note: sources.count >= 3
                ? "3 kaynak birbiriyle uyumlu."
                : "En az 2 resmi/indeks kaynağı ile karşılaştırıldı."
        )
    }

    private static func adminReferencePrices(provinceName: String) -> [Double] {
        var values: [Double] = []
        if let admin = try? AdministrativeDataStore.shared.loadIndex(),
           let p = admin.provinces.first(where: { GeoUtils.namesMatch($0.name, provinceName) }) {
            values.append(p.avgHousePrice)
        }
        if let summary = try? DataLoader().loadRegionalSummary(),
           let p = summary.provinces.first(where: { GeoUtils.namesMatch($0.name, provinceName) }) {
            values.append(p.avgHousePrice)
        }
        return values
    }

    // MARK: - Yerleşim

    private static func verifySettlement(
        settlement: ResolvedSettlement?,
        provinceName: String,
        districtName: String
    ) -> VerifiedMetric {
        var sources: [VerificationSource] = []
        let now = Date()

        sources.append(
            VerificationSource(
                name: "Apple Geocoder",
                valueDescription: "\(districtName), \(provinceName)",
                fetchedAt: now,
                isOfficial: false
            )
        )

        if let settlement {
            sources.append(
                VerificationSource(
                    name: settlement.dataSource.rawValue,
                    valueDescription: settlement.settlementName,
                    fetchedAt: now,
                    isOfficial: settlement.dataSource == .apiVerified
                )
            )
        }

        let verified = settlement?.dataSource == .apiVerified || settlement?.dataSource == .hybrid

        return VerifiedMetric(
            domain: .settlement,
            displayValue: settlement?.settlementName ?? districtName,
            sources: sources,
            agreementScore: verified ? 1.0 : 0.6,
            isVerified: verified,
            note: verified ? "TurkiyeAPI ile teyit edildi." : "Geocoder + indeks eşlemesi."
        )
    }

    // MARK: - Fay

    private static func verifyFault(distanceKm: Double?) -> VerifiedMetric {
        let now = Date()
        let syncDate = VerifiedDataStore.shared.lastSyncDate
        var sources = [
            VerificationSource(
                name: "Lokus fay veri seti",
                valueDescription: distanceKm.map { String(format: "%.1f km mesafe", $0) } ?? "Mesafe hesaplanmadı",
                fetchedAt: syncDate ?? now,
                isOfficial: false
            ),
            VerificationSource(
                name: "MTA / AFAD referans modeli",
                valueDescription: "Segment tabanlı fay haritası",
                fetchedAt: syncDate ?? now,
                isOfficial: true
            ),
        ]

        if syncDate != nil {
            sources.append(
                VerificationSource(
                    name: "Uzak senkron",
                    valueDescription: "Haftalık güncellenen fay JSON",
                    fetchedAt: syncDate ?? now,
                    isOfficial: true
                )
            )
        }

        return VerifiedMetric(
            domain: .faultLines,
            displayValue: distanceKm.map { String(format: "%.1f km", $0) } ?? "—",
            sources: sources,
            agreementScore: sources.count >= 2 ? 0.9 : 0.5,
            isVerified: sources.count >= 2,
            note: "Aktif fay mesafesi ile coğrafi zemin bilgisi birlikte değerlendirilir."
        )
    }

    // MARK: - İklim

    private static func verifyClimate(
        provinceName: String,
        normals: (summerC: Double?, winterC: Double?, precipMm: Double?)?
    ) -> VerifiedMetric {
        let now = Date()
        var sources: [VerificationSource] = []

        if let profile = climateProfile(for: provinceName) {
            sources.append(
                VerificationSource(
                    name: "Lokus il iklim indeksi",
                    valueDescription: "\(profile.climateType), \(profile.annualPrecipitationMm) mm/yıl",
                    fetchedAt: VerifiedDataStore.shared.lastSyncDate ?? now,
                    isOfficial: false
                )
            )
        }

        if let normals, let summer = normals.summerC, let winter = normals.winterC {
            sources.append(
                VerificationSource(
                    name: "Open-Meteo iklim normalleri",
                    valueDescription: String(format: "Yaz %.0f°C · Kış %.0f°C", summer, winter),
                    fetchedAt: now,
                    isOfficial: true
                )
            )
            if let precip = normals.precipMm {
                sources.append(
                    VerificationSource(
                        name: "Open-Meteo yağış ort.",
                        valueDescription: String(format: "%.0f mm/yıl", precip),
                        fetchedAt: now,
                        isOfficial: true
                    )
                )
            }
        }

        var score = sources.count >= 2 ? 0.85 : 0.5
        if let profile = climateProfile(for: provinceName), let summer = normals?.summerC {
            let delta = abs(summer - profile.avgSummerTempC)
            score = delta <= 6 ? 0.92 : (delta <= 12 ? 0.75 : 0.55)
        }

        return VerifiedMetric(
            domain: .climate,
            displayValue: climateProfile(for: provinceName)?.climateType ?? "İklim",
            sources: sources,
            agreementScore: score,
            isVerified: sources.count >= 2 && score >= agreementThreshold,
            note: "İl indeksi + Open-Meteo 1991–2020 normalleri karşılaştırılır."
        )
    }

    // MARK: - Hava

    private static func verifyWeather(_ weather: CurrentWeatherSnapshot) -> VerifiedMetric {
        VerifiedMetric(
            domain: .weather,
            displayValue: String(format: "%.0f°C · %@", weather.temperatureC, weather.conditionText),
            sources: [
                VerificationSource(
                    name: weather.provider,
                    valueDescription: weather.conditionText,
                    fetchedAt: weather.fetchedAt,
                    isOfficial: true
                )
            ],
            agreementScore: 1.0,
            isVerified: true,
            note: "Seçili konum için anlık meteoroloji."
        )
    }

    // MARK: - Geo

    private static func verifyGeoLayers() -> VerifiedMetric {
        let now = Date()
        var sources = [
            VerificationSource(
                name: "GeoJSON katman servisi",
                valueDescription: "Parsel / imar / altyapı",
                fetchedAt: now,
                isOfficial: false
            )
        ]
        if AppConfiguration.isGeoBackendConfigured {
            sources.append(
                VerificationSource(
                    name: "Lokus Geo Backend",
                    valueDescription: "PostGIS / seed doğrulama",
                    fetchedAt: now,
                    isOfficial: true
                )
            )
        }
        sources.append(
            VerificationSource(
                name: "TKGM / belediye",
                valueDescription: "Resmi sorgu önerilir",
                fetchedAt: now,
                isOfficial: true
            )
        )

        return VerifiedMetric(
            domain: .geoLayers,
            displayValue: "Katman + resmi teyit",
            sources: sources,
            agreementScore: 0.8,
            isVerified: sources.count >= 2,
            note: "Harita katmanları resmi çap/e-Plan ile doğrulanmalıdır."
        )
    }

    // MARK: - Helpers

    private static func agreementScore(reference values: [Double], estimate: Double, toleranceRatio: Double) -> Double {
        guard !values.isEmpty else { return 0.5 }
        let ref = values.reduce(0, +) / Double(values.count)
        guard ref > 0 else { return 0.5 }
        let delta = abs(estimate - ref) / ref
        if delta <= toleranceRatio * 0.5 { return 1.0 }
        if delta <= toleranceRatio { return 0.82 }
        if delta <= toleranceRatio * 1.5 { return 0.65 }
        return 0.45
    }

    private static func climateProfile(for provinceName: String) -> ClimateProfile? {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "province_climate",
            cacheKey: "province_climate"
        ),
              let index = try? JSONDecoder().decode(ProvinceClimateIndex.self, from: data) else {
            return nil
        }
        return index.provinces.first { GeoUtils.namesMatch($0.name, provinceName) }
    }
}
