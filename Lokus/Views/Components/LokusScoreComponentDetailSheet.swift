// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

struct LokusScoreComponentDetailSheet: View {
    let component: LokusScoreComponent
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("\(component.score)/\(component.maxScore)")
                            .font(.title.bold())
                            .foregroundStyle(Color("PrimaryNavy"))
                        Spacer()
                        Text(component.note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text(component.explanation)
                        .font(.body)
                        .foregroundStyle(.secondary)

                    Text("Lokus Skoru 100 üzerinden hesaplanır; bileşenler toplanarak toplam puan elde edilir.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding()
            }
            .navigationTitle(component.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tamam") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
