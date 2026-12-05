// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// İmar bilgisi satırı — TAKS/KAKS açılımlarıyla.
struct ZoningInfoRow: View {
    let zoning: ZoningInfo
    var parcelArea: Double? = nil
    var dsiReport: DSIWaterBasinReport? = nil
    var showDisclaimer = false
    var embedded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !embedded {
                HStack {
                    Text("İmar Durumu")
                        .font(.subheadline.bold())
                    Spacer()
                    if showDisclaimer {
                        Text("Tahmini")
                            .font(.caption2)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color("WarningAmber").opacity(0.2), in: Capsule())
                            .foregroundStyle(Color("WarningAmber"))
                    }
                }
            } else if showDisclaimer {
                HStack {
                    Spacer()
                    Text("Tahmini")
                        .font(.caption2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color("WarningAmber").opacity(0.2), in: Capsule())
                        .foregroundStyle(Color("WarningAmber"))
                }
            }

            HStack(spacing: 8) {
                Image(systemName: zoning.statusIcon)
                    .foregroundStyle(zoning.statusColor)
                Text(zoning.status.rawValue)
                    .font(.subheadline.bold())
                Spacer()
                Text(zoning.maxFloors)
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(zoning.statusColor.opacity(0.15), in: Capsule())
            }

            HStack(alignment: .top, spacing: 16) {
                zoningMetric(
                    abbreviation: "TAKS",
                    fullName: ZoningInfo.taksFullName,
                    value: zoning.taks
                )
                zoningMetric(
                    abbreviation: "KAKS",
                    fullName: ZoningInfo.kaksFullName,
                    value: zoning.kaks
                )
            }

            if let area = parcelArea, area > 0 {
                VStack(spacing: 6) {
                    HStack {
                        Text("Parsel Yüzölçümü")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(area).formatted()) m²")
                            .font(.caption.bold())
                    }
                    HStack {
                        Text("Taban Oturumu (TAKS \(String(format: "%.2f", zoning.taks)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("≈ \(Int(area * zoning.taks).formatted()) m²")
                            .font(.caption.bold())
                            .foregroundStyle(Color("AccentOrange"))
                    }
                    HStack {
                        Text("Toplam İnşaat Alanı (Emsal/KAKS \(String(format: "%.2f", zoning.kaks)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("≈ \(Int(area * zoning.kaks).formatted()) m²")
                            .font(.caption.bold())
                            .foregroundStyle(Color("SuccessGreen"))
                    }
                }
                .padding(10)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
            }

            if let dsi = dsiReport {
                Divider()
                    .padding(.vertical, 4)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: dsi.protectionLevel.systemImage)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(dsi.protectionLevel.color)
                        Text("DSİ Su Havzası & Dere Taşkın Koruma")
                            .font(.caption.bold())
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(dsi.protectionLevel.shortLabel)
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(dsi.protectionLevel.color.opacity(0.15), in: Capsule())
                            .foregroundStyle(dsi.protectionLevel.color)
                    }

                    Text(dsi.protectionLevel.buildingPermissionNote)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineSpacing(2)

                    HStack(spacing: 12) {
                        if let stream = dsi.nearestStreamName, let dist = dsi.distanceToStreamM {
                            HStack(spacing: 4) {
                                Image(systemName: "water.waves")
                                    .font(.system(size: 9))
                                    .foregroundStyle(dsi.isFloodRiskPresent ? .red : .cyan)
                                Text("\(stream): \(Int(dist))m")
                                    .font(.caption2.bold())
                                    .foregroundStyle(dsi.isFloodRiskPresent ? .red : .secondary)
                            }
                        }
                        if let basin = dsi.nearestBasinName, let dist = dsi.distanceToBasinKm {
                            HStack(spacing: 4) {
                                Image(systemName: "drop.fill")
                                    .font(.system(size: 9))
                                    .foregroundStyle(.cyan)
                                Text("\(basin): \(dist) km")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if dsi.isFloodRiskPresent {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption.bold())
                                .foregroundStyle(.red)
                            Text("Taşkın Riski: Dere yatağı 50m emniyet şeridi içinde yapılaşma yasaktır (2006/27 Başbakanlık Genelgesi).")
                                .font(.caption2.bold())
                                .foregroundStyle(.red)
                        }
                        .padding(6)
                        .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
                    }
                }
            }

            if showDisclaimer {
                Text("Parsel bazlı imar için belediyeden çap veya e-Plan sorgulayın.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(embedded ? 0 : 12)
        .background {
            if !embedded {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.ultraThinMaterial)
            }
        }
    }

    private func zoningMetric(abbreviation: String, fullName: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(abbreviation) \(value, format: .number.precision(.fractionLength(2)))")
                .font(.footnote.bold())
            Text(fullName)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
