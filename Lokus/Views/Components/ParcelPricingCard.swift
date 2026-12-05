// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Parsel alanı × KAKS ile gösterge değer kartı.
struct ParcelPricingCard: View {
    let valuation: ParcelPricingService.ParcelValuation

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let label = valuation.parcelLabel {
                Text(label)
                    .font(.caption.bold())
            }
            HStack {
                metric("Parsel", value: "\(Int(valuation.landAreaM2).formatted()) m²")
                metric("İnşaat alanı", value: "\(Int(valuation.buildableAreaM2).formatted()) m²")
            }
            HStack {
                metric("Ham arsa değeri", value: "\(Int(valuation.landValue).formatted()) ₺")
                metric("Tahmini proje hasılatı", value: "\(Int(valuation.buildableValue).formatted()) ₺")
            }
            Text("Gösterge parsel değeri: \(Int(valuation.totalIndicativeValue).formatted()) ₺")
                .font(.footnote.bold())
            Text("KAKS \(valuation.kaks, format: .number.precision(.fractionLength(2))) × \(Int(valuation.housePricePerM2).formatted()) ₺/m²")
                .font(.caption2)
                .foregroundStyle(.tertiary)
            Text("Resmi ekspertiz veya satış taahhüdü değildir.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.caption.bold())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
