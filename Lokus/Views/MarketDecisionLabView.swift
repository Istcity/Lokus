// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Charts
import SwiftUI

/// Bütçe ve hedef alana göre illeri karşılaştıran ücretsiz karar aracı.
struct MarketDecisionLabView: View {
    let provinces: [ProvinceIndex]
    var onSelectProvince: ((ProvinceIndex) -> Void)?

    @State private var budget: Double = 5_000_000
    @State private var desiredArea: Double = 100
    @State private var firstPlate = 34
    @State private var secondPlate = 6
    @State private var thirdPlate = 35

    private struct ProvinceScenario: Identifiable {
        let province: ProvinceIndex
        let pricePerM2: Double
        let estimatedCost: Double
        let affordableArea: Double
        let budgetLimit: Double

        var id: Int { province.plateNumber }
        var difference: Double { budgetLimit - estimatedCost }
        var isWithinBudget: Bool { difference >= 0 }
    }

    private var scenarios: [ProvinceScenario] {
        provinces.map(scenario(for:))
    }

    private var selectedScenarios: [ProvinceScenario] {
        [firstPlate, secondPlate, thirdPlate]
            .reduce(into: [Int]()) { plates, plate in
                if !plates.contains(plate) { plates.append(plate) }
            }
            .compactMap { plate in scenarios.first { $0.id == plate } }
    }

