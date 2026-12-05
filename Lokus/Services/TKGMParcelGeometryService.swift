// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus
//
// TKGM MEGSİS parsel sınır geometrisi servisi.
// Önce koordinat-tabanlı endpoint'i dener (zaten çalışan, TKGMParcelService ile aynı URL).
// Koordinattan geometry gelmezse mahalleId/ada/parsel üzerinden ikinci endpoint'i dener.

import CoreLocation
import Foundation

/// TKGM parsel sınır koordinatlarını çeken servis.
/// `TKGMParcelService` ile birlikte çalışır.
actor TKGMParcelGeometryService {
    static let shared = TKGMParcelGeometryService()

    // Basit bellek önbelleği: anahtar = "lat,lng" veya "mahalleId-ada-parsel"
    private var cache: [String: CachedGeometry] = [:]

    private struct CachedGeometry {
        let coordinates: [CLLocationCoordinate2D]
        let fetchedAt: Date
    }

    private let cacheTTL: TimeInterval = 300 // 5 dakika

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 14
        session = URLSession(configuration: config)
    }

    // MARK: - Public

    /// `TKGMParcelService` tek HTTP yanıtından gelen ham GeoJSON verisindeki geometriyi
    /// doğrudan önbelleğe alır; böylece ikinci bir ağ isteği atılmaz.
    func cacheFromGeoJSON(
        data: Data,
        coordinate: CLLocationCoordinate2D,
        parcel: TKGMParcelResult
    ) {
        guard let coords = parseGeoJSON(data: data), !coords.isEmpty else { return }
        let entry = CachedGeometry(coordinates: coords, fetchedAt: Date())
        let coordKey = String(format: "%.5f,%.5f", coordinate.latitude, coordinate.longitude)
        let parcelKey = "\(parcel.mahalleId)-\(parcel.adaNo)-\(parcel.parselNo)"
        cache[coordKey] = entry
        cache[parcelKey] = entry
    }

    /// Koordinat üzerinden parsel poligon koordinatlarını çeker.
    /// Önce koordinat-tabanlı (çalışan) endpoint'ten GeoJSON geometry'yi ayrıştırır.
    /// Başarısız olursa fallback olarak mahalleId/ada/parsel endpoint'ini dener.
    /// Her iki durumda da sonuç önbelleğe alınır.
    func fetchGeometry(
        at coordinate: CLLocationCoordinate2D,
        fallbackParcel: TKGMParcelResult
    ) async -> [CLLocationCoordinate2D]? {
        let coordKey = String(format: "%.5f,%.5f", coordinate.latitude, coordinate.longitude)

        // Önbellek kontrolü
        if let cached = cache[coordKey], Date().timeIntervalSince(cached.fetchedAt) < cacheTTL {
            return cached.coordinates
        }

        // 1. Adım: Koordinat-tabanlı endpoint (TKGMParcelService ile aynı URL, geometry dahil)
        let lat = String(format: "%.6f", coordinate.latitude)
        let lng = String(format: "%.6f", coordinate.longitude)
        let coordinateURLs = [
            "https://cbsapi.tkgm.gov.tr/megsiswebapi.v3.1/api/parsel/\(lat)/\(lng)",
            "https://cbsapi.tkgm.gov.tr/megsiswebapi.v3/api/parsel/\(lat)/\(lng)"
        ]

        for urlString in coordinateURLs {
            guard let url = URL(string: urlString) else { continue }
            if let coords = await fetchCoordinates(from: url) {
                let entry = CachedGeometry(coordinates: coords, fetchedAt: Date())
                cache[coordKey] = entry
                return coords
            }
        }

        // 2. Adım: Fallback — mahalleId/ada/parsel endpoint'i
        let parcelKey = "\(fallbackParcel.mahalleId)-\(fallbackParcel.adaNo)-\(fallbackParcel.parselNo)"
        if let cached = cache[parcelKey], Date().timeIntervalSince(cached.fetchedAt) < cacheTTL {
            return cached.coordinates
        }

        let parcelURLs = [
            "https://cbsapi.tkgm.gov.tr/megsiswebapi.v3.1/api/parsel/\(fallbackParcel.mahalleId)/\(fallbackParcel.adaNo)/\(fallbackParcel.parselNo)",
            "https://cbsapi.tkgm.gov.tr/megsiswebapi.v3/api/parsel/\(fallbackParcel.mahalleId)/\(fallbackParcel.adaNo)/\(fallbackParcel.parselNo)"
        ]

        for urlString in parcelURLs {
            guard let url = URL(string: urlString) else { continue }
            if let coords = await fetchCoordinates(from: url) {
                let entry = CachedGeometry(coordinates: coords, fetchedAt: Date())
                cache[parcelKey] = entry
                return coords
            }
        }

        return nil
    }

    // MARK: - Private

    private func fetchCoordinates(from url: URL) async -> [CLLocationCoordinate2D]? {
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return nil
            }
            return parseGeoJSON(data: data)
        } catch {
            return nil
        }
    }

    /// GeoJSON Feature veya FeatureCollection içinden ilk Polygon halkasının koordinatlarını ayrıştırır.
    private func parseGeoJSON(data: Data) -> [CLLocationCoordinate2D]? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        // Feature veya doğrudan geometry objesini bul
        let geometry: [String: Any]?
        if let featureGeom = root["geometry"] as? [String: Any] {
            // Feature formatı: { "type": "Feature", "geometry": {...}, "properties": {...} }
            geometry = featureGeom
        } else if let type = root["type"] as? String, type == "Polygon" || type == "MultiPolygon" {
            // Doğrudan geometry objesi
            geometry = root
        } else if let features = root["features"] as? [[String: Any]],
                  let first = features.first,
                  let geom = first["geometry"] as? [String: Any] {
            // FeatureCollection
            geometry = geom
        } else {
            geometry = nil
        }

        guard let geom = geometry,
              let type = geom["type"] as? String else { return nil }

        switch type {
        case "Polygon":
            guard let rings = geom["coordinates"] as? [[[Double]]],
                  let outer = rings.first else { return nil }
            return toCoordinates(outer)

        case "MultiPolygon":
            guard let polys = geom["coordinates"] as? [[[[Double]]]],
                  let outer = polys.first?.first else { return nil }
            return toCoordinates(outer)

        default:
            return nil
        }
    }

    private func toCoordinates(_ pairs: [[Double]]) -> [CLLocationCoordinate2D] {
        pairs.compactMap { pair in
            guard pair.count >= 2 else { return nil }
            // GeoJSON standardı: [longitude, latitude]
            return CLLocationCoordinate2D(latitude: pair[1], longitude: pair[0])
        }
    }
}
