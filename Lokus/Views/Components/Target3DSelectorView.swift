// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Google Maps / Apple Maps standardında animasyonlu ve hassas konum pini (Dropped Pin).
/// Arsa/Tarla ve Konut moduna göre renk, ikon ve Ada/Parsel rozeti gösterir.
struct Target3DSelectorView: View {
    var title: String? = nil
    var isSelected: Bool = true
    var category: PropertyCategory = .land
    var accentColor: Color? = nil
    
    @State private var bounce = false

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
                .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
                .padding(.bottom, 3)
                .transition(.scale.combined(with: .opacity))
            }

            // 2. Apple / Google Maps Tarzı Dropped Pin Gövdesi
            ZStack {
                // Nabız Halka Efekti (Zeminde)
                Circle()
                    .stroke(resolvedColor.opacity(0.35), lineWidth: 2)
                    .frame(width: 38, height: 38)
                    .scaleEffect(bounce ? 1.2 : 0.8)
                    .opacity(bounce ? 0.2 : 0.8)
                
                // Pin Başlığı
                VStack(spacing: -1) {
                    Circle()
                        .fill(resolvedColor.gradient)
                        .frame(width: 30, height: 30)
                        .overlay(
                            Image(systemName: category == .land ? "leaf.fill" : "building.2.fill")
                                .font(.system(size: 13, weight: .black))
                                .foregroundStyle(.white)
                        )
                        .shadow(color: resolvedColor.opacity(0.55), radius: 6, y: 3)

                    // Pin Ucu
                    Image(systemName: "triangle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(resolvedColor)
                        .rotationEffect(.degrees(180))
                        .offset(y: -2)
                }
                .offset(y: bounce ? -3 : 0)
            }
            .frame(height: 38)
        }
        .onAppear {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                bounce = true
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
