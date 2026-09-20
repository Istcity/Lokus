// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Arsa/Tarla için İmar Planı Kademeleri ve Yatırım Durumu
public enum ZoningStatus: String, CaseIterable, Codable, Hashable, Sendable {
    // 5 Ana Plan Kademesi (GÖREV 1)
    case implementationPlan = "1/1000 Uygulama İmar Planı" // 1/1000 — İnşaata Hazır
    case masterPlan         = "1/5000 Nazım İmar Planı"     // 1/5000 — Orta Vadeli
    case regionalPlan       = "1/25000 Çevre Düzeni Planı"  // 1/25000 — Uzun Vadeli
    case agricultural       = "Tarım / Sit Alanı"           // Tarım / Sit Alanı
    case unplanned          = "Plansız / Kadastral"         // Plansız / Kadastral Alan
    
    // Geriye Dönük Uyumluluk (Legacy)
    case residential        = "Konut İmarı"
    case commercial         = "Ticari İmar"
    case undeveloped        = "İmarsız"

    public var title: String {
        switch self {
        case .implementationPlan, .residential: return "1/1000 Uygulama İmar Planı (İnşaata Hazır)"
        case .masterPlan:                       return "1/5000 Nazım İmar Planı (Orta Vadeli)"
        case .regionalPlan:                     return "1/25000 Çevre Düzeni Planı (Uzun Vadeli)"
        case .agricultural:                     return "Tarım / Sit Alanı (Yapılaşmaya Kapalı)"
        case .unplanned, .undeveloped:          return "Plansız / Kadastral Alan"
        case .commercial:                       return "1/1000 Ticari / Karma İmar Planı"
        }
    }

    public var shortLabel: String {
        switch self {
        case .implementationPlan, .residential: return "İnşaata Hazır (1/1000)"
        case .masterPlan:                       return "Orta Vadeli (1/5000)"
        case .regionalPlan:                     return "Uzun Vadeli (1/25000)"
        case .agricultural:                     return "Tarım / Sit"
        case .unplanned, .undeveloped:          return "Plansız"
        case .commercial:                       return "Ticari (1/1000)"
        }
    }

    public var color: Color {
        switch self {
        case .implementationPlan, .residential: return Color(red: 16/255, green: 185/255, blue: 129/255) // Yeşil
        case .masterPlan, .commercial:          return Color.blue
        case .regionalPlan:                     return Color.orange
        case .agricultural:                     return Color.red
        case .unplanned, .undeveloped:          return Color.secondary
        }
    }

    public var systemImage: String {
        switch self {
        case .implementationPlan, .residential: return "checkmark.seal.fill"
        case .masterPlan, .commercial:          return "chart.line.uptrend.xyaxis.circle.fill"
        case .regionalPlan:                     return "binoculars.fill"
        case .agricultural:                     return "leaf.fill"
        case .unplanned, .undeveloped:          return "questionmark.circle.fill"
        }
    }

    /// Ham metin veya mahalle/yerleşim bağlamından akıllı ZoningStatus tespiti
    public static func infer(
        from text: String?,
        isNeighborhood: Bool = true,
        provincePlate: Int? = nil
    ) -> ZoningStatus {
        guard let text = text?.lowercased(), !text.isEmpty else {
            // Metin yoksa mahalle ve ilçe hiyerarşisine göre akıllı çözümleme
            if isNeighborhood {
                return .implementationPlan
            } else {
                return .agricultural
            }
        }
        
        if text.contains("1/1000") || text.contains("uygulama") || text.contains("konut") || text.contains("inşaat") {
            return .implementationPlan
        } else if text.contains("1/5000") || text.contains("nazım") || text.contains("gelişme") {
            return .masterPlan
        } else if text.contains("1/25000") || text.contains("çevre düzeni") {
            return .regionalPlan
        } else if text.contains("ticaret") || text.contains("ticari") || text.contains("karma") {
            return .commercial
        } else if text.contains("tarım") || text.contains("sit") || text.contains("orman") || text.contains("mera") || text.contains("zeytinlik") {
            return .agricultural
        } else if text.contains("imarsız") || text.contains("kadastral") || text.contains("plansız") {
            return .unplanned
        }
        
        // Varsayılan kentsel/kırsal ayrımı
        return isNeighborhood ? .implementationPlan : .agricultural
    }
}
