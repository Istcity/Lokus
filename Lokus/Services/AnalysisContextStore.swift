// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Son görüntülenen konum analizi bağlamı (Profil → veri teyidi).
@MainActor
enum AnalysisContextStore {
    static var lastVerification: LocationVerificationSummary?
    static var lastLocationLabel: String?
    static var lastDataSources: [GeoDataSource] = []

    static func record(
        verification: LocationVerificationSummary?,
        locationLabel: String?,
        dataSources: [GeoDataSource] = []
    ) {
        lastVerification = verification
        lastLocationLabel = locationLabel
        if !dataSources.isEmpty {
            lastDataSources = dataSources
        }
    }
}
