// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Profil üzerinden davet kodu ile Premium kilidi (yalnızca geliştirme derlemesinde etkili).
struct InviteCodeView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var message: String?
    @State private var isSuccess = false
    @ObservedObject private var revenueCat = RevenueCatService.shared

    private var inviteGrantsPremium: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    var body: some View {
        Form {
            Section {
                InfoTitle(
                    title: "Davet Kodu",
                    info: inviteGrantsPremium
                        ? "Size özel davet kodunu girerek geliştirme derlemesinde Premium’u açabilirsiniz. App Store aboneliği değildir."
                        : "Davet kodu alanı App Store sürümünde Premium açmaz; yalnızca geliştirme testleri içindir. Satın alma App Store üzerinden yapılır."
                )
                TextField("Kodu girin", text: $code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.body.monospaced())

                Button("Kodu Uygula") {
                    applyCode()
                }
                .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if InviteCodeUnlock.isUnlocked {
                    Label(
                        inviteGrantsPremium
                            ? "Bu cihazda Premium açık (davet)"
                            : "Cihazda kayıtlı davet kodu var (App Store sürümünde Premium açmaz)",
                        systemImage: "checkmark.seal.fill"
                    )
                    .foregroundStyle(inviteGrantsPremium ? Color("SuccessGreen") : Color("WarningAmber"))
                    Button("Davet kilidini kaldır", role: .destructive) {
                        InviteCodeUnlock.clear()
                        revenueCat.bumpAccessEpoch()
                        message = "Davet kodu kaydı silindi."
                        isSuccess = false
                    }
                }
            } footer: {
                Text(
                    inviteGrantsPremium
                        ? "Kod büyük/küçük harfe duyarsızdır. Açılınca reklamlar gizlenir."
                        : "Reklam görmek veya aboneliği test etmek için App Store Premium kullanın."
                )
            }

            if let message {
                Section {
                    Text(message)
                        .foregroundStyle(isSuccess ? Color("SuccessGreen") : Color("DangerRed"))
                }
            }
        }
        .navigationTitle("Davet Kodu")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func applyCode() {
        #if DEBUG
        if InviteCodeUnlock.unlock(with: code) {
            isSuccess = true
            message = "Davet kabul edildi. Premium özellikler açıldı."
            code = ""
            revenueCat.bumpAccessEpoch()
            Task { await revenueCat.checkPremiumStatus() }
            dismiss()
        } else {
            isSuccess = false
            message = "Geçersiz davet kodu."
        }
        #else
        // Release: kodu doğrula ama Premium verme (3.1.1).
        if InviteCodeUnlock.unlock(with: code) {
            InviteCodeUnlock.clear()
            isSuccess = false
            message = "Bu sürümde davet kodu Premium açmaz. Lokus Premium’u App Store’dan satın alın."
            code = ""
        } else {
            isSuccess = false
            message = "Geçersiz davet kodu."
        }
        #endif
    }
}
