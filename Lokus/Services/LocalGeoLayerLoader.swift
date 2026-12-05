// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation
import MapKit

/// Bundle içindeki pilot GeoJSON katmanları (Kadıköy seed).
enum LocalGeoLayerLoader {
    private static let fileNames: [MapOverlayType: String] = [
        .zoning: "kadikoy_zoning",
        .parcels: "kadikoy_parcels",
        .infrastructure: "kadikoy_infrastructure",
    ]
    private static var parsedCache: [MapOverlayType: [GeoLayerFeature]] = [:]
    private static let cacheLock = NSLock()

    static func fetchLayers(
        region: MKCoordinateRegion,
        active: Set<MapOverlayType>
    ) -> [GeoLayerFeature] {
        let bbox = bbox(for: region)
        var all: [GeoLayerFeature] = []

        for layer in active where layer != .faultLines && layer != .highVoltageLines && layer != .waterBasins && layer != .rentalYield {
            let parsed = features(for: layer)
            all.append(contentsOf: parsed.filter { feature in
                intersects(feature: feature, bbox: bbox)
            })
        }
        return all
    }

    private static func features(for layer: MapOverlayType) -> [GeoLayerFeature] {
        cacheLock.lock()
        if let cached = parsedCache[layer] {
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()

        guard let fileName = fileNames[layer],
              let url = Bundle.main.url(forResource: fileName, withExtension: "geojson", subdirectory: "GeoLayers")
                ?? Bundle.main.url(forResource: fileName, withExtension: "geojson"),
              let data = try? Data(contentsOf: url) else {
            return []
        }

        let parsed = GeoLayerParser.parse(data: data, layer: layer)
        cacheLock.lock()
        parsedCache[layer] = parsed
        cacheLock.unlock()
        return parsed
    }

    private static func bbox(for region: MKCoordinateRegion) -> (minLat: Double, maxLat: Double, minLng: Double, maxLng: Double) {
        let center = region.center
        let span = region.span
        return (
            center.latitude - span.latitudeDelta / 2,
            center.latitude + span.latitudeDelta / 2,
            center.longitude - span.longitudeDelta / 2,
            center.longitude + span.longitudeDelta / 2
        )
    }

    private static func intersects(feature: GeoLayerFeature, bbox: (minLat: Double, maxLat: Double, minLng: Double, maxLng: Double)) -> Bool {
        let coords: [CLLocationCoordinate2D]
        switch feature.geometry {
        case .polygon(let points): coords = points
        case .polyline(let points): coords = points
        }
        return coords.contains { coord in
            coord.latitude >= bbox.minLat && coord.latitude <= bbox.maxLat
                && coord.longitude >= bbox.minLng && coord.longitude <= bbox.maxLng
        }
    }
}
