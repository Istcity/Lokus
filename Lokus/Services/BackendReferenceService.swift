// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Geo backend — TKGM, iklim, fay, fiyat referans uçları.
actor BackendReferenceService {
    static let shared = BackendReferenceService()

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        session = URLSession(configuration: config)
    }

    func fetchPriceReference(districtId: Int) async -> [String: Any]? {
        await getJSON(path: "api/prices/district/\(districtId)")
    }

    func fetchTCMBProvince(plate: Int) async -> [String: Any]? {
        await getJSON(path: "api/prices/tcmb/province/\(plate)")
    }

    func fetchClimate(lat: Double, lng: Double) async -> [String: Any]? {
        await getJSON(path: "api/climate", query: [
            URLQueryItem(name: "lat", value: String(lat)),
            URLQueryItem(name: "lng", value: String(lng)),
        ])
    }

    func fetchFaults(bbox: String? = nil) async -> [String: Any]? {
        var query: [URLQueryItem] = []
        if let bbox { query.append(URLQueryItem(name: "bbox", value: bbox)) }
        return await getJSON(path: "api/faults", query: query)
    }

    func fetchTKGMParcel(lat: Double, lng: Double) async -> [String: Any]? {
        await getJSON(path: "api/tkgm/parcel", query: [
            URLQueryItem(name: "lat", value: String(lat)),
            URLQueryItem(name: "lng", value: String(lng)),
        ])
    }

    private func getJSON(path: String, query: [URLQueryItem] = []) async -> [String: Any]? {
        guard AppConfiguration.isGeoBackendConfigured,
              let base = AppConfiguration.geoBackendURL else { return nil }

        guard var components = URLComponents(
            url: base.appendingPathComponent(path),
            resolvingAgainstBaseURL: false
        ) else {
            return nil
        }
        if !query.isEmpty { components.queryItems = query }

        guard let url = components.url else { return nil }

        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            return try JSONSerialization.jsonObject(with: data) as? [String: Any]
        } catch {
            return nil
        }
    }
}
