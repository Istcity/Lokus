// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// En fazla 3 bölgeyi seçip yan yana karşılaştırır (Keşfet veya Favoriler’den).
struct CompareHubView: View {
    @ObservedObject private var compareStore = CompareSelectionStore.shared
    @ObservedObject private var favorites = FavoritesStore.shared
    @State private var showCompare = false
    @State private var toast: String?

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text("En fazla \(CompareSelectionStore.maxCount) bölge")
                        .font(.subheadline.weight(.semibold))
                    Text("Keşfet’ten “Karşılaştırmaya ekle” veya aşağıdaki favorilerden seçin. Skor, fiyat ve imar yan yana.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    selectionPills
                }
                .padding(.vertical, 4)
                .listRowBackground(Color.clear)
            }

            if compareStore.slots.isEmpty && favorites.favorites.isEmpty {
                Section {
                    ContentUnavailableView(
                        "Karşılaştırılacak bölge yok",
                        systemImage: "arrow.left.arrow.right",
                        description: Text("Keşfet’te bir bölge açıp “Karşılaştırmaya ekle” deyin veya favorilere kaydedin.")
                    )
                    Button {
                        AppRouter.shared.selectedTab = .explore
                    } label: {
                        Label("Keşfet’e git", systemImage: "map.fill")
                    }
                    .accessibilityIdentifier("compare.goExplore")
                }
            } else {
                if !favorites.favorites.isEmpty {
                    Section("Favorilerden ekle") {
                        ForEach(favorites.favorites) { favorite in
                            Button {
                                if compareStore.isFull
                                    && !compareStore.contains(id: favorite.id)
                                    && !compareStore.contains(name: favorite.name, district: favorite.districtName) {
                                    toast = "En fazla \(CompareSelectionStore.maxCount) bölge"
                                    return
                                }
                                compareStore.toggleFavorite(favorite)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: compareStore.contains(id: favorite.id)
                                          || compareStore.contains(name: favorite.name, district: favorite.districtName)
                                          ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(Color("AccentOrange"))
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(favorite.name).font(.headline).foregroundStyle(.primary)
                                        Text("\(favorite.districtName), \(favorite.provinceName)")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !compareStore.slots.isEmpty {
                    Section("Seçilenler") {
                        ForEach(compareStore.slots) { slot in
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(slot.name).font(.headline)
                                    Text("\(slot.districtName), \(slot.provinceName)")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    compareStore.remove(slot.id)
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Kaldır")
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Karşılaştır")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if compareStore.canCompare {
                Button {
                    showCompare = true
                } label: {
                    Label(
                        "Karşılaştır (\(compareStore.count)/\(CompareSelectionStore.maxCount))",
                        systemImage: "arrow.left.arrow.right"
                    )
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color("AccentOrange"))
                .accessibilityIdentifier("compare.start")
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.bar)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    AppRouter.shared.showFavorites = true
                } label: {
                    Label("Favoriler", systemImage: "star.fill")
                }
                .accessibilityLabel("Favori bölgeleri aç")
            }
        }
        .overlay(alignment: .top) {
            if let toast {
                Text(toast)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.top, 8)
                    .transition(.opacity)
            }
        }
        .task(id: toast) {
            guard toast != nil else { return }
            try? await Task.sleep(for: .seconds(1.4))
            guard !Task.isCancelled else { return }
            withAnimation { self.toast = nil }
        }
        .sheet(isPresented: $showCompare) {
            CompareRegionsView(locations: compareStore.slots)
        }
        .onAppear {
            favorites.load()
        }
        .lokusAdBanner()
    }

    private var selectionPills: some View {
        HStack(spacing: 8) {
            ForEach(0..<CompareSelectionStore.maxCount, id: \.self) { index in
                let location = compareStore.slots.indices.contains(index) ? compareStore.slots[index] : nil
                Group {
                    if let location {
                        Text(location.name)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color("AccentOrange").opacity(0.15), in: Capsule())
                            .foregroundStyle(Color("AccentOrange"))
                    } else {
                        Text("\(index + 1). bölge")
                            .font(.caption)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color("TextSecondary").opacity(0.12), in: Capsule())
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

#Preview {
    NavigationStack {
        CompareHubView()
    }
}
