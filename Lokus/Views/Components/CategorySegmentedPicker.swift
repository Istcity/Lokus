// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Safe Area altında yüzen, cam efektli [Arsa/Tarla] - [Konut] Segmented Picker.
public struct CategorySegmentedPicker: View {
    @Binding var selectedCategory: PropertyCategory
    
    public init(selectedCategory: Binding<PropertyCategory>) {
        self._selectedCategory = selectedCategory
    }
    
    public var body: some View {
        HStack(spacing: 3) {
            ForEach(PropertyCategory.allCases) { category in
                let isSelected = selectedCategory == category
                
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        selectedCategory = category
                    }
                    UISelectionFeedbackGenerator().selectionChanged()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: category.iconName)
                            .font(.system(size: 11, weight: .bold))
                        
                        Text(category.shortTitle)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(isSelected ? .white : .primary)
                    .padding(.vertical, 7)
                    .padding(.horizontal, 12)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(category.themeColor.gradient)
                                .shadow(color: category.themeColor.opacity(0.4), radius: 6, y: 2)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3.5)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.25), lineWidth: 0.8)
        )
        .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
    }
}
