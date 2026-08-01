// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Klavye kapatma ve form gezinme yardımcıları.
enum KeyboardDismiss {
    static func resign() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

extension View {
    /// Klavye üstünde "Bitti" düğmesi.
    func lokusKeyboardDoneToolbar() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Bitti") {
                    KeyboardDismiss.resign()
                }
                .fontWeight(.semibold)
            }
        }
    }

    /// Kaydırınca klavyeyi kapat + dokununca kapat.
    func lokusInteractiveKeyboardDismiss() -> some View {
        scrollDismissesKeyboard(.interactively)
            .simultaneousGesture(
                TapGesture().onEnded { KeyboardDismiss.resign() }
            )
    }
}
