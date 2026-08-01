// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import UIKit

/// Bölge ve fizibilite PDF raporu üretir.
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
            roiResult: roiResult,
            roiInputs: roiInputs
        )

        let data = renderPaginatedReport(body: body, mapImage: mapImage)
        let safeName = village.name
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "/", with: "-")
        let fileName = "Lokus-\(safeName)-\(Int(Date().timeIntervalSince1970)).pdf"
        return try pdf.writeToTemporaryFile(data: data, fileName: fileName)
    }

    private func renderPaginatedReport(body: String, mapImage: UIImage? = nil) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 5

        let bodyAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 11),
            .foregroundColor: UIColor.black,
            .paragraphStyle: paragraphStyle
        ]

        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 18),
            .foregroundColor: UIColor.black
        ]

        let subtitleAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9),
            .foregroundColor: UIColor.darkGray
        ]

        let mapCaptionAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9, weight: .semibold),
            .foregroundColor: UIColor.darkGray
        ]

        let contentWidth = pageRect.width - margin * 2
        let lines = body.components(separatedBy: "\n")

        return renderer.pdfData { context in
            var y: CGFloat = 0
            var contentBottom: CGFloat = 0
            var isFirstPage = true

            func startPage() {
                context.beginPage()
                drawHologramWatermark(in: pageRect)

                if isFirstPage {
                    var contentTop: CGFloat = 36
                    if let logo = UIImage(named: "LokusLogo") {
                        let logoHeight: CGFloat = 56
                        let aspect = logo.size.width / max(logo.size.height, 1)
                        let logoWidth = logoHeight * aspect
                        logo.draw(in: CGRect(x: margin, y: 28, width: logoWidth, height: logoHeight))
                        contentTop = 28 + logoHeight + 12
                    }
                    "Konum Analiz Raporu".draw(
                        in: CGRect(x: margin, y: contentTop, width: contentWidth, height: 24),
                        withAttributes: titleAttributes
                    )
                    "Oluşturulma: \(Date().formatted(date: .long, time: .shortened))".draw(
                        in: CGRect(x: margin, y: contentTop + 28, width: contentWidth, height: 18),
                        withAttributes: subtitleAttributes
                    )
                    y = contentTop + 52

                    if let mapImage {
                        "Seçili konum (harita)".draw(
                            in: CGRect(x: margin, y: y, width: contentWidth, height: 16),
                            withAttributes: mapCaptionAttributes
                        )
                        y += 18

                        let mapHeight = contentWidth * 0.52
                        let mapRect = CGRect(x: margin, y: y, width: contentWidth, height: mapHeight)
                        UIColor(white: 0.88, alpha: 1).setStroke()
                        let border = UIBezierPath(roundedRect: mapRect, cornerRadius: 8)
                        border.lineWidth = 1
                        border.stroke()

                        let clip = UIBezierPath(roundedRect: mapRect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 8)
                        context.cgContext.saveGState()
                        clip.addClip()
                        mapImage.draw(in: mapRect)
                        context.cgContext.restoreGState()

                        y += mapHeight + 14
                    }

                    isFirstPage = false
                } else {
                    y = margin + 8
                }

                contentBottom = pageRect.height - margin - 28
                drawPageFooter(in: pageRect, contentWidth: contentWidth)
            }

            startPage()

            for line in lines {
                let displayLine = line.isEmpty ? " " : line
                let attributed = NSAttributedString(string: displayLine, attributes: bodyAttributes)
                let lineHeight = ceil(
                    attributed.boundingRect(
                        with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        context: nil
                    ).height
                ) + 2

                // Alt copyright için pay bırak
                if y + lineHeight > contentBottom - 28 {
                    startPage()
                }

                attributed.draw(
                    with: CGRect(x: margin, y: y, width: contentWidth, height: lineHeight),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    context: nil
                )
                y += lineHeight
            }
        }
    }

    private func drawPageFooter(in pageRect: CGRect, contentWidth: CGFloat) {
        let footerAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 7),
            .foregroundColor: UIColor.darkGray
        ]
        LokusLegalRights.copyrightLine.draw(
            in: CGRect(x: margin, y: pageRect.height - 28, width: contentWidth, height: 12),
            withAttributes: footerAttributes
        )
        "Lokus — yeniden satış / white-label yasaktır".draw(
            in: CGRect(x: margin, y: pageRect.height - 16, width: contentWidth, height: 10),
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
            alpha: 0.07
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
        roiResult: ROIResult?,
        roiInputs: (landM2: Double, salePrice: Double, constructionCost: Double)?
    ) -> String {
        var lines: [String] = []

        lines.append("YERLEŞİM")
        lines.append("────────")
        lines.append("Ad: \(village.name)")
        if let settlement {
            lines.append("İlçe / İl: \(settlement.districtName), \(settlement.provinceName)")
            lines.append("Veri kaynağı: \(settlement.dataSource.rawValue)")
            if let pop = settlement.officialPopulation {
                lines.append("Nüfus: \(pop.formatted())")
            }
        }
        if let coordinate {
            lines.append(String(format: "Koordinat: %.5f, %.5f", coordinate.latitude, coordinate.longitude))
        }

        lines.append("")
        lines.append("FİYAT ANALİZİ")
        lines.append("────────")
        if let priceEstimate {
            lines.append("Konut m² (tahmin): \(priceEstimate.housePricePerM2.formatted()) ₺")
            lines.append("Arsa m² (tahmin): \(priceEstimate.landPricePerM2.formatted()) ₺")
            lines.append("Aralık: \(priceEstimate.lowHousePricePerM2.formatted()) – \(priceEstimate.highHousePricePerM2.formatted()) ₺/m²")
            lines.append("Güven: \(priceEstimate.confidence.rawValue)")
            if let rayicHouse = priceEstimate.municipalRayicHousePerM2 {
                let scope = priceEstimate.municipalRayicLabel.map { " (\($0))" } ?? ""
                lines.append("Belediye rayiç — Konut m²\(scope): \(rayicHouse.formatted()) ₺")
                if let rayicLand = priceEstimate.municipalRayicLandPerM2 {
                    lines.append("Belediye rayiç — Arsa m²\(scope): \(rayicLand.formatted()) ₺")
                }
            }
            for source in priceEstimate.sources {
                lines.append("  · \(source.name): \(source.valuePerM2.formatted()) ₺/m²")
            }
        } else {
            lines.append("Konut m²: \(village.housePricePerM2.formatted()) ₺")
            lines.append("Arsa m²: \(village.landPricePerM2.formatted()) ₺")
        }

        if let lokusScore {
            lines.append("")
            lines.append("LOKUS SKORU")
            lines.append("────────")
            lines.append("Toplam: \(lokusScore.total)/100")
            for component in lokusScore.components {
                lines.append("  · \(component.title): \(component.score)/\(component.maxScore)")
            }
        }

        lines.append("")
        lines.append("İMAR (TAHMİNİ)")
        lines.append("────────")
        lines.append("Durum: \(village.zoning.status.rawValue)")
        lines.append("TAKS (\(ZoningInfo.taksFullName)): \(village.zoning.taks)")
        lines.append("KAKS (\(ZoningInfo.kaksFullName)): \(village.zoning.kaks)")
        lines.append("Kat sınırı: \(village.zoning.maxFloors)")

        lines.append("")
        lines.append("ALTYAPI")
        lines.append("────────")
        let infra = village.infrastructure
        lines.append("Elektrik: \(infra.electricity ? "Var" : "Yok") · Su: \(infra.water ? "Var" : "Yok")")
        lines.append("Doğalgaz: \(infra.naturalGas ? "Var" : "Yok") · İnternet: \(infra.internet ? "Var" : "Yok")")
        lines.append("Toplu taşıma: \(infra.publicTransport ? "Var" : "Yok") · Fiber: \(infra.fiber ? "Var" : "Yok")")
        lines.append("Yol: \(infra.road ? "Var" : "Yok")")

        if let profile = environmentProfile, let geo = profile.geographicProximity {
            lines.append("")
            lines.append("COĞRAFİ YAKINLIK")
            lines.append("────────")
            for category in GeographicFeature.Category.allCases {
                if let match = geo.nearestByCategory[category] {
                    lines.append("· \(category.displayName): \(match.feature.name) — \(String(format: "%.1f", match.effectiveDistanceKm)) km")
                }
            }
        }

        if let profile = environmentProfile, !profile.purchaseDecisionFactors.isEmpty {
            lines.append("")
            lines.append("SATIN ALMA FAKTÖRLERİ")
            lines.append("────────")
            for factor in profile.purchaseDecisionFactors {
                lines.append("· [\(factor.sentiment.label)] \(factor.title): \(factor.summary)")
            }
        }

        if let profile = environmentProfile {
            lines.append("")
            lines.append("İKLİM VE ÇEVRE")
            lines.append("────────")
            lines.append("İklim: \(profile.climate.climateType)")
            lines.append("Yaz ort.: \(Int(profile.climate.avgSummerTempC))°C · Kış ort.: \(Int(profile.climate.avgWinterTempC))°C")
            if let coast = profile.nearestCoastName, let km = profile.nearestCoastKm {
                lines.append("En yakın kıyı: \(coast) — \(String(format: "%.1f", km)) km")
            }

            lines.append("")
            lines.append("ARAZİ YAPISI")
            lines.append("────────")
            for feature in profile.terrainProximityFeatures {
                let distance = feature.distanceKm.map { String(format: " (%.1f km)", $0) } ?? ""
                lines.append("· \(feature.title)\(distance): \(feature.detail)")
            }
        }

        if let nearestFault {
            let assessment = EarthquakeRiskService.assess(
                distanceKm: nearestFault.distanceKm,
                fault: nearestFault.fault,
                faultAnalysis: faultAnalysis,
                geographic: environmentProfile?.geographicProximity,
                terrainFeatures: environmentProfile?.terrainProximityFeatures ?? []
            )
            lines.append("")
            lines.append("DEPREM RİSKİ")
            lines.append("────────")
            lines.append("\(assessment.faultName) (\(assessment.faultSystem))")
            lines.append(String(
                format: "Fay mesafesi: %.1f km · Etkin mesafe: %.0f km · Birleşik risk: %@",
                assessment.distanceKm,
                assessment.effectiveDistanceKm,
                assessment.adjustedRisk.rawValue
            ))
            lines.append(String(
                format: "Zemin: %@ (çarpan ×%.2f) · Taban risk: %@",
                assessment.soilClass.rawValue,
                assessment.soilMultiplier,
                assessment.baseRisk.rawValue
            ))
            for factor in assessment.soilFactors {
                lines.append("  · \(factor)")
            }
            lines.append("Maks. deprem: \(assessment.faultMagnitude)")
            lines.append(assessment.advisory)
            if let analysis = faultAnalysis {
                lines.append("≤5 km: \(analysis.within5km) segment · ≤15 km: \(analysis.within15km) · ≤30 km: \(analysis.within30km)")
                for match in analysis.nearbyFaults.prefix(4) where match.fault.id != nearestFault.fault.id {
                    lines.append("  · \(match.fault.name): \(String(format: "%.1f", match.distanceKm)) km")
                }
            }
        }

        if let roiResult, let inputs = roiInputs {
            lines.append("")
            lines.append("FİZİBİLİTE ÖZETİ")
            lines.append("────────")
            lines.append("Arsa: \(inputs.landM2.formatted()) m²")
            lines.append("Satış: \(inputs.salePrice.formatted()) ₺/m²")
            lines.append("İnşaat: \(inputs.constructionCost.formatted()) ₺/m²")
            lines.append("Toplam maliyet: \(roiResult.totalCost.formatted()) ₺")
            lines.append("Tahmini gelir: \(roiResult.totalRevenue.formatted()) ₺")
            lines.append("Brüt kâr: \(roiResult.grossProfit.formatted()) ₺")
            lines.append(String(format: "Kâr marjı: %.1f%%", roiResult.profitMargin))
            lines.append(String(format: "Kira getirisi: %.1f%%", roiResult.rentalYieldPercent))
        }

        lines.append("")
        lines.append("UYARI: Bu rapor bilgilendirme amaçlıdır. Resmi tapu, çap veya imar belgesi yerine geçmez.")
        lines.append(LokusLegalRights.reportRedistributionClause)
        lines.append(LokusLegalRights.methodologyNotice)
        lines.append(LokusLegalRights.copyrightLine)
        lines.append(LokusLegalRights.pdfFooterNotice)

        return lines.joined(separator: "\n")
    }

    func generateCompareReport(locations: [SavedLocation]) throws -> URL {
        var lines: [String] = []
        lines.append("LOKUS — BÖLGE KARŞILAŞTIRMA RAPORU")
        lines.append("Oluşturulma: \(Date().formatted(date: .abbreviated, time: .shortened))")
        lines.append("")

        var bestName = ""
        var bestScore = -Double.greatestFiniteMagnitude

        for location in locations {
            let live = livePrices(for: location)
            let yield = RentalYieldAnalyzer.yield(at: location.coordinate)?.yieldPercent ?? 0
            let score = yield - (live.house / 50_000)
            if score > bestScore {
                bestScore = score
                bestName = location.name
            }

            lines.append("▸ \(location.name)")
            lines.append("  \(location.districtName), \(location.provinceName)")
            lines.append("  Konut m² (canlı): \(Int(live.house).formatted()) ₺")
            lines.append("  Arsa m² (canlı): \(Int(live.land).formatted()) ₺")
            lines.append(String(format: "  Kira getirisi: %.1f%%", yield))
            lines.append("  İmar: \(location.village.zoning.status.rawValue)")
            lines.append(String(format: "  TAKS: %.2f · KAKS: %.2f", location.village.zoning.taks, location.village.zoning.kaks))
            lines.append("")
        }

        if !bestName.isEmpty {
            lines.append("En iyi değer: \(bestName)")
            lines.append("")
        }

        lines.append("UYARI: Gösterge fiyatlar resmi ekspertiz yerine geçmez.")
        lines.append(LokusLegalRights.reportRedistributionClause)
        lines.append(LokusLegalRights.copyrightLine)

        let data = renderPaginatedReport(body: lines.joined(separator: "\n"))
        let fileName = "Lokus-Karsilastirma-\(Int(Date().timeIntervalSince1970)).pdf"
        return try pdf.writeToTemporaryFile(data: data, fileName: fileName)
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
