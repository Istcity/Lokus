// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı

import Foundation

/// APNs cihaz token'ını Lokus backend'ine kaydeder.
enum PushTokenService {
    private static let lastSyncedDefaultsKey = "lokus_apns_last_synced_signature"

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
        if UserDefaults.standard.string(forKey: lastSyncedDefaultsKey) == signature {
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
                UserDefaults.standard.set(signature, forKey: lastSyncedDefaultsKey)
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
