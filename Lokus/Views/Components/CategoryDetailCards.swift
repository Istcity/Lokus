// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Arsa / Tarla için İmar Radarı ve Parsel Bilgi Bölümü
public struct LandRadarSectionView: View {
    public let land: LandProperty

    public init(land: LandProperty) {
        self.land = land
    }

    public var body: some View {
        VStack(spacing: 12) {
            // 1. İmar Radarı Durum Rozeti
            HStack(spacing: 12) {
                Image(systemName: land.zoningStatus.systemImage)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(land.zoningStatus.color)

                VStack(alignment: .leading, spacing: 2) {
                    Text("İMAR RADARI DURUMU")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(.secondary)
                        .tracking(0.8)

                    Text(land.zoningStatus.title)
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                }

                Spacer(minLength: 4)

                Text(land.zoningStatus.shortLabel)
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(land.zoningStatus.color.opacity(0.15), in: Capsule())
                    .foregroundStyle(land.zoningStatus.color)
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

            // 2. Parsel & Alan Metrikleri
            HStack(spacing: 8) {
                MetricPill(
                    title: "Toplam Alan",
                    value: "\(Int(land.totalArea)) m²",
                    icon: "square.dashed",
                    tint: .primary
                )

                MetricPill(
                    title: "m² Birim Değeri",
                    value: "₺\(Int(land.unitPricePerM2))",
                    icon: "chart.bar.fill",
                    tint: .primary
                )

                MetricPill(
                    title: "Kadastro",
                    value: land.parcelNumber,
                    icon: "map.fill",
                    tint: Color(red: 16/255, green: 185/255, blue: 129/255)
                )
            }

            // 3. Son Güncelleme / Teyit Notu
            HStack(spacing: 8) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.caption)
                    .foregroundStyle(.orange)

                Text("Son Teyit Tarihi: \(land.lastUpdatedDate.formatted(date: .abbreviated, time: .omitted)) • TKGM & Belediye e-İmar Taraması")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
        }
    }
}

/// Konut için Fiyat Analizi, Amortisman ve Yaşam Kriterleri Bölümü
public struct ResidentialDetailSectionView: View {
    public let property: ResidentialProperty
    public var onTransferToFeasibility: (() -> Void)?

    public init(property: ResidentialProperty, onTransferToFeasibility: (() -> Void)? = nil) {
        self.property = property
        self.onTransferToFeasibility = onTransferToFeasibility
    }

    public var body: some View {
        VStack(spacing: 12) {
            // 1. Fiyat Analizi, Amortisman ve Kira Çarpanı Kartı
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("FİYAT VE KİRA GETİRİ ANALİZİ", systemImage: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(.blue)
                        .tracking(0.8)

                    Spacer()

                    Text("₺\(Int(property.unitPricePerM2).formatted()) / m²")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.blue.opacity(0.12), in: Capsule())
                        .foregroundStyle(.blue)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("AMORTİSMAN SÜRESİ")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)

                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(String(format: "%.1f", property.rentalYieldYears))
                                .font(.system(size: 26, weight: .heavy, design: .rounded))
                                .foregroundStyle(.blue)

                            Text("Yıl Çarpanı")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Tahmini Aylık Kira")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("₺\(Int(property.monthlyRentEstimate).formatted()) / ay")
                            .font(.subheadline.bold())
                            .foregroundStyle(Color(red: 16/255, green: 185/255, blue: 129/255))
                    }
                }
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

            // 2. Yaşam & Bina Metrikleri (Oda Planı, Bina Yaşı, Brüt Alan)
            HStack(spacing: 8) {
                MetricPill(
                    title: "Oda Planı",
                    value: property.roomCount,
                    icon: "bed.double.fill",
                    tint: .primary
                )

                MetricPill(
                    title: "Bina Yaşı",
                    value: "\(property.buildingAge) Yaş",
                    icon: "building.fill",
                    tint: property.buildingAge <= 5 ? Color(red: 16/255, green: 185/255, blue: 129/255) : .primary
                )

                MetricPill(
                    title: "Brüt Alan",
                    value: "\(Int(property.grossArea)) m²",
                    icon: "aspectratio.fill",
                    tint: .primary
                )
            }

            // 3. Fizibiliteye Aktar Butonu
            if let onTransferToFeasibility {
                Button(action: onTransferToFeasibility) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.subheadline)
                        Text("Bu Verilerle Fizibilite Analizi Yap")
                            .font(.subheadline.bold())
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color("AccentOrange").opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(Color("AccentOrange"))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// DSİ Su Havzası & Dere Yatağı Taşkın Analiz Kartı
public struct DSIWaterBasinCardView: View {
    public let report: DSIWaterBasinReport

    public init(report: DSIWaterBasinReport) {
        self.report = report
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Başlık ve Durum Rozeti
            HStack(spacing: 10) {
                Image(systemName: report.protectionLevel.systemImage)
                    .font(.title3.bold())
                    .foregroundStyle(report.protectionLevel.color)

                VStack(alignment: .leading, spacing: 2) {
                    Text("DSİ SU HAVZASI & TAŞKIN RADARI")
                        .font(.system(size: 9.5, weight: .heavy))
                        .foregroundStyle(.secondary)
                        .tracking(0.7)

                    Text(report.protectionLevel.title)
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                }

                Spacer(minLength: 4)

                Text(report.protectionLevel.shortLabel)
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(report.protectionLevel.color.opacity(0.15), in: Capsule())
                    .foregroundStyle(report.protectionLevel.color)
            }

            // Metrik Satırı
            HStack(spacing: 8) {
                if let basin = report.nearestBasinName, let dist = report.distanceToBasinKm {
                    MetricPill(
                        title: "En Yakın Havza",
                        value: "\(dist) km",
                        icon: "drop.fill",
                        tint: .cyan
                    )
                }

                if let stream = report.nearestStreamName, let sDist = report.distanceToStreamM {
                    MetricPill(
                        title: "Dere Yatağı",
                        value: "\(Int(sDist)) m",
                        icon: "waveform.path.ecg",
                        tint: report.isFloodRiskPresent ? .red : .primary
                    )
                }
            }

            // DSİ / İSKİ Yapılaşma ve İmar Notu
            Text(report.protectionLevel.buildingPermissionNote)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .padding(.horizontal, 2)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}

/// Yüksek Gerilim Hattı Detay Rozeti & Uyarısı
struct HighVoltageProximityCardView: View {
    let report: HighVoltageProximityReport

    init(report: HighVoltageProximityReport) {
        self.report = report
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "bolt.horizontal.fill")
                    .font(.title3.bold())
                    .foregroundStyle(.yellow)

                VStack(alignment: .leading, spacing: 2) {
                    Text("TEİAŞ YÜKSEK GERİLİM RADARI")
                        .font(.system(size: 9.5, weight: .heavy))
                        .foregroundStyle(.secondary)
                        .tracking(0.7)

                    Text(report.nearestLine.name)
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                }

                Spacer(minLength: 4)

                Text("\(Int(report.distanceKm * 1000))m Yakın")
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.yellow.opacity(0.2), in: Capsule())
                    .foregroundStyle(.orange)
            }

            Text("İletim koridoruna ~\(Int(report.distanceKm * 1000)) metre mesafede. Yüksek gerilim hatları manyetik alan emniyet mesafesi ve tapu irtifak hakkı kısıtlamalarını kontrol ediniz.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}

struct MetricPill: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: icon)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}
