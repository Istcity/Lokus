// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Sahibinden entegrasyon durumu.
///
/// Resmi API (Rekabet Kurulu kararı sonrası) yalnızca:
/// - EİDS entegre ilan platformları
/// - Ticaret Bakanlığı yetki belgeli kurumsal emlak firmaları
/// için mevcuttur. Bireysel uygulamalar veya scraping desteklenmez.
///
/// Kurumsal API başvurusu: ofisim.sahibinden.com → İlan Transferi
enum SahibindenIntegrationService {
    struct DistrictListingStats: Equatable {
        let medianPricePerM2: Double
        let listingCount: Int
        let period: String
        let source: String
    }

    /// Kurumsal API bağlandığında ilçe medyan m² fiyatı döner; şimdilik nil.
    static func fetchDistrictStats(
        provinceName: String,
        districtName: String,
        category: MarketplaceQueryLinks.SahibindenCategory
    ) async -> DistrictListingStats? {
        guard AppConfiguration.sahibindenCorporateAPIEnabled else { return nil }
        _ = provinceName
        _ = districtName
        _ = category
        return nil
    }
}
