// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

struct FaultMatch: Identifiable, Equatable {
    let fault: FaultLine
    let distanceKm: Double
    let riskLevel: RiskLevel
    let advisory: String

    var id: String { fault.id }
}

/// Detaylı fay yakınlık analizi.
struct FaultProximityReport: Equatable {
    let primary: FaultMatch
    let nearbyFaults: [FaultMatch]
    let within5km: Int
    let within15km: Int
    let within30km: Int

    static func analyze(at coordinate: CLLocationCoordinate2D, faults: [FaultLine]) -> FaultProximityReport? {
        let active = faults.filter(\.isActiveFault)
        guard !active.isEmpty else { return nil }

        var matches: [FaultMatch] = []
        for fault in active {
            let km = GeoUtils.distanceToSegment(
                point: coordinate,
                segmentStart: fault.startCoordinate,
                segmentEnd: fault.endCoordinate,
                samples: 32
            )
            matches.append(
                FaultMatch(
                    fault: fault,
                    distanceKm: km,
                    riskLevel: RiskLevel.from(distanceKm: km),
                    advisory: advisory(for: km, fault: fault)
                )
            )
        }

        matches.sort { $0.distanceKm < $1.distanceKm }
        guard let primary = matches.first else { return nil }

        let within5 = matches.filter { $0.distanceKm <= 5 }.count
        let within15 = matches.filter { $0.distanceKm <= 15 }.count
        let within30 = matches.filter { $0.distanceKm <= 30 }.count

        return FaultProximityReport(
            primary: primary,
            nearbyFaults: Array(matches.prefix(6)),
            within5km: within5,
            within15km: within15,
            within30km: within30
        )
    }

    private static func advisory(for km: Double, fault: FaultLine) -> String {
        if km < 5 {
            return "\(fault.systemLabel) üzerinde veya çok yakın — zemin etüdü ve yapı denetimi şart"
        }
        if km < 20 {
            return "Aktif faya yakın (<20 km) — yüksek sismik risk; güçlendirme ve sigorta koşullarını kontrol edin"
        }
        if km < 50 {
            return "Aktif fay etkisi bandı (<50 km) — yüksek risk; yerel zemin sınıfı ve deprem yönetmeliği kritik"
        }
        if km < 75 {
            return "Orta mesafe fay etkisi (50–75 km) — bölgesel sismik tasarım kuralları geçerli"
        }
        if km < 100 {
            return "Orta-uzak fay etkisi (75–100 km) — genel deprem riski devam eder"
        }
        return "Bu segmentten uzak (≥100 km) — bölgesel fay sistemini yine de değerlendirin"
    }
}