    private var closestMatches: [ProvinceScenario] {
        scenarios
            .filter(\.isWithinBudget)
            .sorted {
                abs($0.difference) < abs($1.difference)
            }
            .prefix(8)
            .map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                introCard
                scenarioInputs
                comparisonSection
                matchesSection
                methodologyNote
            }
            .padding()
        }
        .navigationTitle("Yatırım Karar Laboratuvarı")
        .navigationBarTitleDisplayMode(.inline)
        .lokusAdBanner()
        .onAppear(perform: applyAvailableDefaults)
    }

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Bütçeniz nerede ne kadar alan alıyor?", systemImage: "scope")
                .font(.headline)
                .foregroundStyle(Color("AccentOrange"))
            Text("Bütçe ve hedef alanı değiştirin; 81 ili aynı anda sıralayın, üç ili karşılaştırın ve seçtiğiniz ili haritada ayrıntılı analiz edin.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color("AccentOrange").opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
    }

    private var scenarioInputs: some View {
        VStack(alignment: .leading, spacing: 16) {
            DetailSectionHeader(title: "Senaryo", icon: "slider.horizontal.3")

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Toplam bütçe")
                    Spacer()
                    Text("\(Int(budget).formatted()) ₺")
                        .font(.headline)
                        .foregroundStyle(Color("AccentOrange"))
                }
                Slider(value: $budget, in: 500_000...30_000_000, step: 250_000)
                    .tint(Color("AccentOrange"))
                HStack {
                    ForEach([2_000_000, 5_000_000, 10_000_000, 20_000_000], id: \.self) { value in
                        Button("\(value / 1_000_000) Mn") { budget = Double(value) }
                            .font(.caption2)
                            .buttonStyle(.bordered)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Hedef konut alanı")
                    Spacer()
                    Text("\(Int(desiredArea)) m²")
                        .font(.headline)
                }
                Slider(value: $desiredArea, in: 40...250, step: 5)
                    .tint(Color("AccentOrange"))
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var comparisonSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            DetailSectionHeader(title: "3 İl Karşılaştır", icon: "chart.bar.xaxis")

            ViewThatFits(in: .horizontal) {
                HStack {
                    provincePicker("1. İl", selection: $firstPlate)
                    provincePicker("2. İl", selection: $secondPlate)
                    provincePicker("3. İl", selection: $thirdPlate)
                }
                VStack {
                    provincePicker("1. İl", selection: $firstPlate)
                    provincePicker("2. İl", selection: $secondPlate)
                    provincePicker("3. İl", selection: $thirdPlate)
                }
            }

            Chart(selectedScenarios) { item in
                BarMark(
                    x: .value("İl", item.province.name),
                    y: .value("Tahmini bedel", item.estimatedCost)
                )
                .foregroundStyle(item.isWithinBudget ? Color("SuccessGreen") : Color("AccentOrange"))
                .annotation(position: .top) {
                    Text("\(Int(item.estimatedCost / 1_000).formatted()) B")
                        .font(.caption2)
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text("\(Int(amount / 1_000_000)) Mn ₺")
                        }
                    }
                }
            }
            .frame(height: 220)

            ForEach(selectedScenarios) { item in
                scenarioRow(item)
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var matchesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            DetailSectionHeader(title: "Bütçeye En Yakın İller", icon: "checkmark.seal.fill")

            if closestMatches.isEmpty {
                ContentUnavailableView(
                    "Bütçeye uygun il bulunamadı",
                    systemImage: "turkishlirasign.circle",
                    description: Text("Bütçeyi artırın veya hedef alanı azaltın.")
                )
            } else {
                ForEach(closestMatches) { item in
                    Button {
                        onSelectProvince?(item.province)
                    } label: {
                        HStack(spacing: 12) {
                            Text(String(format: "%02d", item.province.plateNumber))
                                .font(.caption.monospacedDigit().bold())
                                .foregroundStyle(.secondary)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.province.name)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.primary)
                                Text("\(Int(item.pricePerM2).formatted()) ₺/m² · bütçeyle \(Int(item.affordableArea)) m²")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(Int(item.estimatedCost).formatted()) ₺")
                                    .font(.caption.bold())
                                    .foregroundStyle(Color("SuccessGreen"))
                                Text("Haritada aç")
                                    .font(.caption2)
                                    .foregroundStyle(Color("AccentOrange"))
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    if item.id != closestMatches.last?.id { Divider() }
                }
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var methodologyNote: some View {
        Label(
            "Hesaplama TCMB ve Lokus il referans fiyatlarına dayanır. Tapu masrafı, kredi ve taşınmazın özel nitelikleri dahil değildir.",
            systemImage: "info.circle"
        )
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func provincePicker(_ title: String, selection: Binding<Int>) -> some View {
        Picker(title, selection: selection) {
            ForEach(provinces.sorted { $0.name < $1.name }) { province in
                Text(province.name).tag(province.plateNumber)
            }
        }
        .pickerStyle(.menu)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
    }

    private func scenarioRow(_ item: ProvinceScenario) -> some View {
        Button {
            onSelectProvince?(item.province)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.province.name)
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                    Text("Bütçeyle alınabilir: \(Int(item.affordableArea)) m²")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text(item.isWithinBudget ? "Bütçe içinde" : "Bütçe üstü")
                        .font(.caption.bold())
                        .foregroundStyle(item.isWithinBudget ? Color("SuccessGreen") : Color("DangerRed"))
                    Text("\(Int(abs(item.difference)).formatted()) ₺ \(item.isWithinBudget ? "kalır" : "eksik")")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private func scenario(for province: ProvinceIndex) -> ProvinceScenario {
        let reference = TCMBReferenceStore.resolvedPrice(
            forPlate: province.plateNumber,
            adminProvinceAvg: province.avgHousePrice
        )?.housePricePerM2 ?? province.avgHousePrice
        return ProvinceScenario(
            province: province,
            pricePerM2: reference,
            estimatedCost: reference * desiredArea,
            affordableArea: budget / max(reference, 1),
            budgetLimit: budget
        )
    }

    private func applyAvailableDefaults() {
        guard !provinces.isEmpty else { return }
        let plates = Set(provinces.map(\.plateNumber))
        if !plates.contains(firstPlate) { firstPlate = provinces[0].plateNumber }
        if !plates.contains(secondPlate) { secondPlate = provinces[min(1, provinces.count - 1)].plateNumber }
        if !plates.contains(thirdPlate) { thirdPlate = provinces[min(2, provinces.count - 1)].plateNumber }
    }
}
