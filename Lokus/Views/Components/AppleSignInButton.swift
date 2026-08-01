// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import AuthenticationServices
import SwiftUI

/// Sign in with Apple butonu — RevenueCat kullanıcı ID’sine bağlar.
struct AppleSignInButton: View {
    var onFinished: ((Result<Void, Error>) -> Void)?

    @ObservedObject private var appleAuth = AppleAuthService.shared
    @ObservedObject private var revenueCat = RevenueCatService.shared
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        SignInWithAppleButton(.signIn) { request in
            request.requestedScopes = [.fullName, .email]
        } onCompletion: { result in
            Task { @MainActor in
                switch result {
                case .success(let authorization):
                    do {
                        let userId = try appleAuth.applyAuthorization(authorization)
                        try await revenueCat.linkAppleUser(userId)
                        onFinished?(.success(()))
                    } catch {
                        appleAuth.reportError(error.localizedDescription)
                        onFinished?(.failure(error))
                    }
                case .failure(let error):
                    // Kullanıcı iptali sessiz geçilebilir
                    if (error as NSError).code == ASAuthorizationError.canceled.rawValue {
                        return
                    }
                    appleAuth.reportError(error.localizedDescription)
                    onFinished?(.failure(error))
                }
            }
        }
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        .frame(height: 44)
        .accessibilityLabel("Apple ile giriş yap")
    }
}
