// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT
// WARRANTY OF ANY KIND.

import UIKit
import BackgroundTasks

/// SDK yaşam döngüsü delegesi — ağır SDK'lar lazy yüklenir.
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        BackgroundDataRefreshScheduler.register()
        BackgroundDataRefreshScheduler.scheduleNext()
        BackgroundDataRefreshScheduler.runForegroundSyncIfStale()
        Task { await FavoriteNotificationService.requestAuthorizationIfNeeded() }
        return true
    }
}
