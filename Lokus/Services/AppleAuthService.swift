// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import AuthenticationServices
import Foundation
import Security

/// Apple kimliği oturumu — Premium’u kullanıcının Apple hesabına bağlamak için.
@MainActor
final class AppleAuthService: ObservableObject {
    static let shared = AppleAuthService()

    @Published private(set) var isSignedIn = false
    @Published private(set) var displayName: String?
    @Published private(set) var email: String?
    @Published private(set) var appleUserId: String?
    @Published private(set) var lastError: String?

    private let userIdKey = "lokus.apple.userId"
    private let nameKey = "lokus.apple.displayName"
    private let emailKey = "lokus.apple.email"

    private init() {
        restoreCachedSession()
    }

    /// Uygulama açılışında credential durumu + önbellek.
    func restoreSessionIfNeeded() async {
        guard let userId = KeychainStore.string(forKey: userIdKey) else {
            clearLocalSession(notify: true)
            return
        }

        let provider = ASAuthorizationAppleIDProvider()
        do {
            let state = try await provider.credentialState(forUserID: userId)
            switch state {
            case .authorized:
                appleUserId = userId
                displayName = KeychainStore.string(forKey: nameKey)
                email = KeychainStore.string(forKey: emailKey)
                isSignedIn = true
            case .revoked, .notFound:
                clearLocalSession(notify: true)
            case .transferred:
                appleUserId = userId
                isSignedIn = true
            @unknown default:
                appleUserId = userId
                isSignedIn = true
            }
        } catch {
            // Ağ yoksa önbelleği koru; kullanıcıyi çıkış sayma.
            appleUserId = userId
            displayName = KeychainStore.string(forKey: nameKey)
            email = KeychainStore.string(forKey: emailKey)
            isSignedIn = true
        }
    }

    /// Apple yetkilendirme sonucunu kaydeder (SignInWithAppleButton).
    func applyAuthorization(_ authorization: ASAuthorization) throws -> String {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            throw AppleAuthError.invalidCredential
        }

        let userId = credential.user
        KeychainStore.set(userId, forKey: userIdKey)

        if let fullName = credential.fullName {
            let formatted = PersonNameComponentsFormatter().string(from: fullName)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !formatted.isEmpty {
                KeychainStore.set(formatted, forKey: nameKey)
                displayName = formatted
            }
        } else {
            displayName = KeychainStore.string(forKey: nameKey)
        }

        if let mail = credential.email, !mail.isEmpty {
            KeychainStore.set(mail, forKey: emailKey)
            email = mail
        } else {
            email = KeychainStore.string(forKey: emailKey)
        }

        appleUserId = userId
        isSignedIn = true
        lastError = nil
        return userId
    }

    func signOutLocally() {
        clearLocalSession(notify: true)
    }

    func reportError(_ message: String?) {
        lastError = message
    }

    var accountLabel: String {
        if let displayName, !displayName.isEmpty { return displayName }
        if let email, !email.isEmpty { return email }
        if let appleUserId {
            return "Apple ID · \(String(appleUserId.prefix(8)))…"
        }
        return "Bağlı değil"
    }

    private func restoreCachedSession() {
        guard let userId = KeychainStore.string(forKey: userIdKey) else {
            isSignedIn = false
            return
        }
        appleUserId = userId
        displayName = KeychainStore.string(forKey: nameKey)
        email = KeychainStore.string(forKey: emailKey)
        isSignedIn = true
    }

    private func clearLocalSession(notify: Bool) {
        KeychainStore.remove(userIdKey)
        KeychainStore.remove(nameKey)
        KeychainStore.remove(emailKey)
        appleUserId = nil
        displayName = nil
        email = nil
        isSignedIn = false
        if notify {
            lastError = nil
        }
    }
}

enum AppleAuthError: LocalizedError {
    case invalidCredential
    case notSignedIn

    var errorDescription: String? {
        switch self {
        case .invalidCredential: "Apple kimlik bilgisi alınamadı."
        case .notSignedIn: "Önce Apple ile giriş yapın."
        }
    }
}

/// Basit Keychain sarmalayıcı.
enum KeychainStore {
    static func set(_ value: String, forKey key: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.sinannergiz.lokus.apple",
        ]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    static func string(forKey key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.sinannergiz.lokus.apple",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func remove(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.sinannergiz.lokus.apple",
        ]
        SecItemDelete(query as CFDictionary)
    }
}
