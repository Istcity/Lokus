// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Veri senkron durumu ekranı.
struct DataSyncStatusView: View {
    @ObservedObject private var syncStatus = SyncStatusStore.shared
    @State private var isRefreshing = false

    var body: some View {
        List {
            Section("Durum") {
                if syncStatus.isSyncing {
                    HStack {
                        ProgressView()
                        Text("Veriler güncelleniyor…")
                    }
                } else if let last = syncStatus.lastSyncDate {
                    LabeledContent("Son güncelleme") {
                        Text(last.formatted(date: .abbreviated, time: .shortened))
                    }
                    if syncStatus.lastSyncFileCount > 0 {
                        LabeledContent("Güncellenen dosya", value: "\(syncStatus.lastSyncFileCount)")
                    }
                } else {
                    Text("Henüz uzaktan güncelleme yapılmadı. Bundle verisi kullanılıyor.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let version = VerifiedDataStore.shared.manifestVersion {
                    LabeledContent("Manifest sürümü", value: version)
                }
            }

            if !syncStatus.lastErrors.isEmpty {
                Section("Son hatalar") {
                    ForEach(syncStatus.lastErrors, id: \.self) { error in
                        Label(error, systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(Color("DangerRed"))
                    }
                }
            }

            Section {
                Button {
                    refresh()
                } label: {
                    Label("Şimdi Güncelle", systemImage: "arrow.clockwise")
                }
                .disabled(isRefreshing || syncStatus.isSyncing)
            }

            Section("Kaynaklar") {
                Text("Haftalık GitHub/CDN senkron: fay hatları, iklim, fiyat çapaları, idari indeks.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(AppConfiguration.geoAttributionText)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .navigationTitle("Veri Senkronu")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func refresh() {
        isRefreshing = true
        Task {
            _ = await RemoteDataSyncService.shared.sync(force: true)
            isRefreshing = false
        }
    }
}

/// Üst banner — senkron sonucu veya hata.
struct SyncStatusBanner: View {
    @ObservedObject private var syncStatus = SyncStatusStore.shared

    var body: some View {
        if let message = syncStatus.bannerMessage {
            HStack(spacing: 8) {
                Image(systemName: syncStatus.bannerIsError ? "exclamationmark.triangle.fill" : "arrow.triangle.2.circlepath")
                    .foregroundStyle(syncStatus.bannerIsError ? Color("DangerRed") : Color("SuccessGreen"))
                Text(message)
                    .font(.caption)
                    .lineLimit(2)
                Spacer(minLength: 4)
                Button {
                    syncStatus.dismissBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2.bold())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .transition(.move(edge: .top).combined(with: .opacity))
            .allowsHitTesting(true)
        }
    }
}
