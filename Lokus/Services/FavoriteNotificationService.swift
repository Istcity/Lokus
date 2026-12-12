// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation
import UserNotifications
import CoreLocation

/// Favori bölgeler için fiyat değişimi yerel bildirimleri.
enum FavoriteNotificationService {
    private static let enabledKey = "favorite_price_alerts_enabled"
    private static let thresholdKey = "favorite_price_alert_threshold"

    static var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? false }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    static var thresholdPercent: Double {
        get {
            let value = UserDefaults.standard.double(forKey: thresholdKey)
            return value > 0 ? value : 5
        }
        set { UserDefaults.standard.set(newValue, forKey: thresholdKey) }
    }

    @MainActor
    static func requestAuthorizationIfNeeded() async {
        guard isEnabled else { return }
        let center = UNUserNotificationCenter.current()
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    @MainActor
    static func evaluateFavoritesAfterDataRefresh() async {
        guard isEnabled else { return }
        let favorites = FavoritesStore.shared.favorites
        guard !favorites.isEmpty else { return }

        var lastPrices = loadLastPrices()
        let threshold = thresholdPercent / 100

        for favorite in favorites {
            guard let (province, district) = try? AdministrativeDataStore.shared.district(
                provinceName: favorite.provinceName,
                districtName: favorite.districtName
            ) else { continue }

            let estimate = RegionEstimator.priceEstimate(
                at: favorite.coordinate,
                settlementName: favorite.name,
                district: district,
                province: province,
                isSettlementNeighborhood: true
            )
            let current = estimate.housePricePerM2
            let key = favorite.id.uuidString
            if let previous = lastPrices[key], previous > 0 {
                let change = abs(current - previous) / previous
                if change >= threshold {
                    await scheduleNotification(
                        title: "Fiyat güncellemesi — \(favorite.name)",
                        body: "Konut m² tahmini \(Int(previous).formatted()) → \(Int(current).formatted()) ₺ (%\(Int(change * 100)))",
                        favoriteId: favorite.id.uuidString
                    )
                }
            }
            lastPrices[key] = current
        }
        saveLastPrices(lastPrices)
    }

    @MainActor
    private static func scheduleNotification(title: String, body: String, favoriteId: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        var userInfo: [String: Any] = ["favoriteId": favoriteId]
        if let favorite = FavoritesStore.shared.favorites.first(where: { $0.id.uuidString == favoriteId }) {
            userInfo["lat"] = favorite.latitude
            userInfo["lon"] = favorite.longitude
            userInfo["name"] = favorite.name
            // Deep link fallback for systems that open URLs from notifications.
            userInfo["deepLink"] = DeepLinkHandler.shareURL(for: favorite.coordinate).absoluteString
        }
        content.userInfo = userInfo

        let request = UNNotificationRequest(
            identifier: "favorite-\(favoriteId)-\(Date().timeIntervalSince1970)",
            content: content,
            trigger: nil
        )
        try? await UNUserNotificationCenter.current().add(request)
    }

    /// Bildirim dokunuşunu Keşfet konumuna yönlendirir.
    @MainActor
    static func handleNotificationResponse(_ response: UNNotificationResponse) -> Bool {
        handleNotificationUserInfo(response.notification.request.content.userInfo)
    }

    /// Bildirim `userInfo` sözlüğünden derin bağlantı veya konum yönlendirmesi yapar.
    @MainActor
    static func handleNotificationUserInfo(_ info: [AnyHashable: Any]) -> Bool {
        if let lat = info["lat"] as? Double, let lon = info["lon"] as? Double {
            let coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            AppRouter.shared.openExplore(at: coordinate)
            let name = (info["name"] as? String) ?? "Favori konum"
            LocationViewModel.shared.update(coordinate: coordinate, address: name)
            return true
        }
        if let latNumber = info["lat"] as? NSNumber, let lonNumber = info["lon"] as? NSNumber {
            let coordinate = CLLocationCoordinate2D(
                latitude: latNumber.doubleValue,
                longitude: lonNumber.doubleValue
            )
            AppRouter.shared.openExplore(at: coordinate)
            LocationViewModel.shared.update(coordinate: coordinate, address: "Favori konum")
            return true
        }
        if let link = (info["deepLink"] as? String) ?? (info["deep_link"] as? String),
           let url = URL(string: link) {
            return DeepLinkHandler.handle(url: url)
        }
        if let favoriteId = info["favoriteId"] as? String,
           let favorite = FavoritesStore.shared.favorites.first(where: { $0.id.uuidString == favoriteId }) {
            AppRouter.shared.openExplore(at: favorite.coordinate)
            LocationViewModel.shared.update(coordinate: favorite.coordinate, address: favorite.name)
            return true
        }
        return false
    }

    private static func loadLastPrices() -> [String: Double] {
        guard let data = UserDefaults.standard.data(forKey: "favorite_last_prices"),
              let map = try? JSONDecoder().decode([String: Double].self, from: data) else {
            return [:]
        }
        return map
    }

    private static func saveLastPrices(_ map: [String: Double]) {
        if let data = try? JSONEncoder().encode(map) {
            UserDefaults.standard.set(data, forKey: "favorite_last_prices")
        }
    }
}
