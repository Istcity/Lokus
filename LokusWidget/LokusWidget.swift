// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Widget

import SwiftUI
import WidgetKit
import UIKit

struct LokusEntry: TimelineEntry {
    let date: Date
    let regionName: String
    let district: String
    let housePrice: Double
    let lokusScore: Int?
    let lokusGrade: String?
    let latitude: Double
    let longitude: Double
    let hasData: Bool
    let isFavorite: Bool
}

struct LokusProvider: TimelineProvider {
    func placeholder(in context: Context) -> LokusEntry {
        LokusEntry(
            date: Date(),
            regionName: "Mebusevleri",
            district: "Çankaya",
            housePrice: 85_000,
            lokusScore: 72,
            lokusGrade: "B",
            latitude: 39.92,
            longitude: 32.85,
            hasData: true,
            isFavorite: true
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (LokusEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LokusEntry>) -> Void) {
        let entry = loadEntry()
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func loadEntry() -> LokusEntry {
        let defaults = UserDefaults(suiteName: "group.com.sinannergiz.shared")

        // Prefer a saved favorite snapshot when available.
        let favoriteName = defaults?.string(forKey: "lokus_widget_favorite_name") ?? ""
        if !favoriteName.isEmpty {
            let district = defaults?.string(forKey: "lokus_widget_favorite_district") ?? ""
            let price = defaults?.double(forKey: "lokus_widget_favorite_price") ?? 0
            let score: Int? = {
                guard defaults?.object(forKey: "lokus_widget_favorite_score") != nil else { return nil }
                return defaults?.integer(forKey: "lokus_widget_favorite_score")
            }()
            let grade = defaults?.string(forKey: "lokus_widget_favorite_grade")
            let lat = defaults?.double(forKey: "lokus_widget_favorite_lat") ?? 0
            let lon = defaults?.double(forKey: "lokus_widget_favorite_lon") ?? 0
            return LokusEntry(
                date: Date(),
                regionName: favoriteName,
                district: district,
                housePrice: price,
                lokusScore: score,
                lokusGrade: grade,
                latitude: lat,
                longitude: lon,
                hasData: true,
                isFavorite: true
            )
        }

        let name = defaults?.string(forKey: "lokus_last_region_name") ?? ""
        let district = defaults?.string(forKey: "lokus_last_region_district") ?? ""
        let price = defaults?.double(forKey: "lokus_last_house_price") ?? 0
        let score: Int? = {
            guard defaults?.object(forKey: "lokus_last_lokus_score") != nil else { return nil }
            return defaults?.integer(forKey: "lokus_last_lokus_score")
        }()
        let grade = defaults?.string(forKey: "lokus_last_lokus_grade")
        let lat = defaults?.double(forKey: "lokus_last_lat") ?? 0
        let lon = defaults?.double(forKey: "lokus_last_lon") ?? 0
        let hasData = !name.isEmpty
        return LokusEntry(
            date: Date(),
            regionName: hasData ? name : "Lokus",
            district: district,
            housePrice: price,
            lokusScore: score,
            lokusGrade: grade,
            latitude: lat,
            longitude: lon,
            hasData: hasData,
            isFavorite: false
        )
    }
}

struct LokusWidgetView: View {
    var entry: LokusEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if family == .systemMedium {
                mediumLayout
            } else {
                smallLayout
            }
        }
        .padding()
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private var smallLayout: some View {
        VStack(alignment: .leading, spacing: 6) {
            widgetBrandHeader
            if entry.hasData {
                HStack(alignment: .firstTextBaseline) {
                    Text(entry.regionName)
                        .font(.headline)
                        .lineLimit(1)
                    if entry.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
                if !entry.district.isEmpty {
                    Text(entry.district)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if entry.housePrice > 0 {
                        Text("\(Int(entry.housePrice).formatted()) ₺/m²")
                            .font(.caption.bold())
                            .foregroundStyle(.orange)
                    }
                    if let score = entry.lokusScore {
                        Text("Skor \(score)\(entry.lokusGrade.map { " · \($0)" } ?? "")")
                            .font(.caption2.bold())
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                emptyStateText
            }
        }
    }

    private var mediumLayout: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                widgetBrandHeader
                if entry.hasData {
                    HStack(spacing: 4) {
                        Text(entry.regionName)
                            .font(.headline)
                            .lineLimit(1)
                        if entry.isFavorite {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                    }
                    if !entry.district.isEmpty {
                        Text(entry.district)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text("Haritada aç →")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.orange)
                } else {
                    emptyStateText
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if entry.hasData {
                Divider()
                VStack(alignment: .trailing, spacing: 8) {
                    if let score = entry.lokusScore {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("LOKUS SKORU")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text("\(score)/100\(entry.lokusGrade.map { " · \($0)" } ?? "")")
                                .font(.subheadline.bold())
                                .foregroundStyle(.primary)
                        }
                    }
                    if entry.housePrice > 0 {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("KONUT ORTALAMA")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text("\(Int(entry.housePrice).formatted()) ₺/m²")
                                .font(.subheadline.bold())
                                .foregroundStyle(.orange)
                        }
                    } else if entry.lokusScore == nil {
                        Text("Fiyat/skor için uygulamada yenileyin")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                    }
                }
                .frame(minWidth: 115, alignment: .trailing)
            }
        }
    }

    private var emptyStateText: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Favori veya son bölge yok")
                .font(.caption.bold())
            Text("Keşfet’te bir konum analiz edin veya favori ekleyin")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var widgetBrandHeader: some View {
        if let uiImage = UIImage(named: "LokusLogo", in: .main, compatibleWith: nil) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFit()
                .frame(height: 18)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.white.opacity(0.25), lineWidth: 0.5)
                )
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack {
                Image(systemName: "map.fill")
                    .foregroundStyle(.orange)
                Text("Lokus")
                    .font(.caption.bold())
                Spacer()
            }
        }
    }
}

struct LokusWidget: Widget {
    let kind = "LokusWidget"

    private func widgetDeepLink(for entry: LokusEntry) -> URL? {
        guard entry.hasData else { return URL(string: "lokus://kesfet") }
        guard entry.latitude != 0, entry.longitude != 0 else { return URL(string: "lokus://widget") }
        var components = URLComponents()
        components.scheme = "lokus"
        components.host = "kesfet"
        components.queryItems = [
            URLQueryItem(name: "lat", value: String(format: "%.5f", entry.latitude)),
            URLQueryItem(name: "lon", value: String(format: "%.5f", entry.longitude)),
        ]
        return components.url
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LokusProvider()) { entry in
            LokusWidgetView(entry: entry)
                .widgetURL(widgetDeepLink(for: entry))
        }
        .configurationDisplayName("Favori / Son Bölge")
        .description("Favori veya son baktığınız bölgenin m² fiyatı ve Lokus skorunu gösterir.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct LokusWidgetBundle: WidgetBundle {
    var body: some Widget {
        LokusWidget()
    }
}
