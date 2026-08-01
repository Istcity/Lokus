// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Piyasa ilanı deep linkleri — veri kazıma yok, kullanıcıyı ilgili aramaya yönlendirir.
///
/// Sahibinden resmi API yalnızca EİDS entegreli kurumsal emlak firmalarına açıktır;
/// bkz. https://yardim.sahibinden.com/hc/tr/articles/19780244786460
enum MarketplaceQueryLinks {
    enum SahibindenCategory: String {
        case saleApartment = "satilik-daire"
        case saleLand = "satilik-arsa"
        case rentApartment = "kiralik-daire"
    }

    enum EmlakjetCategory: String {
        case saleApartment = "satilik-konut"
        case saleLand = "satilik-arsa"
    }

    enum Portal: String {
        case sahibinden = "Sahibinden"
        case emlakjet = "Emlakjet"
    }

    struct SearchLink {
        let url: URL
        let subtitle: String
        let clipboard: String
        let portal: Portal
    }

    static let sahibindenBase = URL(string: "https://www.sahibinden.com/")!

    static func sahibindenSearch(
        provinceName: String,
        districtName: String,
        category: SahibindenCategory,
        priceEstimate: PriceEstimate? = nil,
        settlementName: String? = nil,
        coordinate: CLLocationCoordinate2D? = nil
    ) -> SearchLink {
        let resolved = GeoUtils.resolveSahibindenSearch(
            provinceName: provinceName,
            districtName: districtName,
            settlementName: settlementName,
            coordinate: coordinate
        )
        let displayProvince = GeoUtils.turkishDisplayString(provinceName)
        let displayDistrict = GeoUtils.turkishDisplayString(resolved.districtName)
        let displaySettlement = resolved.neighborhoodName.map { GeoUtils.turkishDisplayString($0) }

        let pathSlug = resolved.pathSlug
        var components = URLComponents()
        components.scheme = "https"
        components.host = "www.sahibinden.com"
        components.path = "/\(category.rawValue)/\(pathSlug)"
        components.queryItems = [URLQueryItem(name: "sorting", value: "date_desc")]

        let url = components.url ?? fallbackURL(category: category, pathSlug: pathSlug)
        let categoryLabel = categoryLabel(category)
        var subtitle = "\(displayDistrict), \(displayProvince) · \(categoryLabel)"
        if let estimate = priceEstimate {
            subtitle += " · Lokus: \(Int(estimate.lowHousePricePerM2).formatted())–\(Int(estimate.highHousePricePerM2).formatted()) ₺/m²"
        }
        if let displaySettlement {
            subtitle += " · \(displaySettlement)"
        }

        var clipboard = "\(displayDistrict), \(displayProvince)\n\(categoryLabel)\n\(url.absoluteString)"
        if let estimate = priceEstimate {
            clipboard += "\nLokus konut m²: \(Int(estimate.housePricePerM2).formatted()) ₺"
        }

        return SearchLink(url: url, subtitle: subtitle, clipboard: clipboard, portal: .sahibinden)
    }

