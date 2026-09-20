// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import UIKit

/// Bölge, konut detay ve fizibilite PDF raporu üretir.
final class RegionReportGenerator {
    private let pdf = PDFGenerator()

    private let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
    private let margin: CGFloat = 40

    func generateRegionReport(
        village: Village,
        settlement: ResolvedSettlement?,
        coordinate: CLLocationCoordinate2D?,
        roiResult: ROIResult?,
        roiInputs: (landM2: Double, salePrice: Double, constructionCost: Double)?
    ) async throws -> URL {
        try await generateDetailReport(
            village: village,
            settlement: settlement,
            coordinate: coordinate,
            priceEstimate: nil,
            lokusScore: nil,
            environmentProfile: nil,
            nearestFault: nil,
            faultAnalysis: nil,
            housingFactors: nil,
            dsiWaterReport: nil,
            highVoltageProximity: nil,
            residentialProperty: nil,
            landProperty: nil,
            roiResult: roiResult,
            roiInputs: roiInputs
        )
    }

    func generateDetailReport(
        village: Village,
        settlement: ResolvedSettlement?,
        coordinate: CLLocationCoordinate2D?,
        priceEstimate: PriceEstimate?,
        lokusScore: LokusScore?,
        environmentProfile: RegionEnvironmentProfile?,
        nearestFault: (fault: FaultLine, distanceKm: Double)?,
        faultAnalysis: FaultProximityReport? = nil,
        housingFactors: HousingFactorsReport? = nil,
        dsiWaterReport: DSIWaterBasinReport? = nil,
        highVoltageProximity: HighVoltageProximityReport? = nil,
        residentialProperty: ResidentialProperty? = nil,
        landProperty: LandProperty? = nil,
        roiResult: ROIResult? = nil,
        roiInputs: (landM2: Double, salePrice: Double, constructionCost: Double)? = nil
    ) async throws -> URL {
        let mapImage: UIImage?
        if let coordinate {
            mapImage = await MapSnapshotService.snapshot(at: coordinate)
        } else {
            mapImage = nil
        }

        let body = buildReportText(
            village: village,
            settlement: settlement,
            coordinate: coordinate,
            priceEstimate: priceEstimate,
            lokusScore: lokusScore,
            environmentProfile: environmentProfile,
            nearestFault: nearestFault,
            faultAnalysis: faultAnalysis,
            housingFactors: housingFactors,
            dsiWaterReport: dsiWaterReport,
            highVoltageProximity: highVoltageProximity,
            residentialProperty: residentialProperty,
            landProperty: landProperty,
            roiResult: roiResult,
            roiInputs: roiInputs
        )

        let data = renderPaginatedReport(body: body, mapImage: mapImage)
        let safeName = village.name
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "/", with: "-")
        let fileName = "Lokus-Detay-Rapor-\(safeName)-\(Int(Date().timeIntervalSince1970)).pdf"
        return try pdf.writeToTemporaryFile(data: data, fileName: fileName)
    }

    private func renderPaginatedReport(body: String, mapImage: UIImage? = nil) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 4.5

        let bodyAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10),
            .foregroundColor: UIColor.black,
            .paragraphStyle: paragraphStyle
        ]

        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 17),
            .foregroundColor: UIColor.black
        ]

        let subtitleAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9),
            .foregroundColor: UIColor.darkGray
        ]

        let mapCaptionAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8.5, weight: .semibold),
            .foregroundColor: UIColor.darkGray
        ]

        let contentWidth = pageRect.width - (margin * 2)
        let firstPageHeaderHeight: CGFloat = 50
        let firstPageMapHeight: CGFloat = 135
        let firstPageTextStartY = margin + firstPageHeaderHeight + firstPageMapHeight + 20
        let firstPageTextHeight = pageRect.height - firstPageTextStartY - margin - 20
        let subsequentPageTextHeight = pageRect.height - (margin * 2) - 30

        let framesetter = CTFramesetterCreateWithAttributedString(
            NSAttributedString(string: body, attributes: bodyAttributes)
        )

        var textIndex = 0
        let textLength = (body as NSString).length
        var pageNumber = 1

        let pdfData = renderer.pdfData { context in
            while textIndex < textLength {
                context.beginPage()
                drawHologramWatermark(in: pageRect)

                if pageNumber == 1 {
                    // 1. Ana Başlık (Net ve Ayrık)
                    "Lokus Konum ve Gayrimenkul Raporu".draw(
                        at: CGPoint(x: margin, y: margin),
                        withAttributes: titleAttributes
                    )
                    "Tarih: \(Date().formatted(date: .abbreviated, time: .shortened)) · Resmi Veri Tabanlı Lokus Analiz Özeti".draw(
                        at: CGPoint(x: margin, y: margin + 26),
                        withAttributes: subtitleAttributes
                    )

                    // 2. Harita Görseli
                    let mapRect = CGRect(x: margin, y: margin + firstPageHeaderHeight, width: contentWidth, height: firstPageMapHeight)
                    if let mapImage {
                        mapImage.draw(in: mapRect)
                    } else {
                        UIColor.secondarySystemBackground.setFill()
                        UIBezierPath(roundedRect: mapRect, cornerRadius: 8).fill()
                        "Harita görüntüsü".draw(
                            at: CGPoint(x: mapRect.midX - 45, y: mapRect.midY - 8),
                            withAttributes: subtitleAttributes
                        )
                    }
                    "Seçili Konum Uydu / Harita Görünümü".draw(
                        at: CGPoint(x: margin, y: mapRect.maxY + 4),
                        withAttributes: mapCaptionAttributes
                    )

                    // 3. CoreText Metin Alanı (Flipped koordinat sisteminde haritanın altına denk gelecek şekilde)
                    let path = CGPath(
                        rect: CGRect(x: margin, y: margin + 20, width: contentWidth, height: firstPageTextHeight),
                        transform: nil
                    )
                    let frame = CTFramesetterCreateFrame(
                        framesetter,
                        CFRange(location: textIndex, length: 0),
                        path,
                        nil
                    )
                    drawCTFrame(frame, in: context.cgContext, height: pageRect.height)

                    let visibleRange = CTFrameGetVisibleStringRange(frame)
                    textIndex += visibleRange.length
                } else {
                    let path = CGPath(
                        rect: CGRect(x: margin, y: margin + 20, width: contentWidth, height: subsequentPageTextHeight),
                        transform: nil
                    )
                    let frame = CTFramesetterCreateFrame(
                        framesetter,
                        CFRange(location: textIndex, length: 0),
                        path,
                        nil
                    )
                    drawCTFrame(frame, in: context.cgContext, height: pageRect.height)

                    let visibleRange = CTFrameGetVisibleStringRange(frame)
                    textIndex += visibleRange.length
                }

                drawFooter(pageNumber: pageNumber, contentWidth: contentWidth)
                pageNumber += 1
            }
        }

        return pdfData
    }

    private func drawCTFrame(_ frame: CTFrame, in context: CGContext, height: CGFloat) {
        context.saveGState()
        context.textMatrix = .identity
        context.translateBy(x: 0, y: height)
        context.scaleBy(x: 1.0, y: -1.0)
        CTFrameDraw(frame, context)
        context.restoreGState()
    }

    private func drawFooter(pageNumber: Int, contentWidth: CGFloat) {
        let footerAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8),
            .foregroundColor: UIColor.gray
        ]
        "Sayfa \(pageNumber)".draw(
            at: CGPoint(x: pageRect.width - margin - 40, y: pageRect.height - margin - 8),
            withAttributes: footerAttributes
        )
        "Lokus Gayrimenkul Zeka Platformu — Bilgilendirme ve Karar Destek Raporu".draw(
            in: CGRect(x: margin, y: pageRect.height - margin - 8, width: contentWidth - 50, height: 12),
            withAttributes: footerAttributes
        )
    }

    private func drawHologramWatermark(in pageRect: CGRect) {
        guard let logo = UIImage(named: "LokusLogo"),
              let context = UIGraphicsGetCurrentContext() else { return }

        context.saveGState()
        context.translateBy(x: pageRect.midX, y: pageRect.midY)
        context.rotate(by: -.pi / 5.5)

        let span = max(pageRect.width, pageRect.height) * 0.92
        let aspect = logo.size.width / max(logo.size.height, 1)
        let drawWidth = span
        let drawHeight = span / aspect

        logo.draw(
            in: CGRect(x: -drawWidth / 2, y: -drawHeight / 2, width: drawWidth, height: drawHeight),
            blendMode: .normal,
            alpha: 0.05
        )
        context.restoreGState()
    }

    private func buildReportText(
        village: Village,
        settlement: ResolvedSettlement?,
        coordinate: CLLocationCoordinate2D?,
        priceEstimate: PriceEstimate?,
        lokusScore: LokusScore?,
        environmentProfile: RegionEnvironmentProfile?,
        nearestFault: (fault: FaultLine, distanceKm: Double)?,
        faultAnalysis: FaultProximityReport?,
        housingFactors: HousingFactorsReport?,
        dsiWaterReport: DSIWaterBasinReport?,
        highVoltageProximity: HighVoltageProximityReport?,
        residentialProperty: ResidentialProperty?,
        landProperty: LandProperty?,
        roiResult: ROIResult?,
        roiInputs: (landM2: Double, salePrice: Double, constructionCost: Double)?
    ) -> String {
        var lines: [String] = []

        lines.append("1. YERLEŞİM VE LOKASYON KİMLİĞİ")
        lines.append("────────────────────────────────────────")
        lines.append("Yerleşim Adı: \(village.name)")
        if let settlement {
            lines.append("İlçe / İl: \(settlement.districtName), \(settlement.provinceName)")
            lines.append("Veri Kaynağı: \(settlement.dataSource.rawValue)")
            if let pop = settlement.officialPopulation {
                lines.append("Resmi Nüfus (TÜİK): \(pop.formatted()) kişi")
            }
        }
        if let coordinate {
            lines.append(String(format: "GPS Koordinatları: %.5f° K, %.5f° D", coordinate.latitude, coordinate.longitude))
        }

        // 2. Fiyat ve Değerleme
        lines.append("")
        lines.append("2. PİYASA DEĞERLEMESİ VE FİYAT ANALİZİ")
        lines.append("────────────────────────────────────────")
        if let priceEstimate {
            lines.append("Konut Gösterge m² Değeri: \(priceEstimate.housePricePerM2.formatted()) ₺/m²")
            lines.append("Arsa/Tarla Gösterge m² Değeri: \(priceEstimate.landPricePerM2.formatted()) ₺/m²")
            lines.append("Fiyat Güven Aralığı: \(priceEstimate.lowHousePricePerM2.formatted()) – \(priceEstimate.highHousePricePerM2.formatted()) ₺/m²")
            lines.append("Algoritma Güven Düzeyi: \(priceEstimate.confidence.rawValue)")
            if let rayicHouse = priceEstimate.municipalRayicHousePerM2 {
                let scope = priceEstimate.municipalRayicLabel.map { " (\($0))" } ?? ""
                lines.append("Belediye Rayiç — Konut m²\(scope): \(rayicHouse.formatted()) ₺")
                if let rayicLand = priceEstimate.municipalRayicLandPerM2 {
                    lines.append("Belediye Rayiç — Arsa m²\(scope): \(rayicLand.formatted()) ₺")
                }
            }
            for source in priceEstimate.sources {
                lines.append("  · \(source.name): \(source.valuePerM2.formatted()) ₺/m² (Ağırlık: %\(Int(source.weight * 100)))")
            }
        } else {
            lines.append("Konut Gösterge m² Değeri: \(village.housePricePerM2.formatted()) ₺/m²")
            lines.append("Arsa Gösterge m² Değeri: \(village.landPricePerM2.formatted()) ₺/m²")
        }

        // 3. Konut Yaşam & Amortisman Kriterleri
        if let res = residentialProperty {
            lines.append("")
            lines.append("3. KONUT GETİRİ VE YAŞAM KRİTERLERİ")
            lines.append("────────────────────────────────────────")
            lines.append(String(format: "Amortisman Süresi (Kira Çarpanı): %.1f Yıl", res.rentalYieldYears))
            lines.append("Tahmini Aylık Kira Getirisi: ₺\(Int(res.monthlyRentEstimate).formatted()) / ay")
            lines.append("Oda Planı: \(res.roomCount)")
            lines.append("Bina Yaşı: \(res.buildingAge) Yaş")
            lines.append("Brüt Alan: \(Int(res.grossArea)) m²")
            lines.append("Birim Fiyat: ₺\(Int(res.unitPricePerM2).formatted()) / m²")
        }

        // 4. Arsa İmar Radarı
        if let land = landProperty {
            lines.append("")
            lines.append("4. ARSA / PARSEL İMAR RADARI")
            lines.append("────────────────────────────────────────")
            lines.append("İmar Durumu: \(land.zoningStatus.title) (\(land.zoningStatus.shortLabel))")
            lines.append("Parsel Alanı: \(Int(land.totalArea)) m²")
            lines.append("Kadastro Referansı: \(land.parcelNumber)")
            lines.append("m² Birim Değeri: ₺\(Int(land.unitPricePerM2).formatted())")
            lines.append("Son Teyit Tarihi: \(land.lastUpdatedDate.formatted(date: .abbreviated, time: .omitted))")
        } else {
            lines.append("")
            lines.append("4. İMAR VE YAPILAŞMA KOŞULLARI")
            lines.append("────────────────────────────────────────")
            lines.append("İmar Planı Kademesi: \(village.zoning.status.rawValue)")
            lines.append("TAKS (Taban Alanı Katsayısı): \(village.zoning.taks)")
            lines.append("KAKS (Emsal Katsayısı): \(village.zoning.kaks)")
            lines.append("Maksimum Kat İzni: \(village.zoning.maxFloors)")
        }

        // 5. Lokus Skoru
        if let lokusScore {
            lines.append("")
            lines.append("5. LOKUS GAYRİMENKUL SKORU")
            lines.append("────────────────────────────────────────")
            lines.append("Genel Skor: \(lokusScore.total)/100 (Derece: \(lokusScore.grade))")
            for component in lokusScore.components {
                lines.append("  · \(component.title): \(component.score)/\(component.maxScore) Puan")
            }
        }

        // 6. Doğal Afet, Deprem & DSİ Taşkın Riski
        lines.append("")
        lines.append("6. DOĞAL AFET, DEPREM VE DSİ TAŞKIN RİSKİ")
        lines.append("────────────────────────────────────────")
        if let nearestFault {
            let assessment = EarthquakeRiskService.assess(
                distanceKm: nearestFault.distanceKm,
                fault: nearestFault.fault,
                faultAnalysis: faultAnalysis,
                geographic: environmentProfile?.geographicProximity,
                terrainFeatures: environmentProfile?.terrainProximityFeatures ?? []
            )
            lines.append("MTA Diri Fay Hattı: \(assessment.faultName) (\(assessment.faultSystem))")
            lines.append(String(
                format: "Fay Mesafesi: %.1f km (Etkin Sismik Mesafe: %.0f km)",
                assessment.distanceKm,
                assessment.effectiveDistanceKm
            ))
            lines.append("Birleşik Deprem Risk Düzeyi: \(assessment.adjustedRisk.rawValue)")
            lines.append(String(
                format: "Zemin Tipi & Çarpanı: %@ (×%.2f çarpan)",
                assessment.soilClass.rawValue,
                assessment.soilMultiplier
            ))
            lines.append("Maksimum Beklenen Büyüklük: M\(assessment.faultMagnitude)")
            lines.append("Uzman Önerisi: \(assessment.advisory)")
        }

        let resolvedDSI: DSIWaterBasinReport? = dsiWaterReport ?? (coordinate.map { DSIWaterBasinService.analyze(at: $0) })
        if let dsi = resolvedDSI {
            lines.append("")
            lines.append("DSİ Su Havzası & Taşkın Koridoru:")
            if let basin = dsi.nearestBasinName {
                let dist = dsi.distanceToBasinKm.map { " (~\(String(format: "%.1f", $0)) km)" } ?? ""
                lines.append("  · Su Havzası: \(basin)\(dist)")
            }
            lines.append("  · Koruma Düzeyi: \(dsi.protectionLevel.title)")
            if let stream = dsi.nearestStreamName {
                let dist = dsi.distanceToStreamM.map { " (~\(Int($0)) metre)" } ?? ""
                lines.append("  · En Yakın Dere/Akarsu: \(stream)\(dist)")
            }
            lines.append("  · Taşkın Riski: \(dsi.isFloodRiskPresent ? "Riskli Alan / Taşkın Bandı" : "Düşük Risk")")
            lines.append("  · Yapılaşma Kısıtı: \(dsi.summaryNote)")
        }

        // 7. Yüksek Gerilim ve Elektrik Altyapısı
        let resolvedHV: HighVoltageProximityReport? = highVoltageProximity ?? (coordinate.flatMap { HighVoltageProximityAnalyzer.analyze(at: $0) })
        if let hv = resolvedHV {
            lines.append("")
            lines.append("7. TEİAŞ YÜKSEK GERİLİM VE ELEKTRİK İLETİM HATTI")
            lines.append("────────────────────────────────────────")
            lines.append("En Yakın Hat: \(hv.nearestLine.name) (\(hv.nearestLine.voltageKv) kV)")
            lines.append("İletim Hattı Mesafesi: ~\(String(format: "%.2f", hv.distanceKm)) km (\(hv.corridorStatus.rawValue))")
            lines.append("Teknik Açıklama: \(hv.detail)")
        }

        // 8. 11 KAPSAMLI KONUT & DEĞERLEME FAKTÖRÜ
        let resolvedHousing: HousingFactorsReport? = housingFactors ?? (coordinate.map {
            HousingIntelligenceEngine.analyze(
                coordinate: $0,
                settlement: settlement,
                village: village,
                geo: nil,
                priceEstimate: priceEstimate
            )
        })

        if let h = resolvedHousing {
            lines.append("")
            lines.append("8. KAPSAMLI KONUT VE LOKASYON DEĞERLEME FAKTÖRLERİ")
            lines.append("────────────────────────────────────────")
            
            // GRUP 1: Afet, Zemin ve Çevre
            lines.append("► AFET, ZEMİN VE ÇEVRE ANALİZİ (Skor: \(h.groupA.groupOverallScore)/100)")
            lines.append("  · Zemin Sıvılaşması ve Eğim: Eğim %\(String(format: "%.1f", h.groupA.soilSlope.slopePercentage)), Zemin: \(h.groupA.soilSlope.soilType), Sıvılaşma: \(h.groupA.soilSlope.liquefactionRisk), İstinat: \(h.groupA.soilSlope.retainingWallRequirement ? "Gerekli" : "Gerek Yok")")
            lines.append("  · Havalimanı Mania & Uçuş: \(h.groupA.airportNoise.airportName ?? "Meydan") (~\(String(format: "%.1f", h.groupA.airportNoise.distanceKm ?? 0)) km), Gürültü: \(h.groupA.airportNoise.flightNoiseDecibel) dB, Mania Sınırı: \(h.groupA.airportNoise.hasHeightRestriction ? "Maks \(h.groupA.airportNoise.maxAllowedBuildingHeightM ?? 30)m" : "Kısıt Yok")")
            lines.append("  · Karayolu Gürültüsü: \(h.groupA.highwayNoise.nearestHighwayName) (~\(h.groupA.highwayNoise.distanceMeters)m), Seviye: ~\(h.groupA.highwayNoise.estimatedDecibel) dB, Konfor: \(h.groupA.highwayNoise.acousticComfortScore)/100")
            lines.append("  · Hava Kalitesi İndeksi (HKİ): \(h.groupA.airQuality.aqiIndex) (\(h.groupA.airQuality.category)), PM2.5: \(String(format: "%.1f", h.groupA.airQuality.pm25Level)) µg/m³, Karakter: \(h.groupA.airQuality.dominantFactor)")

            // GRUP 2: Yaşam Kalitesi ve Ulaşım
            lines.append("")
            lines.append("► YAŞAM KALİTESİ VE ULAŞIM DİNAMİKLERİ (Skor: \(h.groupB.groupOverallScore)/100)")
            lines.append("  · 15-Dakikalık Şehir: Skor \(h.groupB.walkability.score)/100 (\(h.groupB.walkability.category)) — Market: \(h.groupB.walkability.groceryWalkMin) dk, Eczane: \(h.groupB.walkability.pharmacyWalkMin) dk, Park: \(h.groupB.walkability.parkWalkMin) dk, Kafe/Fırın: \(h.groupB.walkability.bakeryWalkMin) dk")
            lines.append("  · Raylı Sistem & Toplu Taşıma: \(h.groupB.transit.nearestTransitName) (~\(h.groupB.transit.distanceMeters)m - \(h.groupB.transit.walkingTimeMinutes) dk yürüme), Entegrasyon: \(h.groupB.transit.transitAccessibilityScore)/100")
            lines.append("  · Eğitim & Sağlık: \(h.groupB.educationHealth.nearestSchoolType) (~\(h.groupB.educationHealth.nearestSchoolDistanceM)m), \(h.groupB.educationHealth.nearestHospitalType) (~\(h.groupB.educationHealth.nearestHospitalDistanceM)m), Üniversite Kampüs Bölgesi: \(h.groupB.educationHealth.universityCampusNearby ? "Evet" : "Hayır")")

            // GRUP 3: Hukuki, İmar ve Yapısal Değer
            lines.append("")
            lines.append("► HUKUKİ, İMAR VE YAPISAL DEĞER (Skor: \(h.groupC.groupOverallScore)/100)")
            lines.append("  · Kentsel Dönüşüm & Rezerv Alan: Öncelik: \(h.groupC.urbanRenewal.renewalPriority), Rezerv Alanı: \(h.groupC.urbanRenewal.isReserveArea ? "Evet" : "Hayır"), Hukuki Not: \(h.groupC.urbanRenewal.legalStatusNote)")
            lines.append("  · Sit ve Kıyı Koruması: Koruma: \(h.groupC.heritageProtection.protectionType), İnşaat İzni: \(h.groupC.heritageProtection.constructionPermitStatus), Tapu Durumu: \(h.groupC.heritageProtection.legalNote)")
            lines.append("  · Enerji Kimlik Belgesi (EKB): Sınıf: \(h.groupC.energyEfficiency.estimatedEnergyClass), Isı Yalıtım: \(h.groupC.energyEfficiency.hasThermalInsulation ? "Mevcut" : "Yalıtımsız"), Tasarruf: %\(h.groupC.energyEfficiency.annualEnergySavingsPercent), Isıtma: \(h.groupC.energyEfficiency.heatingType)")
            lines.append("  · Site Donatısı & Otopark: Otopark: \(h.groupC.complexAmenities.parkingCapability), Güvenlik: \(h.groupC.complexAmenities.hasSecurity ? "7/24 Güvenlikli" : "Standart"), Asansör: \(h.groupC.complexAmenities.hasElevator ? "Var" : "Kısıtlı"), Sosyal Donatı Skoru: \(h.groupC.complexAmenities.overallAmenityScore)/100")
        }

        // 9. Coğrafi Yakınlık ve Kıyı Analizi
        if let profile = environmentProfile, let geo = profile.geographicProximity {
            lines.append("")
            lines.append("9. COĞRAFİ YAKINLIK VE ÇEVRESEL UNSURLAR")
            lines.append("────────────────────────────────────────")
            for category in GeographicFeature.Category.allCases {
                if let match = geo.nearestByCategory[category] {
                    lines.append("· \(category.displayName): \(match.feature.name) — \(String(format: "%.1f", match.effectiveDistanceKm)) km")
                }
            }
        }

        // 10. Altyapı
        lines.append("")
        lines.append("10. TEMEL ALTYAPI HİZMETLERİ")
        lines.append("────────────────────────────────────────")
        let infra = village.infrastructure
        lines.append("Elektrik: \(infra.electricity ? "Var" : "Yok") · Şebeke Suyu: \(infra.water ? "Var" : "Yok")")
        lines.append("Doğalgaz: \(infra.naturalGas ? "Var" : "Yok") · İnternet/DSL: \(infra.internet ? "Var" : "Yok")")
        lines.append("Toplu Taşıma: \(infra.publicTransport ? "Var" : "Yok") · Fiber Optik: \(infra.fiber ? "Var" : "Yok")")
        lines.append("Yol / Ulaşım Ağı: \(infra.road ? "Var" : "Yok")")

        // 11. Fizibilite (Varsa)
        if let roiResult, let inputs = roiInputs {
            lines.append("")
            lines.append("11. YATIRIM FİZİBİLİTE VE GETİRİ PROJEKSİYONU")
            lines.append("────────────────────────────────────────")
            lines.append("Arsa Alanı: \(inputs.landM2.formatted()) m²")
            lines.append("Birim Satış Fiyatı: \(inputs.salePrice.formatted()) ₺/m²")
            lines.append("Birim İnşaat Maliyeti: \(inputs.constructionCost.formatted()) ₺/m²")
            lines.append("Toplam Yatırım Maliyeti: \(roiResult.totalCost.formatted()) ₺")
            lines.append("Tahmini Toplam Gelir: \(roiResult.totalRevenue.formatted()) ₺")
            lines.append("Brüt Kâr: \(roiResult.grossProfit.formatted()) ₺")
            lines.append(String(format: "Yatırım Kâr Marjı: %.1f%%", roiResult.profitMargin))
            lines.append(String(format: "Yıllık Brüt Kira Getirisi: %.1f%%", roiResult.rentalYieldPercent))
        }

        lines.append("")
        lines.append("YASAL UYARI VE ÇEKİNCE")
        lines.append("────────────────────────────────────────")
        lines.append("Bu rapor Lokus algoritmaları ve resmi açık kamu verileri (TKGM, ÇŞB, AFAD, MTA, TEİAŞ, DSİ, TCMB, TÜİK) derlenerek hazırlanmış bir karar destek özetidir.")
        lines.append("Resmi tapu senedi, kadastro çapı veya resmi imar durumu belgesi niteliğinde değildir.")
        lines.append(LokusLegalRights.reportRedistributionClause)
        lines.append(LokusLegalRights.methodologyNotice)
        lines.append(LokusLegalRights.copyrightLine)

        return lines.joined(separator: "\n")
    }

    func generateCompareReport(locations: [SavedLocation]) throws -> URL {
        var lines: [String] = []
        lines.append("LOKUS — BÖLGE KARŞILAŞTIRMA RAPORU")
        lines.append("Oluşturulma: \(Date().formatted(date: .abbreviated, time: .shortened))")
        lines.append("")
        lines.append("YATIRIMCI ÖZETİ")
        lines.append("Lokus Skoru, fiyat güveni, altyapı ve deprem bileşenlerinden oluşur (100 üzerinden).")
        lines.append("")

        var bestName = ""
        var bestScore = -Double.greatestFiniteMagnitude
        var scoreRows: [(name: String, total: Int, grade: String, house: Double, yield: Double)] = []

        for location in locations.prefix(3) {
            let live = livePrices(for: location)
            let yield = RentalYieldAnalyzer.yield(at: location.coordinate)?.yieldPercent ?? 0
            let estimate = comparePriceEstimate(for: location)
            let lokus = LokusScoreService.compute(
                priceEstimate: estimate,
                verification: nil,
                infrastructure: location.village.infrastructure,
                nearestFaultKm: nil
            )
            let valueScore = Double(lokus.total) + (yield * 4) - (live.house / 80_000)
            if valueScore > bestScore {
                bestScore = valueScore
                bestName = location.name
            }
            scoreRows.append((location.name, lokus.total, lokus.grade, live.house, yield))

            let riskLine: String
            if lokus.total >= 75 {
                riskLine = "Risk: görece düşük (skor \(lokus.total), \(lokus.grade))"
            } else if lokus.total >= 50 {
                riskLine = "Risk: orta — imar/fay doğrulayın (skor \(lokus.total), \(lokus.grade))"
            } else {
                riskLine = "Risk: yüksek belirsizlik (skor \(lokus.total), \(lokus.grade))"
            }

            lines.append("► \(location.name)")
            lines.append("  \(location.districtName), \(location.provinceName)")
            lines.append("  Lokus Skoru: \(lokus.total)/\(LokusScoreService.maxTotal) (\(lokus.grade))")
            for component in lokus.components {
                lines.append("    · \(component.title): \(component.score)/\(component.maxScore)")
            }
            lines.append("  \(riskLine)")
            lines.append(String(format: "  Değer: %d ₺/m² · kira %.1f%%", Int(live.house), yield))
            lines.append("  Konut m² (canlı): \(Int(live.house).formatted()) ₺")
            lines.append("  Arsa m² (canlı): \(Int(live.land).formatted()) ₺")
            lines.append(String(format: "  Kira getirisi: %.1f%%", yield))
            lines.append("  İmar: \(location.village.zoning.status.rawValue)")
            lines.append(String(format: "  TAKS: %.2f · KAKS: %.2f", location.village.zoning.taks, location.village.zoning.kaks))
            lines.append("")
        }

        if !bestName.isEmpty {
            lines.append("Öne çıkan değer: \(bestName)")
            lines.append("")
        }

        if scoreRows.count >= 2 {
            lines.append("SKOR SIRALAMASI")
            for row in scoreRows.sorted(by: { $0.total > $1.total }) {
                lines.append("  \(row.total) · \(row.grade) — \(row.name)")
            }
            lines.append("")
        }

        lines.append("UYARI: Gösterge fiyatlar resmi ekspertiz yerine geçmez.")
        lines.append(LokusLegalRights.reportRedistributionClause)
        lines.append(LokusLegalRights.copyrightLine)

        let data = renderPaginatedReport(body: lines.joined(separator: "\n"))
        let fileName = "Lokus-Karsilastirma-\(Int(Date().timeIntervalSince1970)).pdf"
        return try pdf.writeToTemporaryFile(data: data, fileName: fileName)
    }

    private func comparePriceEstimate(for location: SavedLocation) -> PriceEstimate? {
        guard let (province, district) = try? AdministrativeDataStore.shared.district(
            provinceName: location.provinceName,
            districtName: location.districtName
        ) else { return nil }
        return RegionEstimator.priceEstimate(
            at: location.coordinate,
            settlementName: location.name,
            district: district,
            province: province,
            isSettlementNeighborhood: true
        )
    }

    private func livePrices(for location: SavedLocation) -> (house: Double, land: Double) {
        guard let (province, district) = try? AdministrativeDataStore.shared.district(
            provinceName: location.provinceName,
            districtName: location.districtName
        ) else {
            return (location.village.housePricePerM2, location.village.landPricePerM2)
        }
        let estimate = RegionEstimator.priceEstimate(
            at: location.coordinate,
            settlementName: location.name,
            district: district,
            province: province,
            isSettlementNeighborhood: true
        )
        return (estimate.housePricePerM2, estimate.landPricePerM2)
    }
}
