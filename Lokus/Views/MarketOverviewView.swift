// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import SwiftUI

/// 81 il piyasa özeti — harita dokunuşu olmadan zengin içerik.
struct MarketOverviewView: View {
    var onSelectProvince: ((ProvinceIndex) -> Void)?
    var onSelectSample: ((CLLocationCoordinate2D) -> Void)?

    @State private var provinces: [ProvinceIndex] = []
    @State private var loadError: String?
    @State private var searchText = ""
    @ObservedObject private var tcmb = TCMBReferenceStore.shared

    private var filtered: [ProvinceIndex] {
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else { return provinces }
        let q = searchText.trimmingCharacters(in: .whitespaces)
        return provinces.filter { GeoUtils.namesMatch($0.name, q) || String($0.plateNumber).contains(q) }
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Türkiye genelinde \(provinces.count) il için konut m² referansı, ilçe sayısı ve bölgesel özet.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 16) {
                        statPill(value: "\(provinces.count)", label: "İl")
                        statPill(value: "\(totalDistricts)", label: "İlçe")
                        statPill(value: "\(DocumentType.allCases.count)", label: "Belge")
                        statPill(value: "\(RealEstateGlossary.allTerms.count)", label: "Terim")
                    }
                }
                .padding(.vertical, 4)

                NavigationLink {
                    MarketDecisionLabView(
                        provinces: provinces,
                        onSelectProvince: onSelectProvince
                    )
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Yatırım Karar Laboratuvarı", systemImage: "scope")
                            .font(.headline)
                            .foregroundStyle(Color("AccentOrange"))
                        Text("Bütçenizi 81 ilde karşılaştırın, üç ili yan yana inceleyin.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                .disabled(provinces.isEmpty)

                NavigationLink {
                    TapuAssistantView()
                } label: {
                    Label("Tapu & Hukuk Sözlüğü (\(RealEstateGlossary.allTerms.count) terim)", systemImage: "doc.text.magnifyingglass")
                }
            }

            Section("Örnek bölgeler") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(SampleLocationCatalog.featured) { sample in
                        Button {
                            onSelectSample?(sample.coordinate)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Label(sample.title, systemImage: sample.systemImage)
                                    .font(.caption.bold())
                                    .lineLimit(1)
                                Text(sample.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
                            .padding(10)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color("AccentOrange").opacity(0.2), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }

            if let loadError {
                Section {
                    Text(loadError)
                        .font(.footnote)
                        .foregroundStyle(Color("WarningAmber"))
                }
            }

            Section {
                InlineAdBanner()
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }

            Section("İller (konut m² referansı)") {
                ForEach(filtered) { province in
                    Button {
                        onSelectProvince?(province)
                    } label: {
                        provinceRow(province)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "İl ara (ör. İstanbul, 34)")
        .task {
            await loadProvinces()
            await tcmb.refreshAllProvinces()
        }
    }

    private var totalDistricts: Int {
        provinces.reduce(0) { $0 + $1.districts.count }
    }

    @ViewBuilder
    private func statPill(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.bold())
                .foregroundStyle(Color("AccentOrange"))
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color("AccentOrange").opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func provinceRow(_ province: ProvinceIndex) -> some View {
        let tcmbPrice = tcmb.price(forPlate: province.plateNumber)?.housePricePerM2
            ?? TCMBReferenceStore.resolvedPrice(forPlate: province.plateNumber, adminProvinceAvg: province.avgHousePrice)?.housePricePerM2
        let displayPrice = tcmbPrice ?? province.avgHousePrice

        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(String(format: "%02d", province.plateNumber))
                .font(.caption.monospacedDigit().bold())
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                Text(province.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("\(province.districts.count) ilçe")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(Int(displayPrice).formatted()) ₺/m²")
                    .font(.subheadline.bold())
                    .foregroundStyle(Color("AccentOrange"))
                if tcmbPrice != nil {
                    Text("TCMB")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func loadProvinces() async {
        do {
            let index = try AdministrativeDataStore.shared.loadIndex()
            provinces = index.provinces.sorted {
                $0.name.compare($1.name, locale: Locale(identifier: "tr_TR")) == .orderedAscending
            }
            loadError = nil
        } catch {
            loadError = "İl listesi yüklenemedi."
        }
    }
}

#Preview {
    NavigationStack {
        MarketOverviewView()
    }
}
