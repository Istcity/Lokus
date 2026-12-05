// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Lokus skor bileşenlerini basit radar/poligon olarak gösterir.
struct CompareScoreRadarView: View {
    let scores: [(name: String, total: Int, components: [LokusScoreComponent])]
    private let colors: [Color] = [
        Color("AccentOrange"),
        Color("SuccessGreen"),
        Color.blue
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Lokus Skoru karşılaştırması")
                .font(.subheadline.bold())

            GeometryReader { geo in
                let size = min(geo.size.width, geo.size.height)
                ZStack {
                    radarGrid(size: size)
                    ForEach(Array(scores.enumerated()), id: \.offset) { index, item in
                        radarPolygon(for: item.components, color: colors[index % colors.count], size: size)
                            .opacity(0.35)
                        radarPolygon(for: item.components, color: colors[index % colors.count], size: size, fill: false)
                    }
                }
                .frame(width: size, height: size)
                .frame(maxWidth: .infinity)
            }
            .frame(height: 180)

            ForEach(Array(scores.enumerated()), id: \.offset) { index, item in
                HStack(spacing: 8) {
                    Circle()
                        .fill(colors[index % colors.count])
                        .frame(width: 8, height: 8)
                    Text(item.name)
                        .font(.caption)
                    Spacer()
                    Text("\(item.total)/\(LokusScoreService.maxTotal)")
                        .font(.caption.bold())
                        .foregroundStyle(Color(item.total >= 75 ? "SuccessGreen" : item.total >= 50 ? "WarningAmber" : "DangerRed"))
                }
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }

    private func radarGrid(size: CGFloat) -> some View {
        let components = scores.first?.components ?? []
        let axes = max(components.count, 3)
        return ZStack {
            ForEach(1...3, id: \.self) { ring in
                PolygonShape(sides: axes, scale: CGFloat(ring) / 3.0)
                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                    .frame(width: size, height: size)
            }
            ForEach(0..<axes, id: \.self) { i in
                Path { path in
                    let center = CGPoint(x: size / 2, y: size / 2)
                    path.move(to: center)
                    path.addLine(to: point(index: i, count: axes, scale: 1, size: size))
                }
                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
            }
            ForEach(0..<components.count, id: \.self) { i in
                let labelPos = point(index: i, count: axes, scale: 1.14, size: size)
                Text(shortAxisTitle(components[i].title))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .position(labelPos)
            }
        }
        .frame(width: size, height: size)
    }

    private func shortAxisTitle(_ full: String) -> String {
        let firstWord = full.split(separator: " ").first.map(String.init) ?? full
        return firstWord.count > 11 ? String(firstWord.prefix(10)) + "…" : firstWord
    }

    private func radarPolygon(
        for components: [LokusScoreComponent],
        color: Color,
        size: CGFloat,
        fill: Bool = true
    ) -> some View {
        let count = max(components.count, 3)
        let shape = RadarPolygon(components: components, count: count)
        return Group {
            if fill {
                shape.fill(color)
            } else {
                shape.stroke(color, lineWidth: 2)
            }
        }
        .frame(width: size, height: size)
    }

    private func point(index: Int, count: Int, scale: CGFloat, size: CGFloat) -> CGPoint {
        let angle = (Double(index) / Double(count)) * 2 * Double.pi - Double.pi / 2
        let radius = (size / 2) * 0.85 * scale
        return CGPoint(
            x: size / 2 + CGFloat(cos(angle)) * radius,
            y: size / 2 + CGFloat(sin(angle)) * radius
        )
    }
}

private struct RadarPolygon: Shape {
    let components: [LokusScoreComponent]
    let count: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let size = min(rect.width, rect.height)
        for i in 0..<count {
            let ratio: CGFloat
            if i < components.count {
                ratio = CGFloat(components[i].score) / CGFloat(max(components[i].maxScore, 1))
            } else {
                ratio = 0
            }
            let angle = (Double(i) / Double(count)) * 2 * Double.pi - Double.pi / 2
            let radius = (size / 2) * 0.85 * ratio
            let point = CGPoint(
                x: rect.midX + CGFloat(cos(angle)) * radius,
                y: rect.midY + CGFloat(sin(angle)) * radius
            )
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

private struct PolygonShape: Shape {
    let sides: Int
    let scale: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let count = max(sides, 3)
        for i in 0..<count {
            let angle = (Double(i) / Double(count)) * 2 * Double.pi - Double.pi / 2
            let radius = min(rect.width, rect.height) / 2 * 0.85 * scale
            let point = CGPoint(
                x: rect.midX + CGFloat(cos(angle)) * radius,
                y: rect.midY + CGFloat(sin(angle)) * radius
            )
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// Yatırımcı dilinde kısa risk/değer özeti.
struct CompareInvestorSummaryView: View {
    let metrics: [(name: String, score: Int, grade: String, house: Double, yield: Double, isBest: Bool)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Yatırımcı özeti")
                .font(.subheadline.bold())

            ForEach(Array(metrics.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(item.name)
                            .font(.caption.bold())
                        if item.isBest {
                            Text("Öne çıkan")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color("SuccessGreen").opacity(0.2), in: Capsule())
                                .foregroundStyle(Color("SuccessGreen"))
                        }
                    }
                    Text(riskBullet(for: item))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(valueBullet(for: item))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }

    private func riskBullet(for item: (name: String, score: Int, grade: String, house: Double, yield: Double, isBest: Bool)) -> String {
        let risk: String
        if item.score >= 75 { risk = "Risk profili görece rahat (skor \(item.score), \(item.grade))" }
        else if item.score >= 50 { risk = "Orta risk — skor \(item.score) (\(item.grade)); imar/fay doğrulayın" }
        else { risk = "Yüksek belirsizlik — skor \(item.score) (\(item.grade)); ekspertiz şart" }
        return "• Risk: \(risk)"
    }

    private func valueBullet(for item: (name: String, score: Int, grade: String, house: Double, yield: Double, isBest: Bool)) -> String {
        let yieldText = String(format: "%.1f%%", item.yield)
        return "• Değer: \(Int(item.house).formatted()) ₺/m² · kira \(yieldText)"
    }
}
