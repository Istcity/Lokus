// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// "Bu da olsa güzel olur" bölüm sarmalayıcısı — isteğe bağlı özellik kartları için.
struct NiceToHaveSection<Content: View>: View {
    var title: String = "Bu da olsa güzel olur"
    var subtitle: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.bold())
                    .foregroundStyle(Color("PrimaryNavy"))
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            content
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NiceToHaveSection(subtitle: "Deneme alt başlık") {
        Text("Kart içeriği")
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
    .padding()
}
