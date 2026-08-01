// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Başlık + (i) bilgi butonu; tıklanınca kısa açıklama kartı açılır.
struct InfoTitle: View {
    let title: String
    let info: String
    var font: Font = .subheadline.bold()

    @State private var showInfo = false

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(font)
            Button {
                showInfo = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.subheadline)
                    .foregroundStyle(Color("AccentOrange"))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title) hakkında bilgi")
        }
        .sheet(isPresented: $showInfo) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 16) {
                    Text(title)
                        .font(.title3.bold())
                    Text(info)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer()
                }
                .padding()
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Tamam") { showInfo = false }
                    }
                }
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
    }
}
