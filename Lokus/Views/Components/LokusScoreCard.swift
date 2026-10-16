// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

struct LokusScoreCard: View {
    let score: LokusScore
    @State private var selectedComponent: LokusScoreComponent?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Başlık & Kurumsal Derecelendirme Rozeti
            HStack(alignment: .center) {
                Label("Lokus Değerleme Endeksi", systemImage: "chart.line.uptrend.xyaxis.circle.fill")
                    .font(.subheadline.bold())
                    .foregroundStyle(.primary)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 11))
                    Text(score.shortGrade)
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 3.5)
                .background(Color(score.tint).opacity(0.18), in: Capsule())
                .overlay(Capsule().stroke(Color(score.tint).opacity(0.4), lineWidth: 1))
                .foregroundStyle(Color(score.tint))
            }
            .accessibilityLabel("Lokus skoru \(score.total) yüz üzerinden, derecelendirme notu \(score.grade)")

            // Toplam Skor & Durum Açıklaması
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(score.total)")
                            .font(.system(size: 36, weight: .black, design: .rounded))
                            .foregroundStyle(Color(score.tint))
                        Text("/ 100")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Text(score.statusDescription)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            Divider()
                .opacity(0.5)

            // 5 Sütunlu Bileşen Dağılımı
            VStack(spacing: 11) {
                ForEach(score.components) { component in
                    Button {
                        let haptic = UIImpactFeedbackGenerator(style: .light)
                        haptic.prepare()
                        haptic.impactOccurred()
                        selectedComponent = component
                    } label: {
                        VStack(spacing: 5) {
                            HStack {
                                Text(component.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text(component.note)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                Image(systemName: "info.circle")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                Text("\(component.score)/\(component.maxScore)")
                                    .font(.caption.bold())
                                    .foregroundStyle(.primary)
                            }

                            ProgressView(value: Double(component.score), total: Double(component.maxScore))
                                .tint(Color(score.tint))
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .lokusGlassCard()
        .sheet(item: $selectedComponent) { component in
            LokusScoreComponentDetailSheet(component: component)
        }
    }
}
