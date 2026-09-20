// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı

import SwiftUI

extension ZoningInfo {
    /// Taban Alan Kat Sayısı kısaltması açılımı.
    static let taksFullName = "Taban Alan Kat Sayısı"

    /// Kat Alanları Kat Sayısı kısaltması açılımı.
    static let kaksFullName = "Kat Alanları Kat Sayısı"

    var statusColor: Color {
        status.color
    }

    var statusIcon: String {
        status.systemImage
    }
}
