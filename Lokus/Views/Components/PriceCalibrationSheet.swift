// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// İlçe bazlı kullanıcı fiyat kalibrasyonu (±20%).
struct PriceCalibrationSheet: View {
    @ObservedObject private var store = UserPriceCalibrationStore.shared
    @State private var selectedProvince: ProvinceIndex?
    @State private var selectedDistrict: DistrictIndex?
    @State private var multiplier: Double = 1.0
    @State private var showPicker = false

    var body: some View {
        Form {
            Section {
                Button {
                    showPicker = true
                } label: {
                    HStack {
                        Text("İlçe")
                        Spacer()
                        if let district = selectedDistrict, let province = selectedProvince {
                            Text("\(district.name), \(province.name)")
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Seçin")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            if selectedDistrict != nil {
                Section("Kalibrasyon") {
                    Slider(value: $multiplier, in: 0.80...1.20, step: 0.01)
                    Text("Çarpan: \(multiplier, format: .percent.precision(.fractionLength(0)))")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button("Kaydet") {
                        guard let id = selectedDistrict?.apiId else { return }
                        store.setMultiplier(multiplier, forDistrictId: id)
                    }

                    Button("Sıfırla", role: .destructive) {
                        guard let id = selectedDistrict?.apiId else { return }
                        store.reset(forDistrictId: id)
                        multiplier = 1.0
                    }
                }

                Section {
                    Text(LegalPriceAttribution.userCalibrationHint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Kalibrasyon yalnızca cihazınızda saklanır. Resmi ekspertiz yerine geçmez.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Fiyat Kalibrasyonu")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPicker) {
            DistrictPickerSheet { province, district in
                selectedProvince = province
                selectedDistrict = district
                multiplier = store.multiplier(forDistrictId: district.apiId)
            }
        }
        .lokusSuppressAdBanner()
    }
}
