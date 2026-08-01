// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import SwiftUI
import UIKit

/// Yasal piyasa karşılaştırması — deep link ile kullanıcıyı ilan aramasına yönlendirir (scraping yok).
struct MarketplaceCompareCard: View {
    let coordinate: CLLocationCoordinate2D
    var settlement: ResolvedSettlement?
    var priceEstimate: PriceEstimate?

    @ObservedObject private var queryLog = OfficialQueryLogStore.shared
    @State private var safariURL: URL?
    @State private var showSafari = false
    @State private var toastMessage: String?

    private var provinceName: String { settlement?.provinceName ?? "Türkiye" }
    private var districtName: String { settlement?.districtName ?? "—" }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Güncel Piyasa Fiyatını Doğrula", systemImage: "checkmark.seal")
                .font(.subheadline.bold())

            if let priceEstimate {
                Text("Lokus resmi kaynak tahmini: \(Int(priceEstimate.housePricePerM2).formatted()) ₺/m² — aşağıdaki sitelerde aynı bölgedeki güncel ilanları kendiniz karşılaştırın.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Seçili konum için güncel satılık/kiralık ilanları harici emlak sitelerinde arayın.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            portalSection(title: "Sahibinden", tint: .orange) {
                marketplaceButton(title: "Satılık konut", icon: "building.2.fill", portal: .sahibinden) {
                    open(MarketplaceQueryLinks.sahibindenSaleApartment(
                        provinceName: provinceName,
                        districtName: districtName,
                        priceEstimate: priceEstimate,
                        settlementName: settlement?.settlementName,
                        coordinate: coordinate
                    ), kind: .marketplaceSale)
                }
                marketplaceButton(title: "Satılık arsa", icon: "square.dashed", portal: .sahibinden) {
                    open(MarketplaceQueryLinks.sahibindenSaleLand(
                        provinceName: provinceName,
                        districtName: districtName,
                        priceEstimate: priceEstimate,
                        settlementName: settlement?.settlementName,
                        coordinate: coordinate
                    ), kind: .marketplaceLand)
                }
                marketplaceButton(title: "Kiralık konut", icon: "key.fill", portal: .sahibinden) {
                    open(MarketplaceQueryLinks.sahibindenRentApartment(
                        provinceName: provinceName,
                        districtName: districtName,
                        settlementName: settlement?.settlementName,
                        coordinate: coordinate
                    ), kind: .marketplaceRent)
                }
            }

            portalSection(title: "Emlakjet", tint: .blue) {
                marketplaceButton(title: "Satılık konut", icon: "building.2.fill", portal: .emlakjet) {
                    open(MarketplaceQueryLinks.emlakjetSaleApartment(
                        provinceName: provinceName,
                        districtName: districtName,
                        priceEstimate: priceEstimate,
                        settlementName: settlement?.settlementName,
                        coordinate: coordinate
                    ), kind: .marketplaceSale)
                }
                marketplaceButton(title: "Satılık arsa", icon: "square.dashed", portal: .emlakjet) {
                    open(MarketplaceQueryLinks.emlakjetSaleLand(
                        provinceName: provinceName,
                        districtName: districtName,
                        priceEstimate: priceEstimate,
                        settlementName: settlement?.settlementName,
                        coordinate: coordinate
                    ), kind: .marketplaceLand)
                }
            }

            Text(LegalPriceAttribution.marketplaceCompareDisclaimer)
                .font(.caption2)
                .foregroundStyle(.tertiary)

            Text(LegalPriceAttribution.userCalibrationHint)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(Color("AccentOrange").opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
        .sheet(isPresented: $showSafari) {
            if let safariURL {
                SafariSheet(url: safariURL)
                    .ignoresSafeArea()
            }
        }
        .overlay(alignment: .top) {
            if let toastMessage {
                Text(toastMessage)
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .offset(y: -28)
                    .transition(.opacity)
            }
        }
    }

    @ViewBuilder
    private func portalSection<Content: View>(
        title: String,
        tint: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(tint)
            content()
        }
    }

    private func marketplaceButton(
        title: String,
        icon: String,
        portal: MarketplaceQueryLinks.Portal,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(portal == .sahibinden ? .orange : .blue)
                    .frame(width: 32)
                Text(title)
                    .font(.footnote.bold())
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "safari")
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private func open(_ link: MarketplaceQueryLinks.SearchLink, kind: OfficialQueryKind) {
        let recordId = queryLog.recordPending(
            kind: kind,
            coordinate: coordinate,
            settlement: settlement
        )
        UIPasteboard.general.string = link.clipboard
        withAnimation { toastMessage = "\(link.portal.rawValue) araması açılıyor" }
        queryLog.markOpened(id: recordId, url: link.url)
        safariURL = link.url
        showSafari = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { toastMessage = nil }
        }
    }
}
