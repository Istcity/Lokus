// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT
// WARRANTY OF ANY KIND.

import SwiftUI

/// Açılış yasal uyarı ekranı.
struct DisclaimerView: View {
    @AppStorage("disclaimerAccepted") private var accepted = false
    @State private var acceptedTerms = false
    @State private var showTerms = false

    var body: some View {
        if !accepted {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 20) {
                        LokusBrandView(style: .hero)

                        Text("Önemli Uyarı")
                            .font(.title2.bold())
                            .accessibilityIdentifier("disclaimer.title")

                        Text("Lokus tarafından sunulan veriler bölgesel tahminlere ve geçmiş endekslere dayanmaktadır. Resmi imar durumu yerine geçmez. Yatırım kararı vermeden önce ilgili belediyelerden resmi imar durumu (çap) belgesi talep edilmelidir. Lokus, yatırım kararlarının sonuçlarından sorumlu tutulamaz.")
                            .font(.body)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)

                        Text(LegalPriceAttribution.disclaimerPriceParagraph)
                            .font(.footnote)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)

                        Text(LokusLegalRights.shortRightsLine)
                            .font(.caption)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)

                        Button {
                            showTerms = true
                        } label: {
                            Label("Kullanım Koşulları’nı oku", systemImage: "doc.plaintext")
                                .font(.subheadline.weight(.semibold))
                        }
                        .accessibilityIdentifier("disclaimer.terms")

                        Toggle(isOn: $acceptedTerms) {
                            Text(LokusLegalRights.termsSummary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .tint(Color("AccentOrange"))
                        .accessibilityIdentifier("disclaimer.toggle")

                        Text(LokusLegalRights.copyrightLine)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(30)
                }

                Button("Anladım, Devam Et") {
                    accepted = true
                }
                .buttonStyle(.borderedProminent)
                .tint(Color("AccentOrange"))
                .disabled(!acceptedTerms)
                .accessibilityIdentifier("disclaimer.continue")
                .padding(.horizontal, 30)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
                .background(.bar)
            }
            .sheet(isPresented: $showTerms) {
                NavigationStack {
                    TermsOfUseView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Kapat") { showTerms = false }
                                    .accessibilityIdentifier("disclaimer.terms.close")
                            }
                        }
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        DisclaimerView()
    }
}
