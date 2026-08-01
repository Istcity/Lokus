// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Yakın çevre POI listesi — hastane/okul statik indeks + MapKit diğer hizmetler.
struct POIListView: View {
    let pois: GeoPOIData
    var usesStaticHealthEducation: Bool = PublicFacilityReferenceStore.isLoaded

    @State private var radiusM = 2000

    private let radiusOptions = [500, 1000, 2000, 5000, 10000]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if usesStaticHealthEducation {
                Text("Hastane ve okullar Türkiye statik indeksinden; market, park ve durak MapKit ile.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Picker("Yarıçap", selection: $radiusM) {
                ForEach(radiusOptions, id: \.self) { r in
                    Text(r >= 1000 ? "\(r / 1000) km" : "\(r) m").tag(r)
                }
            }
            .pickerStyle(.segmented)

            poiSection("Okullar", items: filtered(pois.okullar))
            poiSection("Hastaneler", items: filtered(pois.hastaneler))
            poiSection("Marketler", items: filtered(pois.marketler))
            poiSection("Parklar", items: filtered(pois.parklar))
            poiSection("Duraklar", items: filtered(pois.duraklar))

            if filtered(pois.okullar).isEmpty && filtered(pois.hastaneler).isEmpty
                && filtered(pois.marketler).isEmpty && filtered(pois.parklar).isEmpty
                && filtered(pois.duraklar).isEmpty {
                Text("Seçili yarıçapta kayıt yok — yarıçapı artırın.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func filtered(_ items: [GeoPOIItem]) -> [GeoPOIItem] {
        items.filter { $0.distanceM <= radiusM }.sorted { $0.distanceM < $1.distanceM }
    }

    @ViewBuilder
    private func poiSection(_ title: String, items: [GeoPOIItem]) -> some View {
        if !items.isEmpty {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            ForEach(items.prefix(6)) { item in
                HStack {
                    Text(item.name)
                        .font(.footnote)
                        .lineLimit(2)
                    Spacer()
                    Text(formatDistance(item.distanceM))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func formatDistance(_ meters: Int) -> String {
        if meters >= 1000 {
            let km = Double(meters) / 1000.0
            return km < 10 ? String(format: "%.1f km", km) : String(format: "%.0f km", km)
        }
        return "\(meters) m"
    }
}
