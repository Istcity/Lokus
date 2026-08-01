// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

struct HighVoltageLine: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let voltageKv: Int
    let startLatitude: Double
    let startLongitude: Double
    let endLatitude: Double
    let endLongitude: Double
    let corridorWidthM: Double

    var startCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: startLatitude, longitude: startLongitude)
    }

    var endCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: endLatitude, longitude: endLongitude)
    }
}

struct HighVoltageCrossing: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double
    let lineId: String
    let note: String?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct HighVoltageTransmissionIndex: Codable {
    let version: String
    let lines: [HighVoltageLine]
    let crossings: [HighVoltageCrossing]
}

enum HighVoltageCorridorStatus: String, Equatable {
    case underCorridor = "Hat koridoru altında / üzerinde"
    case veryNear = "Hatta çok yakın"
    case near = "İletim hattına yakın"
    case distant = "Uzak"

    var tint: String {
        switch self {
        case .underCorridor, .veryNear: "WarningAmber"
        case .near: "AccentOrange"
        case .distant: "TextSecondary"
        }
    }
}

struct HighVoltageProximityReport: Equatable {
    let nearestLine: HighVoltageLine
    let distanceKm: Double
    let corridorStatus: HighVoltageCorridorStatus
    let nearestCrossing: HighVoltageCrossing?
    let crossingDistanceKm: Double?
    let detail: String
}

enum HighVoltageReferenceStore {
    private static let index: HighVoltageTransmissionIndex? = load()

    static var lines: [HighVoltageLine] { index?.lines ?? [] }
    static var crossings: [HighVoltageCrossing] { index?.crossings ?? [] }

    private static func load() -> HighVoltageTransmissionIndex? {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "high_voltage_transmission",
            cacheKey: "high_voltage_transmission"
        ) else { return nil }
        return try? JSONDecoder().decode(HighVoltageTransmissionIndex.self, from: data)
    }
}

enum HighVoltageProximityAnalyzer {
    static func analyze(at coordinate: CLLocationCoordinate2D) -> HighVoltageProximityReport? {
        let lines = HighVoltageReferenceStore.lines
        guard !lines.isEmpty else { return nil }

        var bestLine: (line: HighVoltageLine, km: Double)?
        for line in lines {
            let km = GeoUtils.distanceToSegment(
                point: coordinate,
                segmentStart: line.startCoordinate,
                segmentEnd: line.endCoordinate,
                samples: 24
            )
            let corridorKm = line.corridorWidthM / 1000.0
            let effective = max(0, km - corridorKm)
            if bestLine == nil || effective < bestLine!.km {
                bestLine = (line, effective)
            }
        }

        guard let best = bestLine else { return nil }

        var nearestCrossing: HighVoltageCrossing?
        var crossingKm: Double?
        for crossing in HighVoltageReferenceStore.crossings {
            let km = GeoUtils.haversineDistance(from: coordinate, to: crossing.coordinate)
            if crossingKm == nil || km < crossingKm! {
                crossingKm = km
                nearestCrossing = crossing
            }
        }

        let status = corridorStatus(distanceKm: best.km, crossingKm: crossingKm)
        let detail = buildDetail(
            line: best.line,
            distanceKm: best.km,
            status: status,
            crossing: nearestCrossing,
            crossingKm: crossingKm
        )

        return HighVoltageProximityReport(
            nearestLine: best.line,
            distanceKm: best.km,
            corridorStatus: status,
            nearestCrossing: nearestCrossing,
            crossingDistanceKm: crossingKm,
            detail: detail
        )
    }

    static func terrainFeature(from report: HighVoltageProximityReport) -> TerrainProximityFeature {
        TerrainProximityFeature(
            id: "terrain-hv-\(report.nearestLine.id)",
            category: .highVoltage,
            title: "Yüksek gerilim hattı",
            detail: report.detail,
            distanceKm: report.distanceKm,
            icon: "bolt.horizontal.fill",
            isHighlight: report.corridorStatus == .underCorridor || report.corridorStatus == .veryNear,
            certainty: .high
        )
    }

    private static func corridorStatus(distanceKm: Double, crossingKm: Double?) -> HighVoltageCorridorStatus {
        if distanceKm <= 0.15 { return .underCorridor }
        if distanceKm <= 0.4 { return .veryNear }
        if distanceKm <= 1.5 { return .near }
        if let crossingKm, crossingKm <= 0.5 { return .veryNear }
        return .distant
    }

    private static func buildDetail(
        line: HighVoltageLine,
        distanceKm: Double,
        status: HighVoltageCorridorStatus,
        crossing: HighVoltageCrossing?,
        crossingKm: Double?
    ) -> String {
        var parts = ["\(line.name) (\(line.voltageKv) kV) — \(formatKm(distanceKm)). \(status.rawValue)"]
        if let crossing, let crossingKm {
            parts.append("En yakın geçiş: \(crossing.name) — \(formatKm(crossingKm))")
            if let note = crossing.note, !note.isEmpty {
                parts.append(note)
            }
        }
        parts.append("Elektromanyetik alan, yapı yüksekliği ve imar kısıtları için TEİAŞ / belediye onayı gerekebilir.")
        return parts.joined(separator: ". ")
    }

    private static func formatKm(_ km: Double) -> String {
        km < 1 ? String(format: "%.0f m", km * 1000) : String(format: "%.1f km", km)
    }
}
