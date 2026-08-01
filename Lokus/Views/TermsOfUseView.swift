// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Kullanım koşulları / fikri mülkiyet ekranı.
struct TermsOfUseView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(LokusLegalRights.copyrightLine)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)

                Text(LokusLegalRights.termsOfUseFull)
                    .font(.footnote)
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)

                Divider()

                Text(LokusLegalRights.methodologyNotice)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(LokusLegalRights.reportRedistributionClause)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .navigationTitle("Kullanım Koşulları")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        TermsOfUseView()
    }
}
