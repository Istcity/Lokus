// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// İklim, anlık hava ve çevresel manzara kartı.
struct EnvironmentProfileCard: View {
    let profile: RegionEnvironmentProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("İklim ve Çevre", systemImage: "leaf.fill")
                .font(.headline)
                .foregroundStyle(Color("PrimaryNavy"))

            if let weather = profile.currentWeather {
                currentWeatherSection(weather)
                Divider()
            }

            HStack(spacing: 16) {
                climateStat(icon: "sun.max.fill", title: "Yaz ort.", value: "\(Int(profile.climate.avgSummerTempC))°C")
                climateStat(icon: "snowflake", title: "Kış ort.", value: "\(Int(profile.climate.avgWinterTempC))°C")
                climateStat(icon: "cloud.rain.fill", title: "Yağış", value: "\(profile.climate.annualPrecipitationMm) mm")
            }

            Text(profile.climate.climateType)
                .font(.subheadline.bold())

            Text("\(profile.climate.summerDescription) \(profile.climate.winterDescription)")
                .font(.caption)
                .foregroundStyle(.secondary)

            if !highlightFeatures.isEmpty {
                Divider()
                Text("Çevresel Özellikler")
                    .font(.subheadline.bold())
                ForEach(highlightFeatures) { feature in
                    landscapeRow(feature)
                }
            }

            if !otherFeatures.isEmpty {
                ForEach(otherFeatures) { feature in
                    landscapeRow(feature)
                }
            }

            if let alert = profile.precipitationAlert {
                Divider()
                precipitationAlertSection(alert)
            }

            if let verification = profile.verification, let weatherMetric = verification.metrics.first(where: { $0.domain == .weather }) {
                Divider()
                VerifiedDataBadge(metric: weatherMetric, compact: false)
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func currentWeatherSection(_ weather: CurrentWeatherSnapshot) -> some View {
        HStack(spacing: 12) {
            Image(systemName: weather.iconName)
                .font(.title)
                .foregroundStyle(Color("AccentOrange"))
                .symbolRenderingMode(.multicolor)
            VStack(alignment: .leading, spacing: 4) {
                Text("Güncel Hava")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(String(format: "%.0f°C", weather.temperatureC))
                    .font(.title2.bold())
                Text(weather.conditionText)
                    .font(.subheadline)
                HStack(spacing: 8) {
                    if let humidity = weather.humidityPercent {
                        Label("\(humidity)%", systemImage: "humidity.fill")
                    }
                    if let precip = weather.precipitationMm, precip > 0 {
                        Label(String(format: "%.1f mm", precip), systemImage: "cloud.rain.fill")
                    }
                    if let wind = weather.windSpeedKmh {
                        Label(String(format: "%.0f km/s", wind), systemImage: "wind")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                Text("Kaynak: \(weather.provider) · \(weather.fetchedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var highlightFeatures: [LandscapeFeature] {
        profile.landscapeFeatures.filter { $0.isHighlight && $0.category != .climate }
    }

    private var otherFeatures: [LandscapeFeature] {
        profile.landscapeFeatures.filter { !$0.isHighlight && $0.category != .climate }
    }

    private func climateStat(icon: String, title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .foregroundStyle(Color("AccentOrange"))
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.bold())
        }
        .frame(maxWidth: .infinity)
    }

    private func precipitationAlertSection(_ alert: PrecipitationAlert) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Yağış Uyarısı", systemImage: "cloud.rain.fill")
                .font(.subheadline.bold())
                .foregroundStyle(alert.hasAlert ? Color("WarningAmber") : Color("SuccessGreen"))

            Text(alert.summary)
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                if alert.maxPrecipitationMm > 0 {
                    Label(String(format: "%.1f mm", alert.maxPrecipitationMm), systemImage: "drop.fill")
                        .font(.caption2)
                }
                if let prob = alert.maxProbabilityPercent {
                    Label("%\(prob) olasılık", systemImage: "percent")
                        .font(.caption2)
                }
                if let peak = alert.peakHour {
                    Label(peak.formatted(date: .omitted, time: .shortened), systemImage: "clock")
                        .font(.caption2)
                }
            }
            .foregroundStyle(.secondary)

            Text("24 saatlik tahmin · Open-Meteo")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }

    private func landscapeRow(_ feature: LandscapeFeature) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: feature.icon)
                .foregroundStyle(feature.isHighlight ? Color("AccentOrange") : .secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(feature.title)
                    .font(.subheadline.weight(.medium))
                Text(feature.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    EnvironmentProfileCard(
        profile: EnvironmentAnalysisService.analyze(
            coordinate: .init(latitude: 40.99, longitude: 29.02),
            provinceName: "İstanbul",
            districtName: "Kadıköy"
        )
    )
    .padding()
}
