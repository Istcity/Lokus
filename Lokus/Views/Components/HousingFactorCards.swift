// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

// MARK: - 1. Afet, Zemin ve Çevre Analizi (Kapanabilir Kart)

public struct EnvironmentalDisasterCardGroupView: View {
    public let groupA: EnvironmentalDisasterGroup
    @State private var isExpanded: Bool = false

    public init(groupA: EnvironmentalDisasterGroup, defaultExpanded: Bool = false) {
        self.groupA = groupA
        self._isExpanded = State(initialValue: defaultExpanded)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Tıklanabilir Akordeon Başlığı
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "mountain.2.fill")
                        .foregroundStyle(.cyan)
                        .font(.subheadline)

                    Text("Afet, Zemin ve Çevre Analizi")
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)

                    Spacer()

                    Text("\(groupA.groupOverallScore)/100")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.cyan.opacity(0.18), in: Capsule())
                        .foregroundStyle(.cyan)

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            // Kapanabilir Detay İçeriği
            if isExpanded {
                VStack(alignment: .leading, spacing: 12) {
                    Divider().opacity(0.3)

                    // Zemin & Eğim Riski
                    factorRow(
                        icon: "shield.lefthalf.filled",
                        iconColor: groupA.soilSlope.riskScore > 70 ? .green : .orange,
                        title: "Zemin Sıvılaşması ve Eğim Analizi",
                        badge: groupA.soilSlope.slopeCategory,
                        badgeColor: groupA.soilSlope.slopePercentage > 15 ? .orange : .green,
                        details: [
                            ("Topografik Eğim", "%\(String(format: "%.1f", groupA.soilSlope.slopePercentage))"),
                            ("Zemin Yapısı", groupA.soilSlope.soilType),
                            ("Sıvılaşma Riski", groupA.soilSlope.liquefactionRisk),
                            ("İstinat İhtiyacı", groupA.soilSlope.retainingWallRequirement ? "Evet (Eğimli Yamaç)" : "Gerek Yok (Düz Zemin)")
                        ]
                    )

                    Divider().opacity(0.3)

                    // Havalimanı Mania ve Uçuş Koridoru
                    factorRow(
                        icon: "airplane.departure",
                        iconColor: .blue,
                        title: "Havalimanı Mania & Uçuş Koridoru",
                        badge: groupA.airportNoise.noiseCategory,
                        badgeColor: groupA.airportNoise.flightNoiseDecibel > 65 ? .red : .blue,
                        details: [
                            ("En Yakın Havalimanı", groupA.airportNoise.airportName ?? "Bölgesel Meydan"),
                            ("Mesafe", "\(String(format: "%.1f", groupA.airportNoise.distanceKm ?? 0)) km"),
                            ("Tahmini Uçuş Gürültüsü", "\(groupA.airportNoise.flightNoiseDecibel) dB"),
                            ("Mania Kotu Kısıtı", groupA.airportNoise.hasHeightRestriction ? "Var (Maks \(groupA.airportNoise.maxAllowedBuildingHeightM ?? 30)m)" : "Kısıtlama Yok")
                        ]
                    )

                    Divider().opacity(0.3)

                    // Karayolu Gürültüsü
                    factorRow(
                        icon: "car.side.fill",
                        iconColor: .yellow,
                        title: "Karayolu Akustik Gürültüsü",
                        badge: groupA.highwayNoise.noiseLevelCategory,
                        badgeColor: groupA.highwayNoise.estimatedDecibel > 65 ? .orange : .green,
                        details: [
                            ("Ana Yol Aksı", groupA.highwayNoise.nearestHighwayName),
                            ("Yol Mesafesi", "~\(groupA.highwayNoise.distanceMeters) metre"),
                            ("Gürültü Seviyesi", "~\(groupA.highwayNoise.estimatedDecibel) dB"),
                            ("Akustik Konfor Skoru", "\(groupA.highwayNoise.acousticComfortScore)/100")
                        ]
                    )

                    Divider().opacity(0.3)

                    // Hava Kalitesi İndeksi
                    factorRow(
                        icon: "wind",
                        iconColor: .mint,
                        title: "Hava Kalitesi İndeksi",
                        badge: "HKİ: \(groupA.airQuality.aqiIndex) (\(groupA.airQuality.category))",
                        badgeColor: groupA.airQuality.aqiIndex < 50 ? .green : .orange,
                        details: [
                            ("Hava Kalitesi Puanı", "\(groupA.airQuality.airPurityScore)/100 (Temiz)"),
                            ("PM2.5 / PM10 İnce Toz", "\(String(format: "%.1f", groupA.airQuality.pm25Level)) / \(String(format: "%.1f", groupA.airQuality.pm10Level)) µg/m³"),
                            ("Bölgesel Hava Karakteri", groupA.airQuality.dominantFactor)
                        ]
                    )
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private func factorRow(icon: String, iconColor: Color, title: String, badge: String, badgeColor: Color, details: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(iconColor)
                    .font(.subheadline)
                Text(title)
                    .font(.subheadline.bold())
                Spacer()
                Text(badge)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(badgeColor.opacity(0.15), in: Capsule())
                    .foregroundStyle(badgeColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                ForEach(details, id: \.0) { item in
                    HStack {
                        Text(item.0)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(item.1)
                            .font(.caption2.weight(.medium))
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
            .padding(.leading, 24)
        }
    }
}


// MARK: - 2. Yaşam Kalitesi, Ulaşım ve Sosyal Donatı (Kapanabilir Kart)

public struct LivabilityTransitCardGroupView: View {
    public let groupB: LivabilityTransitGroup
    @State private var isExpanded: Bool = false

    public init(groupB: LivabilityTransitGroup, defaultExpanded: Bool = false) {
        self.groupB = groupB
        self._isExpanded = State(initialValue: defaultExpanded)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Tıklanabilir Akordeon Başlığı
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "figure.walk.motion")
                        .foregroundStyle(.orange)
                        .font(.subheadline)

                    Text("Yaşam Kalitesi ve Ulaşım Dinamikleri")
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)

                    Spacer()

                    Text("\(groupB.groupOverallScore)/100")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.18), in: Capsule())
                        .foregroundStyle(.orange)

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            // Kapanabilir Detay İçeriği
            if isExpanded {
                VStack(alignment: .leading, spacing: 12) {
                    Divider().opacity(0.3)

                    // 15 Dakikalık Şehir
                    factorRow(
                        icon: "figure.walk",
                        iconColor: .orange,
                        title: "15 Dakikalık Şehir (Yürüme Erişimi)",
                        badge: "\(groupB.walkability.score)/100 (\(groupB.walkability.category))",
                        badgeColor: groupB.walkability.score > 75 ? .green : .orange,
                        details: [
                            ("Market / Süpermarket", "\(groupB.walkability.groceryWalkMin) dk yürüme"),
                            ("Eczane / Sağlık Ocağı", "\(groupB.walkability.pharmacyWalkMin) dk yürüme"),
                            ("Fırın / Kafe / Restoran", "\(groupB.walkability.bakeryWalkMin) dk yürüme"),
                            ("Park / Yeşil Rekreasyon", "\(groupB.walkability.parkWalkMin) dk yürüme")
                        ]
                    )

                    Divider().opacity(0.3)

                    // Raylı Sistem & Toplu Taşıma
                    factorRow(
                        icon: "tram.fill",
                        iconColor: .blue,
                        title: "Raylı Sistem & Toplu Taşıma",
                        badge: "\(groupB.transit.walkingTimeMinutes) Dk Yürüme",
                        badgeColor: groupB.transit.distanceMeters < 600 ? .green : .blue,
                        details: [
                            ("En Yakın Hat / İstasyon", groupB.transit.nearestTransitName),
                            ("İstasyon Mesafesi", "~\(groupB.transit.distanceMeters) metre"),
                            ("Ulaşım Entegrasyon Skoru", "\(groupB.transit.transitAccessibilityScore)/100 (Yüksek Mobilite)")
                        ]
                    )

                    Divider().opacity(0.3)

                    // Eğitim & Sağlık
                    factorRow(
                        icon: "cross.case.fill",
                        iconColor: .red,
                        title: "Eğitim & Sağlık Altyapısı",
                        badge: "\(groupB.educationHealth.socialInfrastructureScore)/100 Altyapı",
                        badgeColor: .red,
                        details: [
                            ("En Yakın Okul", "\(groupB.educationHealth.nearestSchoolType) (~\(groupB.educationHealth.nearestSchoolDistanceM)m)"),
                            ("En Yakın Hastane", "\(groupB.educationHealth.nearestHospitalType) (~\(groupB.educationHealth.nearestHospitalDistanceM)m)"),
                            ("Üniversite Kampüs Bölgesi", groupB.educationHealth.universityCampusNearby ? "Evet (Öğrenci/Akademisyen Kiracı Potansiyeli)" : "Kampüs Dışı")
                        ]
                    )
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private func factorRow(icon: String, iconColor: Color, title: String, badge: String, badgeColor: Color, details: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(iconColor)
                    .font(.subheadline)
                Text(title)
                    .font(.subheadline.bold())
                Spacer()
                Text(badge)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(badgeColor.opacity(0.15), in: Capsule())
                    .foregroundStyle(badgeColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                ForEach(details, id: \.0) { item in
                    HStack {
                        Text(item.0)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(item.1)
                            .font(.caption2.weight(.medium))
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
            .padding(.leading, 24)
        }
    }
}


// MARK: - 3. Hukuki, İmar ve Yapısal Değer (Kapanabilir Kart)

public struct LegalStructuralCardGroupView: View {
    public let groupC: LegalStructuralGroup
    @State private var isExpanded: Bool = false

    public init(groupC: LegalStructuralGroup, defaultExpanded: Bool = false) {
        self.groupC = groupC
        self._isExpanded = State(initialValue: defaultExpanded)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Tıklanabilir Akordeon Başlığı
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "doc.text.badge.checkmark")
                        .foregroundStyle(.purple)
                        .font(.subheadline)

                    Text("Hukuki, İmar ve Yapısal Değer")
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)

                    Spacer()

                    Text("\(groupC.groupOverallScore)/100")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.purple.opacity(0.18), in: Capsule())
                        .foregroundStyle(.purple)

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            // Kapanabilir Detay İçeriği
            if isExpanded {
                VStack(alignment: .leading, spacing: 12) {
                    Divider().opacity(0.3)

                    // Kentsel Dönüşüm & Rezerv Alan
                    factorRow(
                        icon: "building.2.crop.circle.fill",
                        iconColor: .purple,
                        title: "Kentsel Dönüşüm & Rezerv Alan",
                        badge: groupC.urbanRenewal.renewalPriority,
                        badgeColor: groupC.urbanRenewal.isRiskyArea ? .orange : .green,
                        details: [
                            ("Rezerv Yapı Alanı", groupC.urbanRenewal.isReserveArea ? "Evet (Kamusal Rezerv)" : "Hayır (Mülkiyet Kısıtı Yok)"),
                            ("Hukuki Güvence", groupC.urbanRenewal.legalStatusNote)
                        ]
                    )

                    Divider().opacity(0.3)

                    // Sit & Kıyı Koruma Kısıtları
                    factorRow(
                        icon: "leaf.circle.fill",
                        iconColor: .green,
                        title: "Sit ve Kültür Varlığı Koruması",
                        badge: groupC.heritageProtection.protectionType,
                        badgeColor: groupC.heritageProtection.isUnderProtection ? .orange : .green,
                        details: [
                            ("İnşaat İzin Durumu", groupC.heritageProtection.constructionPermitStatus),
                            ("Tapu Şerh Kontrolü", groupC.heritageProtection.legalNote)
                        ]
                    )

                    Divider().opacity(0.3)

                    // Enerji Kimlik Belgesi (EKB) ve Yalıtım
                    factorRow(
                        icon: "bolt.badge.checkmark.fill",
                        iconColor: .teal,
                        title: "Enerji Kimlik Belgesi (EKB) & Yalıtım",
                        badge: "\(groupC.energyEfficiency.estimatedEnergyClass) Sınıfı",
                        badgeColor: .teal,
                        details: [
                            ("Isı Yalıtım / Mantolama", groupC.energyEfficiency.hasThermalInsulation ? "Mevcut (Yüksek Enerji Tasarrufu)" : "Yalıtımsız"),
                            ("Yıllık Yakıt Tasarrufu", "%\(groupC.energyEfficiency.annualEnergySavingsPercent) daha düşük fatura"),
                            ("Isıtma Altyapısı", groupC.energyEfficiency.heatingType)
                        ]
                    )

                    Divider().opacity(0.3)

                    // Site Donatısı, Otopark & Güvenlik
                    factorRow(
                        icon: "parkingsign.circle.fill",
                        iconColor: .indigo,
                        title: "Site Donatısı, Otopark & Güvenlik",
                        badge: "\(groupC.complexAmenities.overallAmenityScore)/100 Donatı",
                        badgeColor: .indigo,
                        details: [
                            ("Otopark Durumu", groupC.complexAmenities.parkingCapability),
                            ("Güvenlik & Asansör", "\(groupC.complexAmenities.hasSecurity ? "7/24 Güvenlikli" : "Şifreli Giriş") / \(groupC.complexAmenities.hasElevator ? "Çift Asansörlü" : "Standart")"),
                            ("Çocuk Parkı & Yeşil Alan", groupC.complexAmenities.hasPlaygroundAndGreen ? "Site İçi Sosyal Alan Var" : "Kısıtlı")
                        ]
                    )
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private func factorRow(icon: String, iconColor: Color, title: String, badge: String, badgeColor: Color, details: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(iconColor)
                    .font(.subheadline)
                Text(title)
                    .font(.subheadline.bold())
                Spacer()
                Text(badge)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(badgeColor.opacity(0.15), in: Capsule())
                    .foregroundStyle(badgeColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                ForEach(details, id: \.0) { item in
                    HStack {
                        Text(item.0)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(item.1)
                            .font(.caption2.weight(.medium))
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
            .padding(.leading, 24)
        }
    }
}
