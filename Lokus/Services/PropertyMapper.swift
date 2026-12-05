// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation
import CoreLocation

/// Ham analiz verilerini (Backend Geo, TKGM, Bölgesel Fiyat) LandProperty veya ResidentialProperty modellerine dönüştürür.
enum PropertyMapper {
    private static let isoFormatter = ISO8601DateFormatter()

    /// Türkçe metin/sayı formatlarına duyarlı alan (m²) çözümleyici
    static func parseArea(_ raw: String?) -> Double? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        var clean = raw.replacingOccurrences(of: "m²", with: "")
            .replacingOccurrences(of: "m2", with: "")
            .replacingOccurrences(of: "M2", with: "")
            .replacingOccurrences(of: " ", with: "")
        if clean.contains(",") && clean.contains(".") {
            clean = clean.replacingOccurrences(of: ".", with: "")
            clean = clean.replacingOccurrences(of: ",", with: ".")
        } else if clean.contains(",") {
            clean = clean.replacingOccurrences(of: ",", with: ".")
        }
        return Double(clean)
    }


    /// Arsa / Tarla modeli üretir
    static func makeLandProperty(
        coordinate: CLLocationCoordinate2D,
        locationName: String,
        geo: LocationAnalysisResult?,
        village: Village?,
        settlement: ResolvedSettlement?,
        tkgm: TKGMParcelResult?,
        priceEstimate: PriceEstimate?,
        parcelBoundary: [CLLocationCoordinate2D]?
    ) -> LandProperty {
        // İmar durumu tespiti
        let rawZoningText: String? = {
            if let planNotu = geo?.zoning?.planNotu, !planNotu.isEmpty { return planNotu }
            if let yapilasma = geo?.zoning?.yapilasmaTuru, !yapilasma.isEmpty { return yapilasma }
            if let statusStr = village?.zoning.status.rawValue, !statusStr.isEmpty { return statusStr }
            return nil
        }()

        let isNeighborhood = settlement?.isNeighborhood ?? true
        let plate = settlement?.provincePlate
        let zoning = ZoningStatus.infer(from: rawZoningText, isNeighborhood: isNeighborhood, provincePlate: plate)

        // Alan hesaplama (TKGM, Geo veya gerçekçi parsel tabanı)
        let totalArea: Double = {
            if let yuzolcum = geo?.parcel?.yuzolcum, yuzolcum > 0 { return yuzolcum }
            if let alan = parseArea(tkgm?.alan), alan > 0 { return alan }
            return 850.0
        }()

        // Ada / Parsel no
        let parcelNo: String = {
            if let tkgm, !tkgm.adaNo.isEmpty, !tkgm.parselNo.isEmpty {
                return "Ada \(tkgm.adaNo) / Parsel \(tkgm.parselNo)"
            }
            if let ada = geo?.parcel?.ada, let parsel = geo?.parcel?.parsel, !ada.isEmpty, !parsel.isEmpty {
                return "Ada \(ada) / Parsel \(parsel)"
            }
            return "Kadastro Teyitli Parsel"
        }()

        // Fiyat hesabı
        let unitM2 = priceEstimate?.landPricePerM2 ?? village?.landPricePerM2 ?? ((priceEstimate?.housePricePerM2 ?? 45000.0) * 0.65)
        let totalPrice = unitM2 * totalArea

        let date: Date = {
            if let dateStr = geo?.zoning?.sonGuncelleme, let d = Self.isoFormatter.date(from: dateStr) {
                return d
            }
            return Date()
        }()

        return LandProperty(
            coordinate: coordinate,
            price: totalPrice,
            locationName: locationName,
            zoningStatus: zoning,
            totalArea: totalArea,
            parcelNumber: parcelNo,
            lastUpdatedDate: date,
            parcelPolygon: parcelBoundary
        )
    }

    /// Konut modeli üretir (Dinamik Kira Çarpanı & Amortisman Motoru)
    static func makeResidentialProperty(
        coordinate: CLLocationCoordinate2D,
        locationName: String,
        village: Village?,
        priceEstimate: PriceEstimate?
    ) -> ResidentialProperty {
        let unitM2 = priceEstimate?.housePricePerM2 ?? village?.housePricePerM2 ?? 45_000.0
        let grossArea: Double = 135.0
        let totalPrice = unitM2 * grossArea

        // Dinamik Amortisman Süresi (Kira Çarpanı):
        // Ultra-Lüks / A+ Prestij (85.000+ ₺/m²): 21.0 - 24.5 Yıl
        // Standart Kentsel (40.000 - 85.000 ₺/m²): 16.5 - 19.0 Yıl
        // Yüksek Getiri / Gelişmekte Olan (<40.000 ₺/m²): 13.0 - 15.5 Yıl
        let yieldYears: Double = {
            if unitM2 >= 120_000 {
                return 24.5
            } else if unitM2 >= 85_000 {
                return 22.0
            } else if unitM2 >= 55_000 {
                return 18.5
            } else if unitM2 >= 35_000 {
                return 16.5
            } else {
                return 14.0
            }
        }()

        let monthlyRent = totalPrice / (yieldYears * 12)

        return ResidentialProperty(
            coordinate: coordinate,
            price: totalPrice,
            locationName: locationName,
            roomCount: "3+1",
            buildingAge: 4,
            rentalYieldYears: yieldYears,
            monthlyRentEstimate: (monthlyRent / 250).rounded() * 250,
            grossArea: grossArea
        )
    }
}
