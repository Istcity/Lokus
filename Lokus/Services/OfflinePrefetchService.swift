// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Favori bölgeler ve referans verilerini önceden önbelleğe alır.
enum OfflinePrefetchService {
    @MainActor
    static func prefetchFavoritesAndReferences() async {
        let favorites = FavoritesStore.shared.favorites
        for favorite in favorites {
            guard let (province, district) = try? AdministrativeDataStore.shared.district(
                provinceName: favorite.provinceName,
                districtName: favorite.districtName
            ) else { continue }
            _ = RegionEstimator.priceEstimate(
                at: favorite.coordinate,
                settlementName: favorite.name,
                district: district,
                province: province,
                isSettlementNeighborhood: true
            )
            _ = TCMBTimeSeriesStore.series(forPlate: province.plateNumber)
        }
        _ = RentalYieldAnalyzer.districtYields()
        PriceEngine.reloadCache()
    }
}
