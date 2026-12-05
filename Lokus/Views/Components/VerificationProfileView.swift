// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Profil → Veri Teyidi detay ekranı.
struct VerificationProfileView: View {
    var body: some View {
        List {
            Section {
                Text("Lokus; fiyat, iklim, fay, yerleşim, parsel/imar ve hava verilerini birden fazla kaynaktan karşılaştırarak teyit eder. Detay kartında özet skor; burada tam döküm gösterilir.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let label = AnalysisContextStore.lastLocationLabel {
                Section("Son incelenen konum") {
                    Text(label)
                        .font(.subheadline.bold())
                }
            }

            if let summary = AnalysisContextStore.lastVerification, !summary.metrics.isEmpty {
                Section("Konum teyit dökümü") {
                    if let last = summary.lastSyncAt {
                        LabeledContent("Son uzak güncelleme") {
                            Text(last.formatted(date: .abbreviated, time: .shortened))
                        }
                    }
                    if let version = summary.remoteDataVersion {
                        LabeledContent("Veri sürümü", value: version)
                    }

                    ForEach(summary.metrics, id: \.domain) { metric in
                        VStack(alignment: .leading, spacing: 6) {
                            VerifiedDataBadge(metric: metric)
                            Text(metric.displayValue)
                                .font(.caption)
                            if let note = metric.note {
                                Text(note)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            ForEach(metric.sources) { source in
                                HStack(spacing: 4) {
                                    Image(systemName: source.isOfficial ? "building.columns" : "cpu")
                                        .font(.caption2)
                                    Text("\(source.name): \(source.valueDescription)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            } else {
                Section {
                    Text("Haritada bir konum seçtiğinizde teyit dökümü burada görünür.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Teyit alanları") {
                ForEach(VerifiedDataDomain.allCases) { domain in
                    Label(domain.title, systemImage: "checkmark.shield")
                        .font(.footnote)
                }
            }

            if !AnalysisContextStore.lastDataSources.isEmpty {
                Section("Veri kaynakları (son konum)") {
                    ForEach(AnalysisContextStore.lastDataSources) { source in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(source.katman)
                                .font(.footnote.bold())
                            Text("\(source.kaynak) · \(source.guncellemeTarihi)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Veri Teyidi")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Gizlilik, izinler ve yasal bilgiler.
struct PrivacyLegalProfileView: View {
    var body: some View {
        List {
            Section("Gizlilik") {
                Text(LokusLegalRights.privacySummary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("Lokus konum verinizi yalnızca seçtiğiniz bölge analizi, hava durumu ve harita katmanları için kullanır. Konum verisi üçüncü taraflara satılmaz.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                LabeledContent("Konum", value: "Analiz sırasında")
                LabeledContent("Ağ", value: "Veri senkronu / TCMB / hava")
            }

            Section("İzinler") {
                Label("Konum (When In Use)", systemImage: "location.fill")
                    .font(.footnote)
                Text("Harita ve bölge analizi için gereklidir. Ayarlar → Lokus → Konum'dan yönetebilirsiniz.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Label("Arka plan yenileme", systemImage: "arrow.triangle.2.circlepath")
                    .font(.footnote)
                Text("Haftalık referans veri güncellemesi için kullanılır.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Fikri mülkiyet") {
                Text(LokusLegalRights.shortRightsLine)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(LokusLegalRights.methodologyNotice)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(LokusLegalRights.reportRedistributionClause)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Yasal haklar ve sorumluluk") {
                Text("Lokus bilgi amaçlıdır; resmi imar belgesi, ekspertiz raporu veya tapu kaydı yerine geçmez. Yatırım kararı öncesinde belediye, TKGM ve lisanslı ekspertiz kaynaklarına başvurun.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(AppConfiguration.geoAttributionText)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                NavigationLink {
                    TermsOfUseView()
                } label: {
                    Label("Kullanım Koşulları", systemImage: "doc.plaintext")
                }
                Link("TCMB EVDS Kullanım Koşulları", destination: URL(string: "https://evds3.tcmb.gov.tr")!)
                    .font(.footnote)
            }

            Section("Uygulama") {
                LabeledContent("Geliştirici", value: LokusLegalRights.publisherName)
                Text(LokusLegalRights.copyrightLine)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .navigationTitle("Gizlilik ve Yasal")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Çok kaynaklı veri teyit rozeti.
struct VerifiedDataBadge: View {
    let metric: VerifiedMetric
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: metric.isVerified ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(metric.isVerified ? Color("SuccessGreen") : Color("WarningAmber"))
                .font(compact ? .caption2 : .caption)
            if !compact {
                VStack(alignment: .leading, spacing: 2) {
                    Text(metric.domain.title)
                        .font(.caption.bold())
                    Text(metric.badgeText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(metric.badgeText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
