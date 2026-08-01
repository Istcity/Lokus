// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// İl seçiminde haritaya odaklanmak için varsayılan koordinat.
enum ProvinceMapFocus {
    static func defaultCoordinate(for province: ProvinceIndex) -> CLLocationCoordinate2D? {
        for district in province.districts {
            let key = "\(GeoUtils.normalize(province.name))|\(GeoUtils.normalize(district.name))"
            if let coordinate = DistrictCenterReferenceStore.coordinate(forDistrictKey: key) {
                return coordinate
            }
        }
        return nil
    }
}
