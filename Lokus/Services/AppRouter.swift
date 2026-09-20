// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// Uygulama sekmeleri.
enum AppTab: Int, Hashable, CaseIterable {
    case explore = 0
    case market = 1
    case compare = 2
    case roi = 3
    case documents = 4
    case profile = 5

    var title: String {
        switch self {
        case .explore: "Keşfet"
        case .market: "Piyasa"
        case .compare: "Karşılaştır"
        case .roi: "Fizibilite"
        case .documents: "Belgeler"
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

    private init() {}

    func openExplore(at coordinate: CLLocationCoordinate2D) {
        pendingCoordinate = coordinate
        selectedTab = .explore
    }

    func openCompare() {
        selectedTab = .compare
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
        selectedTab = .documents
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
