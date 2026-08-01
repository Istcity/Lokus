// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Tapu & Hukuk — emlak terimleri sözlüğü (tek açık tanım, arama, harf başlıkları).
struct TapuAssistantView: View {
    @State private var searchText = ""
    @State private var expandedTermID: String?

    private var sections: [(letter: String, terms: [RealEstateGlossaryTerm])] {
        RealEstateGlossary.sections(filteredBy: searchText)
    }

    var body: some View {
        List {
            Section {
                Text("Emlak, imar ve tapu terimlerinin kısa tanımları. Bilgilendirme amaçlıdır; hukuki tavsiye yerine geçmez.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if sections.isEmpty {
                Section {
                    ContentUnavailableView(
                        "Sonuç yok",
                        systemImage: "magnifyingglass",
                        description: Text("Farklı bir anahtar kelime deneyin.")
                    )
                }
            } else {
                ForEach(sections, id: \.letter) { section in
                    Section(section.letter) {
                        ForEach(section.terms) { term in
                            termRow(term)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Tapu & Hukuk")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Terim ara (ör. TAKS, ipotek)")
        .lokusAdBanner()
    }

    @ViewBuilder
    private func termRow(_ term: RealEstateGlossaryTerm) -> some View {
        let isExpanded = expandedTermID == term.id
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                expandedTermID = isExpanded ? nil : term.id
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(term.term)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                }
                if isExpanded {
                    Text(term.definition)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        TapuAssistantView()
    }
}
