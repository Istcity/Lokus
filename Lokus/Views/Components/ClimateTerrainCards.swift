// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// İklim ve anlık hava — arazi yapısı hariç.
struct ClimateEnvironmentCard: View {
    let profile: RegionEnvironmentProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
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

            if let alert = profile.precipitationAlert {
                Divider()
                precipitationAlertSection(alert)
            }
        }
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
        }
    }
}

/// Dere yatağı, dağlık alan, kıyı vb. arazi yapısı.
struct TerrainStructureCard: View {
    let profile: RegionEnvironmentProfile

    private var groupedTerrain: [(section: String, features: [TerrainProximityFeature])] {
        let features = profile.terrainProximityFeatures
        guard !features.isEmpty else { return [] }

        return TerrainProximityFeature.Category.sectionOrder.compactMap { title in
            let sectionFeatures = features.filter { $0.category.sectionTitle == title }
            guard !sectionFeatures.isEmpty else { return nil }
            return (title, sectionFeatures)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if groupedTerrain.isEmpty {
                Text("Bu konum için kayıtlı arazi yapısı özelliği bulunamadı.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(groupedTerrain.enumerated()), id: \.offset) { index, group in
                    if index > 0 { Divider() }
                    Text(group.section)
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    ForEach(group.features) { feature in
                        terrainRow(feature)
                    }
                }
            }

            if let coast = profile.nearestCoastName, let km = profile.nearestCoastKm {
                Divider()
                HStack(spacing: 8) {
                    Image(systemName: "water.waves")
                        .foregroundStyle(Color("AccentOrange"))
                    Text("En yakın kıyı: \(coast) (~\(String(format: "%.1f", km)) km)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func terrainRow(_ feature: TerrainProximityFeature) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: feature.icon)
                .foregroundStyle(feature.isHighlight ? Color("AccentOrange") : .secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(feature.title)
                        .font(.subheadline.weight(.medium))
                    if feature.certainty == .low {
                        Text(feature.certainty.label)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.12), in: Capsule())
                    }
                }
                Text(feature.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Fay hattı + zemin çarpanı ile birleşik deprem riski kartı.
struct EarthquakeRiskCard: View {
    let assessment: EarthquakeRiskAssessment

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "waveform.path.ecg")
                    .foregroundStyle(Color("DangerRed"))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Birleşik risk: \(assessment.adjustedRisk.rawValue)")
                        .font(.subheadline.bold())
                    if assessment.adjustedRisk != assessment.baseRisk {
                        Text("Fay tabanı \(assessment.baseRisk.rawValue) → zeminle \(assessment.adjustedRisk.rawValue)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Fay mesafesi + zemin çarpanı")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                Text(assessment.adjustedRisk.rawValue)
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(riskTint(assessment.adjustedRisk).opacity(0.18), in: Capsule())
                    .foregroundStyle(riskTint(assessment.adjustedRisk))
            }

            Text("Fay hattı mesafesi")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                Image(systemName: "line.3.crossed.swirl.circle")
                    .foregroundStyle(Color("DangerRed"))
                VStack(alignment: .leading, spacing: 2) {
                    Text(assessment.faultName)
                        .font(.caption.bold())
                    Text(assessment.faultSystem)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 12) {
                metric(label: "Mesafe", value: String(format: "%.1f km", assessment.distanceKm))
                metric(label: "Etkin*", value: String(format: "%.0f km", assessment.effectiveDistanceKm))
                metric(label: "Maks.", value: assessment.faultMagnitude)
            }

            Text("Zemin bilgisi")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                metric(label: "Sınıf", value: assessment.soilClass.shortLabel)
                metric(label: "Çarpan", value: String(format: "×%.2f", assessment.soilMultiplier))
                metric(label: "Taban risk", value: assessment.baseRisk.rawValue)
            }

            ForEach(assessment.soilFactors, id: \.self) { factor in
                Text("• \(factor)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Text(assessment.advisory)
                .font(.caption)
                .foregroundStyle(.secondary)

            if let analysis = assessment.faultAnalysis {
                HStack(spacing: 8) {
                    countBadge("\(analysis.within5km)", label: "≤5 km")
                    countBadge("\(analysis.within15km)", label: "≤15 km")
                    countBadge("\(analysis.within30km)", label: "≤30 km")
                }

                Text("Fay baremi: <50 km yüksek · 50–100 km orta · ≥100 km düşük · *Etkin mesafe = mesafe ÷ zemin çarpanı")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                if analysis.nearbyFaults.count > 1 {
                    Text("Yakın segmentler")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    ForEach(analysis.nearbyFaults.prefix(4)) { match in
                        HStack {
                            Text(match.fault.name)
                                .font(.caption2)
                                .lineLimit(1)
                            Spacer()
                            Text(String(format: "%.1f km", match.distanceKm))
                                .font(.caption2.bold())
                        }
                    }
                }
            }

            Text(assessment.faultDescription)
                .font(.caption2)
                .foregroundStyle(.tertiary)

            Text("Bilgilendirme amaçlıdır; resmi zemin etüdü / deprem yönetmeliği yerine geçmez.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color("DangerRed").opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private func riskTint(_ level: RiskLevel) -> Color {
        switch level {
        case .high: Color("DangerRed")
        case .medium: Color("WarningAmber")
        case .low: Color("SuccessGreen")
        }
    }

    private func metric(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.bold())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func countBadge(_ count: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(count)
                .font(.caption.bold())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }
}

/// Geriye dönük sarmalayıcı — coğrafya ile birleşik kart üretir.
struct FaultProximityView: View {
    let fault: FaultLine
    let distanceKm: Double
    var analysis: FaultProximityReport?
    var geographic: GeographicProximityReport?
    var terrainFeatures: [TerrainProximityFeature] = []

    var body: some View {
        EarthquakeRiskCard(
            assessment: EarthquakeRiskService.assess(
                distanceKm: distanceKm,
                fault: fault,
                faultAnalysis: analysis,
                geographic: geographic,
                terrainFeatures: terrainFeatures
            )
        )
    }
}
