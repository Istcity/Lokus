// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Kusursuz milimetrik temas noktalı iğne ucu şekli.
struct PinNeedleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// Google Maps / Apple Maps standardında animasyonlu ve mikrometrik hassas konum pini (Dropped Pin).
/// İğne ucu ve zemin hedef halkası, haritaya dokunulan koordinata %100 sıfır kayma ile kilitlenir.
struct Target3DSelectorView: View {
    var title: String? = nil
    var isSelected: Bool = true
    var category: PropertyCategory = .land
    var accentColor: Color? = nil

    @State private var pulse = false
    @State private var headPop = false

    private var resolvedColor: Color {
        if let accentColor { return accentColor }
        return category.themeColor
    }

    var body: some View {
        VStack(spacing: 0) {
            // 1. Bilgi Balonu (Ada / Parsel veya Mahalle Başlığı)
            if let title, !title.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: category == .land ? "square.stack.3d.up.fill" : "house.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(resolvedColor)

                    Text(title)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(
                    Capsule()
                        .stroke(resolvedColor.opacity(0.45), lineWidth: 1.2)
                )
                .shadow(color: .black.opacity(0.20), radius: 6, y: 3)
                .padding(.bottom, 2)
                .transition(.scale.combined(with: .opacity))
            }

            // 2. Dropped Pin Gövdesi & İğne Ucu
            VStack(spacing: -1) {
                // Pin Başlığı
                Circle()
                    .fill(resolvedColor.gradient)
                    .frame(width: 32, height: 32)
                    .overlay(
                        Image(systemName: category == .land ? "leaf.fill" : "building.2.fill")
                            .font(.system(size: 14, weight: .black))
                            .foregroundStyle(.white)
                    )
                    .shadow(color: resolvedColor.opacity(0.55), radius: 6, y: 2)
                    .scaleEffect(headPop ? 1.0 : 0.85)

                // Kusursuz İğne Ucu (Aşağı sivrilen üçgen)
                PinNeedleShape()
                    .fill(resolvedColor)
                    .frame(width: 12, height: 11)
            }

            // 3. Zemindeki Mikrometrik Hedef Noktası & Nabız Halkası
            ZStack {
                // Nabız Halka Efekti (Zeminde odak alanı)
                Circle()
                    .stroke(resolvedColor.opacity(0.45), lineWidth: 1.5)
                    .frame(width: 22, height: 22)
                    .scaleEffect(pulse ? 1.3 : 0.8)
                    .opacity(pulse ? 0.0 : 0.9)

                // Kesin temas noktası (Ground Contact Dot)
                Circle()
                    .fill(Color.white)
                    .frame(width: 6, height: 6)
                    .overlay(
                        Circle().stroke(resolvedColor, lineWidth: 1.8)
                    )
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
            }
            .frame(width: 24, height: 10)
        }
        .onAppear {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                headPop = true
            }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: false)) {
                pulse = true
            }
        }
    }
}

#Preview {
    VStack(spacing: 30) {
        Target3DSelectorView(title: "Ada 104 / Parsel 12", category: .land)
        Target3DSelectorView(title: "Kadıköy / Moda", category: .residential)
    }
    .padding()
}
