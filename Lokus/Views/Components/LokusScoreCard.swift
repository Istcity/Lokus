// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

struct LokusScoreCard: View {
    let score: LokusScore
    @State private var selectedComponent: LokusScoreComponent?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label("Lokus Skoru", systemImage: "star.circle.fill")
                    .font(.subheadline.bold())
                Spacer()
                Text("\(score.total)/\(LokusScoreService.maxTotal)")
                    .font(.title.bold())
                    .foregroundStyle(Color(score.tint))
                Text("(\(score.grade))")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("Lokus skoru \(score.total) yüz üzerinden, not \(score.grade)")

            Text("100 üzerinden değerlendirme")
                .font(.caption2)
                .foregroundStyle(.tertiary)

            ForEach(score.components) { component in
                Button {
                    selectedComponent = component
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(component.title)
                                .font(.caption)
                                .foregroundStyle(.primary)
                            Text(component.note)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "info.circle")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        Text("\(component.score)/\(component.maxScore)")
                            .font(.caption2.bold())
                            .foregroundStyle(.primary)
                    }
                }
                .buttonStyle(.plain)

                ProgressView(value: Double(component.score), total: Double(component.maxScore))
                    .tint(Color(score.tint))
            }
        }
        .lokusGlassCard()
        .sheet(item: $selectedComponent) { component in
            LokusScoreComponentDetailSheet(component: component)
        }
    }
}
