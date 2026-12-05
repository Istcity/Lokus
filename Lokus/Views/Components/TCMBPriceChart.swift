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
    @State private var selectedPeriod: String?

    private var points: [TCMBTimeSeriesPoint] {
        TCMBTimeSeriesStore.districtIndexedSeries(
            plate: plate,
            districtMultiplier: districtMultiplier,
            months: monthCount
        )
    }

    private var selectedPoint: TCMBTimeSeriesPoint? {
        guard let selectedPeriod else { return nil }
        return points.first { $0.period == selectedPeriod }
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
            HStack {
                InfoTitle(title: title, info: infoText, font: .caption.bold())
                Spacer()
                if let selected = selectedPoint {
                    Text("\(selected.period): \(Int(selected.housePricePerM2).formatted()) ₺/m²")
                        .font(.caption2.bold())
                        .foregroundStyle(Color("AccentOrange"))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color("AccentOrange").opacity(0.12), in: Capsule())
                }
            }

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

                    if let selected = selectedPoint, selected.period == point.period {
                        RuleMark(x: .value("Seçili", selected.period))
                            .foregroundStyle(Color("AccentOrange").opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        PointMark(
                            x: .value("Seçili", selected.period),
                            y: .value("₺/m²", selected.housePricePerM2)
                        )
                        .foregroundStyle(Color("AccentOrange"))
                        .symbolSize(40)
                    }
                }
                .frame(height: 140)
                .chartXSelection(value: $selectedPeriod)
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
                .chartYAxis {
                    AxisMarks(position: .trailing) { value in
                        AxisGridLine()
                        if let amount = value.as(Double.self) {
                            AxisValueLabel {
                                Text(Self.compactTRY(amount))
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

    private static func compactTRY(_ value: Double) -> String {
        if value >= 1_000_000 {
            return String(format: "%.1f Mn", value / 1_000_000)
        }
        if value >= 1_000 {
            return "\(Int((value / 1_000).rounded())) B"
        }
        return "\(Int(value))"
    }
}
