// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı

import Foundation

/// APNs cihaz token'ını Lokus backend'ine kaydeder.
enum PushTokenService {
    private static let lastSyncedSignatureKey = "lokus_apns_last_synced_signature"
    private static let lastSyncedAtKey = "lokus_apns_last_synced_at"
    private static let resyncInterval: TimeInterval = 24 * 60 * 60

    private struct RegisterPayload: Encodable {
        let token: String
        let environment: String
        let app_version: String?
    }

    static func registerDeviceToken(_ token: String) async {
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
        if UserDefaults.standard.string(forKey: lastSyncedSignatureKey) == signature && isFresh {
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

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                UserDefaults.standard.set(signature, forKey: lastSyncedSignatureKey)
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastSyncedAtKey)
                #if DEBUG
                print("✅ [APNs] Device token synced to backend (\(environment))")
                #endif
            }
        } catch {
            #if DEBUG
            print("⚠️ [APNs] Backend token sync failed: \(error.localizedDescription)")
            #endif
        }
    }
}
