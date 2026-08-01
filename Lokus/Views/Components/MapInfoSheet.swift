// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Harita bilgi kartı — varsayılan yarım ekran; üstte konum haritada görünür kalır.
enum MapInfoSheetDetents {
    static let peek = PresentationDetent.fraction(0.32)
    /// Yaklaşık yarım ekran — haritanın üst yarısı açık kalır.
    static let half = PresentationDetent.fraction(0.50)
    static let expanded = PresentationDetent.large

    /// Açık sheet’te kullanılacak detent’ler — peek’e düşüp “özet”e dönmeyi engeller.
    static var detail: Set<PresentationDetent> { [half, expanded] }
}

extension View {
    func mapInfoSheetStyle(detent: Binding<PresentationDetent>) -> some View {
        frame(maxWidth: .infinity)
            .presentationDetents(MapInfoSheetDetents.detail, selection: detent)
            .presentationDragIndicator(.visible)
            // Dikey kaydırma sheet içinde kalsın; yatay kayma / map pan kartı sürüklemesin.
            .presentationContentInteraction(.scrolls)
            // Analiz kartı açıkken harita pani kartı yatay kaydırmasın.
            .presentationBackgroundInteraction(.disabled)
            .interactiveDismissDisabled(false)
            .presentationCornerRadius(22)
    }
}

/// Kart kapalıyken seçili konumu tekrar açmak için mini çubuk.
struct MapInfoPeekBar: View {
    let title: String
    let subtitle: String?
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.up")
                        .font(.caption.bold())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.bold())
                            .lineLimit(1)
                        if let subtitle {
                            Text(subtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    Text("Detay")
                        .font(.caption.bold())
                        .foregroundStyle(Color("AccentOrange"))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .padding(10)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel("Seçimi kapat")
        }
        .padding(.horizontal, 12)
        .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
    }
}
