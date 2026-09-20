// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Kayıtlı bölgeler listesi — notlar; karşılaştırma Karşılaştır sekmesinde.
struct FavoritesView: View {
    @ObservedObject private var store = FavoritesStore.shared
    @State private var notes: [UUID: String] = [:]

    var body: some View {
        List {
            if store.favorites.isEmpty {
                ContentUnavailableView(
                    "Henüz favori yok",
                    systemImage: "star",
                    description: Text("Keşfet'te bir bölge seçip yıldızlayın veya Karşılaştır’a ekleyin.")
                )
            } else {
                if store.favorites.count >= 2 {
                    Section {
                        Button {
                            AppRouter.shared.openCompare()
                        } label: {
                            Label("Bölgeleri karşılaştır", systemImage: "arrow.left.arrow.right")
                        }
                        .accessibilityIdentifier("favorites.openCompare")
                    } footer: {
                        Text("En fazla 3 bölgeyi Karşılaştır sekmesinde yan yana inceleyin. Keşfet’ten de doğrudan eklenebilir.")
                    }
                }

                Section("Kayıtlı Bölgeler") {
                    ForEach(store.favorites) { favorite in
                        VStack(alignment: .leading, spacing: 8) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(favorite.name)
                                    .font(.headline)
                                Text("\(favorite.districtName), \(favorite.provinceName)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text("Konut: \(favorite.village.housePricePerM2.formatted()) ₺/m²")
                                    .font(.caption2)
                            }

                            TextField("Not ekle…", text: noteBinding(for: favorite.id), axis: .vertical)
                                .font(.caption)
                                .lineLimit(2...4)
                                .onChange(of: notes[favorite.id]) { _, newValue in
                                    RegionNoteStore.setNote(newValue ?? "", for: favorite.id)
                                }
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                store.remove(favorite)
                                notes.removeValue(forKey: favorite.id)
                            } label: {
                                Label("Sil", systemImage: "trash")
                            }
                            Button {
                                AppRouter.shared.openExplore(at: favorite.coordinate)
                            } label: {
                                Label("Haritada Aç", systemImage: "map")
                            }
                            .tint(Color("AccentOrange"))
                        }
                    }
                }
            }
        }
        .navigationTitle("Favoriler")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            store.load()
            loadNotes()
        }
        .lokusAdBanner()
    }

    private func loadNotes() {
        var map: [UUID: String] = [:]
        for favorite in store.favorites {
            let note = RegionNoteStore.note(for: favorite.id)
            if !note.isEmpty { map[favorite.id] = note }
        }
        notes = map
    }

    private func noteBinding(for id: UUID) -> Binding<String> {
        Binding(
            get: { notes[id] ?? "" },
            set: { notes[id] = $0 }
        )
    }
}
