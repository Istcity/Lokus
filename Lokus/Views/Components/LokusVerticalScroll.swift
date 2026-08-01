// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Dikey scroll içinde yatay kaymayı / sağa-sola zıplamayı engeller.
struct LokusVerticalScroll<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        GeometryReader { geo in
            ScrollView(.vertical, showsIndicators: true) {
                content()
                    .frame(width: geo.size.width, alignment: .leading)
            }
            .scrollIndicators(.visible)
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
