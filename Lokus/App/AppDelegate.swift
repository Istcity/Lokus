// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT
// WARRANTY OF ANY KIND.

import UIKit
import BackgroundTasks
import UserNotifications

/// SDK yaşam döngüsü delegesi — ağır SDK'lar lazy yüklenir.
class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        BackgroundDataRefreshScheduler.register()
        BackgroundDataRefreshScheduler.scheduleNext()
        BackgroundDataRefreshScheduler.runForegroundSyncIfStale()
        Task {
            await FavoriteNotificationService.requestAuthorizationIfNeeded()
            await AutoCelebrationAndDictionaryNotificationService.shared.syncNotifications()
            await MainActor.run {
                application.registerForRemoteNotifications()
            }
        }

        if let response = launchOptions?[.remoteNotification] as? [AnyHashable: Any] {
            // Yerel bildirimler için response delegate kullanılır; burada remote yok.
            _ = response
        }
        return true
    }

    // Ön planda da banner göster.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    // Favori fiyat bildirimine dokununca Keşfet konumunu aç.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        Task { @MainActor in
            _ = FavoriteNotificationService.handleNotificationResponse(response)
            completionHandler()
        }
    }

    // MARK: - APNs Remote Push Notifications

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let tokenParts = deviceToken.map { data in String(format: "%02.2hhx", data) }
        let token = tokenParts.joined()
        UserDefaults.standard.set(token, forKey: "lokus_apns_device_token")
        #if DEBUG
        print("📲 [APNs] Device token registered: \(token)")
        #endif
        Task {
            await PushTokenService.registerDeviceToken(token)
        }
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        #if DEBUG
        print("⚠️ [APNs] Registration failed: \(error.localizedDescription)")
        #endif
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        #if DEBUG
        print("📨 [APNs] Received push payload: \(userInfo)")
        #endif
        completionHandler(.newData)
    }
}