    static func emlakjetSearch(
        provinceName: String,
        districtName: String,
        category: EmlakjetCategory,
        priceEstimate: PriceEstimate? = nil,
        settlementName: String? = nil,
        coordinate: CLLocationCoordinate2D? = nil
    ) -> SearchLink {
        let resolved = GeoUtils.resolveSahibindenSearch(
            provinceName: provinceName,
            districtName: districtName,
            settlementName: settlementName,
            coordinate: coordinate
        )
        let displayProvince = GeoUtils.turkishDisplayString(provinceName)
        let displayDistrict = GeoUtils.turkishDisplayString(resolved.districtName)
        let displaySettlement = resolved.neighborhoodName.map { GeoUtils.turkishDisplayString($0) }

        let pathSlug = resolved.pathSlug
        let url = URL(string: "https://www.emlakjet.com/\(category.rawValue)/\(pathSlug)")
            ?? URL(string: "https://www.emlakjet.com/")!

        let categoryLabel = emlakjetCategoryLabel(category)
        var subtitle = "\(displayDistrict), \(displayProvince) · \(categoryLabel)"
        if let estimate = priceEstimate {
            subtitle += " · Lokus: \(Int(estimate.lowHousePricePerM2).formatted())–\(Int(estimate.highHousePricePerM2).formatted()) ₺/m²"
        }
        if let displaySettlement {
            subtitle += " · \(displaySettlement)"
        }

        var clipboard = "\(displayDistrict), \(displayProvince)\n\(categoryLabel)\n\(url.absoluteString)"
        if let estimate = priceEstimate {
            clipboard += "\nLokus konut m²: \(Int(estimate.housePricePerM2).formatted()) ₺"
        }

        return SearchLink(url: url, subtitle: subtitle, clipboard: clipboard, portal: .emlakjet)
    }

    static func emlakjetSaleApartment(
        provinceName: String,
        districtName: String,
        priceEstimate: PriceEstimate? = nil,
        settlementName: String? = nil,
        coordinate: CLLocationCoordinate2D? = nil
    ) -> SearchLink {
        emlakjetSearch(
            provinceName: provinceName,
            districtName: districtName,
            category: .saleApartment,
            priceEstimate: priceEstimate,
            settlementName: settlementName,
            coordinate: coordinate
        )
    }

    static func emlakjetSaleLand(
        provinceName: String,
        districtName: String,
        priceEstimate: PriceEstimate? = nil,
        settlementName: String? = nil,
        coordinate: CLLocationCoordinate2D? = nil
    ) -> SearchLink {
        emlakjetSearch(
            provinceName: provinceName,
            districtName: districtName,
            category: .saleLand,
            priceEstimate: priceEstimate,
            settlementName: settlementName,
            coordinate: coordinate
        )
    }

    static func sahibindenSaleApartment(
        provinceName: String,
        districtName: String,
        priceEstimate: PriceEstimate? = nil,
        settlementName: String? = nil,
        coordinate: CLLocationCoordinate2D? = nil
    ) -> SearchLink {
        sahibindenSearch(
            provinceName: provinceName,
            districtName: districtName,
            category: .saleApartment,
            priceEstimate: priceEstimate,
            settlementName: settlementName,
            coordinate: coordinate
        )
    }

    static func sahibindenSaleLand(
        provinceName: String,
        districtName: String,
        priceEstimate: PriceEstimate? = nil,
        settlementName: String? = nil,
        coordinate: CLLocationCoordinate2D? = nil
    ) -> SearchLink {
        sahibindenSearch(
            provinceName: provinceName,
            districtName: districtName,
            category: .saleLand,
            priceEstimate: priceEstimate,
            settlementName: settlementName,
            coordinate: coordinate
        )
    }

    static func sahibindenRentApartment(
        provinceName: String,
        districtName: String,
        settlementName: String? = nil,
        coordinate: CLLocationCoordinate2D? = nil
    ) -> SearchLink {
        sahibindenSearch(
            provinceName: provinceName,
            districtName: districtName,
            category: .rentApartment,
            priceEstimate: nil,
            settlementName: settlementName,
            coordinate: coordinate
        )
    }

    private static func fallbackURL(category: SahibindenCategory, pathSlug: String) -> URL {
        URL(string: "https://www.sahibinden.com/\(category.rawValue)/\(pathSlug)") ?? sahibindenBase
    }

    private static func categoryLabel(_ category: SahibindenCategory) -> String {
        switch category {
        case .saleApartment: "Satılık konut"
        case .saleLand: "Satılık arsa"
        case .rentApartment: "Kiralık konut"
        }
    }

    private static func emlakjetCategoryLabel(_ category: EmlakjetCategory) -> String {
        switch category {
        case .saleApartment: "Satılık konut"
        case .saleLand: "Satılık arsa"
        }
    }
}
