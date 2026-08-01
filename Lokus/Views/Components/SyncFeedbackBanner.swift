// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Veri senkronizasyonu geri bildirim banner'ı.
struct SyncFeedbackBanner: View {
    let message: String
    var isSuccess: Bool = true

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isSuccess ? "arrow.triangle.2.circlepath.circle.fill" : "exclamationmark.triangle.fill")
            Text(message)
                .font(.caption.bold())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            (isSuccess ? Color("SuccessGreen") : Color("WarningAmber")).opacity(0.92),
            in: Capsule()
        )
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
    }
}
