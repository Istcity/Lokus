// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Uygulama sekmeleri (native 4 sekme — Apple HIG uyumlu).
enum AppTab: Int, Hashable, CaseIterable {
    case explore = 0
    case compare = 1
    case roi = 2
    case profile = 3

    var title: String {
        switch self {
        case .explore: "Keşfet"
        case .compare: "Karşılaştır"
        case .roi: "Fizibilite"
        case .profile: "Profil"
        }
    }
}

/// Sekme yönlendirme ve deep link kuyruğu.
@MainActor
final class AppRouter: ObservableObject {
    static let shared = AppRouter()

    @Published var selectedTab: AppTab = .explore
    @Published var pendingCoordinate: CLLocationCoordinate2D?
    @Published var pendingDocumentType: DocumentType?
    @Published var showFavorites = false
    @Published var showTapuGlossary = false
    @Published var showMarketOverview = false
    @Published var showDocuments = false

    private init() {}

    func openExplore(at coordinate: CLLocationCoordinate2D) {
        showMarketOverview = false
        showDocuments = false
        showFavorites = false
        pendingCoordinate = coordinate
        selectedTab = .explore
    }

    func openCompare() {
        selectedTab = .compare
    }

    func openMarket() {
        showMarketOverview = true
    }

    func openROI(at coordinate: CLLocationCoordinate2D?) {
        // Keşfet haritasının pendingCoordinate kuyruğunu bozma —
        // konum FeasibilityContextStore / LocationViewModel ile taşınır.
        if let coordinate {
            let location = LocationViewModel.shared
            if location.selectedCoordinate == nil {
                location.update(coordinate: coordinate, address: location.formattedAddress)
            }
        }
        selectedTab = .roi
    }

    func openDocuments(with type: DocumentType? = nil) {
        pendingDocumentType = type
        showDocuments = true
    }

    func openTapuGlossary() {
        selectedTab = .profile
        showTapuGlossary = true
    }

    func openFavoritesList() {
        selectedTab = .profile
        showFavorites = true
    }
}
