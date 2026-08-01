// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import BackgroundTasks
import Foundation

/// Haftada bir arka planda referans veri güncellemesi.
enum BackgroundDataRefreshScheduler {
    static let taskIdentifier = "com.sinannergiz.lokus.weeklyDataRefresh"

    static func register() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: taskIdentifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handle(refreshTask)
        }
    }

    static func scheduleNext() {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 7 * 24 * 3600)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // Simulator / izin yoksa sessizce atla.
        }
    }

    static func runForegroundSyncIfStale() {
        Task {
            await RemoteDataSyncService.shared.syncIfNeeded(force: false)
            await TCMBReferenceStore.shared.refreshAllProvinces()
            await postSyncHooks()
        }
    }

    private static func handle(_ task: BGAppRefreshTask) {
        scheduleNext()

        let operation = Task {
            let syncResult = await RemoteDataSyncService.shared.sync(force: true)
            await TCMBReferenceStore.shared.refreshAllProvinces()
            return syncResult
        }

        task.expirationHandler = {
            operation.cancel()
        }

        Task {
            let result = await operation.value
            await postSyncHooks()
            task.setTaskCompleted(success: result.successCount > 0)
        }
    }

    @MainActor
    private static func postSyncHooks() async {
        RentalYieldAnalyzer.invalidateCache()
        await FavoriteNotificationService.evaluateFavoritesAfterDataRefresh()
        await OfflinePrefetchService.prefetchFavoritesAndReferences()
    }
}
