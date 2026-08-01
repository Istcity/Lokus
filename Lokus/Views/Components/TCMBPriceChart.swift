// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Charts
import SwiftUI

/// TCMB + ilçe endeks fiyat zaman serisi grafiği (son 5 yıl).
struct TCMBPriceChart: View {
    let plate: Int
    var districtMultiplier: Double = 1.0
    var title: String = "Fiyat Zaman Serisi"
    var infoText: String = "TCMB konut birim fiyat endeksinden türetilen yaklaşık m² fiyat serisidir. İlçe çarpanı uygulanabilir. Resmi ekspertiz yerine geçmez."

    private let monthCount = 60 // son 5 yıl

    private var points: [TCMBTimeSeriesPoint] {
        TCMBTimeSeriesStore.districtIndexedSeries(
            plate: plate,
            districtMultiplier: districtMultiplier,
            months: monthCount
        )
    }

    /// Eksen etiketleri: yalnızca yıl (çakışmayı önler).
    private var yearTickPeriods: [String] {
        var seen = Set<String>()
        var ticks: [String] = []
        for point in points {
            let year = String(point.period.prefix(4))
            if seen.insert(year).inserted {
                ticks.append(point.period)
            }
        }
        return ticks
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            InfoTitle(title: title, info: infoText, font: .caption.bold())

            if points.count >= 3 {
                Chart(points) { point in
                    LineMark(
                        x: .value("Dönem", point.period),
                        y: .value("₺/m²", point.housePricePerM2)
                    )
                    .foregroundStyle(Color("AccentOrange"))
                    AreaMark(
                        x: .value("Dönem", point.period),
                        y: .value("₺/m²", point.housePricePerM2)
                    )
                    .foregroundStyle(Color("AccentOrange").opacity(0.12))
                }
                .frame(height: 140)
                .chartXAxis {
                    AxisMarks(values: yearTickPeriods) { value in
                        AxisGridLine()
                        AxisTick()
                        if let period = value.as(String.self) {
                            AxisValueLabel {
                                Text(String(period.prefix(4)))
                                    .font(.caption2)
                            }
                        }
                    }
                }

                if let latest = points.last, let first = points.first {
                    let change = first.housePricePerM2 > 0
                        ? ((latest.housePricePerM2 - first.housePricePerM2) / first.housePricePerM2) * 100
                        : 0
                    Text("Son 5 yıl · Son: \(Int(latest.housePricePerM2).formatted()) ₺/m² · Değişim \(String(format: "%+.0f%%", change))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            } else {
                Text("Zaman serisi verisi henüz yüklenmedi.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
