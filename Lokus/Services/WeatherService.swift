// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Open-Meteo anlık hava durumu (ücretsiz, API anahtarı gerekmez).
actor WeatherService {
    static let shared = WeatherService()

    private let session: URLSession
    private var weatherCache: [String: (snapshot: CurrentWeatherSnapshot, expiry: Date)] = [:]
    private var precipCache: [String: (alert: PrecipitationAlert, expiry: Date)] = [:]
    private var climateCache: [String: (normals: (summerC: Double?, winterC: Double?, precipMm: Double?), expiry: Date)] = [:]
    private let cacheTTL: TimeInterval = 30 * 60
    private let climateCacheTTL: TimeInterval = 24 * 3600

    private static let openMeteoHourlyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return f
    }()

    private static let isoFractionalFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoStandardFormatter = ISO8601DateFormatter()

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        session = URLSession(configuration: config)
    }

    func currentWeather(at coordinate: CLLocationCoordinate2D) async -> CurrentWeatherSnapshot? {
        let key = String(format: "%.3f,%.3f", coordinate.latitude, coordinate.longitude)
        if let cached = weatherCache[key], cached.expiry > Date() {
            return cached.snapshot
        }

        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(coordinate.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,relative_humidity_2m,precipitation,weather_code,wind_speed_10m"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "1"),
        ]

        guard let url = components.url else { return nil }

        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            guard let snapshot = parseCurrentWeather(data: data) else { return nil }
            weatherCache[key] = (snapshot, Date().addingTimeInterval(cacheTTL))
            return snapshot
        } catch {
            return nil
        }
    }

    /// Önümüzdeki 24 saat için yağış uyarısı kontrolü.
    func precipitationAlert(at coordinate: CLLocationCoordinate2D) async -> PrecipitationAlert? {
        let key = String(format: "%.3f,%.3f", coordinate.latitude, coordinate.longitude)
        if let cached = precipCache[key], cached.expiry > Date() {
            return cached.alert
        }

        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(coordinate.longitude)),
            URLQueryItem(name: "hourly", value: "precipitation,precipitation_probability,weather_code"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "2"),
        ]
        guard let url = components.url else { return nil }

        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            guard let alert = parsePrecipitationAlert(data: data) else { return nil }
            precipCache[key] = (alert, Date().addingTimeInterval(cacheTTL))
            return alert
        } catch {
            return nil
        }
    }

    /// Open-Meteo iklim normalleri — yerel iklim teyidi için.
    func climateNormals(at coordinate: CLLocationCoordinate2D) async -> (summerC: Double?, winterC: Double?, precipMm: Double?)? {
        let key = String(format: "%.2f,%.2f", coordinate.latitude, coordinate.longitude)
        if let cached = climateCache[key], cached.expiry > Date() {
            return cached.normals
        }

        var components = URLComponents(string: "https://climate-api.open-meteo.com/v1/climate")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(coordinate.longitude)),
            URLQueryItem(name: "start_date", value: "1991-01-01"),
            URLQueryItem(name: "end_date", value: "2020-12-31"),
            URLQueryItem(name: "models", value: "EC_Earth3P_HR"),
            URLQueryItem(name: "monthly", value: "temperature_2m_mean,precipitation_sum"),
            URLQueryItem(name: "timezone", value: "auto"),
        ]
        guard let url = components.url else { return nil }

        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let monthly = json["monthly"] as? [String: Any],
                  let temps = monthly["temperature_2m_mean"] as? [Double],
                  let precip = monthly["precipitation_sum"] as? [Double],
                  temps.count >= 12 else { return nil }

            let summerMonths = [5, 6, 7]
            let winterMonths = [11, 0, 1]
            let summer = summerMonths.map { temps[$0] }.reduce(0, +) / 3
            let winter = winterMonths.map { temps[$0] }.reduce(0, +) / 3
            let annualPrecip = precip.reduce(0, +)
            let result = (summerC: Optional(summer), winterC: Optional(winter), precipMm: Optional(annualPrecip))
            climateCache[key] = (result, Date().addingTimeInterval(climateCacheTTL))
            return result
        } catch {
            return nil
        }
    }

    private func parsePrecipitationAlert(data: Data) -> PrecipitationAlert? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let hourly = json["hourly"] as? [String: Any],
              let times = hourly["time"] as? [String],
              let precip = hourly["precipitation"] as? [Double],
              let probability = hourly["precipitation_probability"] as? [Int],
              let codes = hourly["weather_code"] as? [Int],
              !times.isEmpty else {
            return nil
        }

        let now = Date()
        let horizon = now.addingTimeInterval(24 * 3600)

        var maxPrecip = 0.0
        var maxProb: Int?
        var peakHour: Date?
        var rainHours = 0

        for index in 0..<min(times.count, precip.count) {
            let rawTime = times[index]
            guard let hour = Self.openMeteoHourlyFormatter.date(from: rawTime)
                    ?? Self.isoFractionalFormatter.date(from: rawTime)
                    ?? Self.isoStandardFormatter.date(from: rawTime) else {
                continue
            }
            guard hour >= now, hour <= horizon else { continue }

            let amount = precip[index]
            let prob = index < probability.count ? probability[index] : 0
            let code = index < codes.count ? codes[index] : 0
            if amount > 0.1 || prob >= 40 || (51...67).contains(code) || (80...82).contains(code) {
                rainHours += 1
            }
            if amount > maxPrecip {
                maxPrecip = amount
                maxProb = prob
                peakHour = hour
            }
        }

        let hasAlert = maxPrecip >= 1.0 || (maxProb ?? 0) >= 55 || rainHours >= 3
        let summary: String
        if hasAlert {
            if maxPrecip >= 5 {
                summary = "Önümüzdeki 24 saatte kuvvetli yağış bekleniyor."
            } else if (maxProb ?? 0) >= 70 {
                summary = "Yüksek yağış olasılığı — planlamanızı gözden geçirin."
            } else {
                summary = "Hafif/orta yağış ihtimali var."
            }
        } else {
            summary = "Önümüzdeki 24 saatte belirgin yağış beklenmiyor."
        }

        return PrecipitationAlert(
            hasAlert: hasAlert,
            maxPrecipitationMm: maxPrecip,
            maxProbabilityPercent: maxProb,
            peakHour: peakHour,
            summary: summary
        )
    }

    private func parseCurrentWeather(data: Data) -> CurrentWeatherSnapshot? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let current = json["current"] as? [String: Any],
              let temp = current["temperature_2m"] as? Double,
              let code = current["weather_code"] as? Int else {
            return nil
        }

        return CurrentWeatherSnapshot(
            temperatureC: temp,
            weatherCode: code,
            conditionText: WMOWeatherCode.description(for: code),
            humidityPercent: current["relative_humidity_2m"] as? Int,
            precipitationMm: current["precipitation"] as? Double,
            windSpeedKmh: current["wind_speed_10m"] as? Double,
            fetchedAt: Date(),
            provider: "Open-Meteo"
        )
    }
}
