// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// App Review ve yeni kullanıcılar için hazır örnek konumlar.
enum SampleLocationCatalog {
    struct Sample: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let coordinate: CLLocationCoordinate2D
        let systemImage: String
    }

    static let featured: [Sample] = [
        Sample(
            id: "kadikoy",
            title: "Kadıköy, İstanbul",
            subtitle: "Konut yoğun — imar, fiyat, altyapı",
            coordinate: CLLocationCoordinate2D(latitude: 40.9872, longitude: 29.0264),
            systemImage: "building.2.fill"
        ),
        Sample(
            id: "cankaya",
            title: "Çankaya, Ankara",
            subtitle: "Başkent merkez — bölge analizi",
            coordinate: CLLocationCoordinate2D(latitude: 39.9208, longitude: 32.8541),
            systemImage: "building.columns.fill"
        ),
        Sample(
            id: "konak",
            title: "Konak, İzmir",
            subtitle: "Kıyı bölgesi — çevre ve fiyat",
            coordinate: CLLocationCoordinate2D(latitude: 38.4192, longitude: 27.1287),
            systemImage: "water.waves"
        ),
        Sample(
            id: "muratpasa",
            title: "Muratpaşa, Antalya",
            subtitle: "Turizm / konut karışımı",
            coordinate: CLLocationCoordinate2D(latitude: 36.8841, longitude: 30.7056),
            systemImage: "sun.max.fill"
        )
    ]

    /// Manuel örnek seçimi için (otomatik ilk açılış konumu değil — GPS kullanılır).
    static var reviewDemo: Sample { featured[0] }
}
