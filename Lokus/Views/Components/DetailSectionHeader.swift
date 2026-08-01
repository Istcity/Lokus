// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Keşfet detay sheet ana bölüm başlığı — alt başlıktan belirgin ayrılır.
struct DetailSectionHeader: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color("AccentOrange"))
                .frame(width: 28, height: 28)
                .background(Color("AccentOrange").opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(Color("AccentOrange"))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .accessibilityAddTraits(.isHeader)
    }
}
