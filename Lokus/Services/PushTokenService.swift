// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı

import Foundation

/// APNs cihaz token'ını Lokus backend'ine kaydeder.
enum PushTokenService {
    static let deviceTokenStorageKey = "lokus_apns_device_token"
    private static let lastSyncedSignatureKey = "lokus_apns_last_synced_signature"
    private static let lastSyncedAtKey = "lokus_apns_last_synced_at"
    private static let resyncInterval: TimeInterval = 10 * 60
    private static let maxAttempts = 2

    private struct RegisterPayload: Encodable {
        let token: String
        let environment: String
        let app_version: String?
    }

    /// Kayıtlı cihaz token'ı varsa ve senkron süresi dolduysa backend'e yeniden gönderir.
    static func syncStoredTokenIfNeeded(force: Bool = false) async {
        guard let stored = UserDefaults.standard.string(forKey: deviceTokenStorageKey),
              !stored.isEmpty else {
            return
        }
        await registerDeviceToken(stored, force: force)
    }

    static func registerDeviceToken(_ token: String, force: Bool = false) async {
        let cleanToken = token.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleanToken.isEmpty, let baseURL = AppConfiguration.geoBackendURL else {
            return
        }

        #if DEBUG
        let environment = "sandbox"
        #else
        let environment = "production"
        #endif

        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        let signature = "\(baseURL.absoluteString)|\(environment)|\(cleanToken)|\(appVersion ?? "")"
        let lastSyncedAt = UserDefaults.standard.double(forKey: lastSyncedAtKey)
        let isFresh = (Date().timeIntervalSince1970 - lastSyncedAt) < resyncInterval
        if !force && UserDefaults.standard.string(forKey: lastSyncedSignatureKey) == signature && isFresh {
            return
        }

        let endpoint = baseURL.appendingPathComponent("devices/register")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload = RegisterPayload(
            token: cleanToken,
            environment: environment,
            app_version: appVersion
        )
        guard let body = try? JSONEncoder().encode(payload) else {
            return
        }
        request.httpBody = body

        for attempt in 1...maxAttempts {
            do {
                let (_, response) = try await URLSession.shared.data(for: request)
                if let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                    UserDefaults.standard.set(signature, forKey: lastSyncedSignatureKey)
                    UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastSyncedAtKey)
                    #if DEBUG
                    print("✅ [APNs] Device token synced to backend (\(environment))")
                    #endif
                    return
                }
            } catch {
                #if DEBUG
                print("⚠️ [APNs] Backend token sync attempt \(attempt) failed: \(error.localizedDescription)")
                #endif
            }
            if attempt < maxAttempts {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }
    }
}
