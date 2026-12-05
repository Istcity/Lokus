// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Parsel alanı × KAKS × m² fiyatı ile parsel bazlı değerleme.
enum ParcelPricingService {
    struct ParcelValuation: Equatable {
        let landAreaM2: Double
        let buildableAreaM2: Double
        let landValue: Double
        let buildableValue: Double
        let totalIndicativeValue: Double
        let housePricePerM2: Double
        let landPricePerM2: Double
        let kaks: Double
        let parcelLabel: String?
    }

    static func parseAreaM2(tkgm: TKGMParcelResult?, geoParcel: GeoParcelInfo?) -> Double? {
        if let area = geoParcel?.yuzolcum, area > 0 { return area }
        return PropertyMapper.parseArea(tkgm?.alan)
    }

    static func valuation(
        landAreaM2: Double,
        kaks: Double,
        housePricePerM2: Double,
        landPricePerM2: Double,
        parcelLabel: String? = nil
    ) -> ParcelValuation {
        let buildable = ROIFormulas.buildableArea(landM2: landAreaM2, kaks: kaks)
        let landValue = round((landAreaM2 * landPricePerM2) / 500) * 500
        let buildableValue = round((buildable * housePricePerM2) / 500) * 500
        // Çifte sayımı önle: geliştirme hasılatı (buildableValue) zaten arsa + inşaatı içerir.
        // İmarlı parselde ham arsa değeri ile %45 kat karşılığı arsa payının dengeli ortalaması alınır.
        let indicativeParcelValue: Double
        if buildable > 0, buildableValue > 0 {
            let residualLandShare = buildableValue * 0.45
            indicativeParcelValue = round(((landValue + residualLandShare) / 2.0) / 500) * 500
        } else {
            indicativeParcelValue = landValue
        }
        return ParcelValuation(
            landAreaM2: landAreaM2,
            buildableAreaM2: buildable,
            landValue: landValue,
            buildableValue: buildableValue,
            totalIndicativeValue: indicativeParcelValue,
            housePricePerM2: housePricePerM2,
            landPricePerM2: landPricePerM2,
            kaks: kaks,
            parcelLabel: parcelLabel
        )
    }

    static func valuation(
        tkgm: TKGMParcelResult?,
        geoParcel: GeoParcelInfo?,
        zoning: ZoningInfo,
        priceEstimate: PriceEstimate,
        parcelLabel: String? = nil
    ) -> ParcelValuation? {
        guard let area = parseAreaM2(tkgm: tkgm, geoParcel: geoParcel), area > 0 else { return nil }
        return valuation(
            landAreaM2: area,
            kaks: zoning.kaks,
            housePricePerM2: priceEstimate.housePricePerM2,
            landPricePerM2: priceEstimate.landPricePerM2,
            parcelLabel: parcelLabel
        )
    }
}
