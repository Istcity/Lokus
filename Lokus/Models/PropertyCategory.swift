// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI
import CoreLocation

/// Lokus Emlak Kategorileri (Arsa / Tarla vs. Konut)
public enum PropertyCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case land = "Arsa / Tarla"
    case residential = "Konut"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .land: return "square.stack.3d.up.fill"
        case .residential: return "building.2.fill"
        }
    }
    
    public var shortTitle: String {
        switch self {
        case .land: return "Arsa / Tarla"
        case .residential: return "Konut"
        }
    }
    
    public var themeColor: Color {
        switch self {
        case .land: return Color(red: 16/255, green: 185/255, blue: 129/255) // Zümrüt Radar
        case .residential: return Color.blue
        }
    }
}
