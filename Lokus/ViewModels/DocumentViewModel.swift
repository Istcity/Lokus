// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı

import Foundation

/// Belge oluşturucu ViewModel'i.
@MainActor
final class DocumentViewModel: ObservableObject {
    @Published var selectedType: DocumentType = .imarDurumu
    @Published var fullName: String = ""
    @Published var address: String = ""
    @Published var parcelInfo: String = ""
    @Published var rental = RentalContractDetails()
    @Published var generatedPDFURL: URL?
    @Published var errorMessage: String?

    private let pdfGenerator = PDFGenerator()

    /// Form geçerli mi kontrol eder.
    var isFormValid: Bool {
        if selectedType.requiresRentalDetails {
            return !rental.landlordName.trimmingCharacters(in: .whitespaces).isEmpty
                && !rental.landlordAddress.trimmingCharacters(in: .whitespaces).isEmpty
                && !rental.tenantName.trimmingCharacters(in: .whitespaces).isEmpty
                && !rental.tenantAddress.trimmingCharacters(in: .whitespaces).isEmpty
                && !rental.propertyDescription.trimmingCharacters(in: .whitespaces).isEmpty
                && !rental.monthlyRent.trimmingCharacters(in: .whitespaces).isEmpty
                && !rental.deposit.trimmingCharacters(in: .whitespaces).isEmpty
                && !rental.leaseStart.trimmingCharacters(in: .whitespaces).isEmpty
                && !rental.leaseEnd.trimmingCharacters(in: .whitespaces).isEmpty
        }
        return !fullName.trimmingCharacters(in: .whitespaces).isEmpty
            && !address.trimmingCharacters(in: .whitespaces).isEmpty
            && !parcelInfo.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Seçili şablondan doldurulmuş metin önizlemesi (ücretsiz).
    var renderedPreviewText: String {
        guard let userInfo = buildUserInfo() else {
            return "Önizleme için zorunlu alanları doldurun."
        }
        return DocumentTemplate(type: selectedType).renderedText(userInfo: userInfo)
    }

    /// Seçili şablondan PDF üretir (yalnızca Premium).
    func generatePDF() {
        guard PremiumFeatureGate.hasExportAccess else {
            errorMessage = PremiumFeatureGate.exportDenialMessage
            return
        }

        guard isFormValid else {
            errorMessage = "Lütfen zorunlu alanları doldurun."
            return
        }

        guard let userInfo = buildUserInfo() else {
            errorMessage = "Belge bilgileri oluşturulamadı."
            return
        }

        let template = DocumentTemplate(type: selectedType)
        let data = pdfGenerator.generate(template: template, userInfo: userInfo)

        do {
            let safeName = selectedType.rawValue
                .replacingOccurrences(of: "/", with: "-")
                .replacingOccurrences(of: " ", with: "_")
                .replacingOccurrences(of: "\\", with: "-")
            let stamp = Int(Date().timeIntervalSince1970)
            let fileName = "Belge_\(safeName)_\(stamp).pdf"
            guard !data.isEmpty else {
                errorMessage = "PDF içeriği boş üretildi."
                generatedPDFURL = nil
                return
            }
            generatedPDFURL = try pdfGenerator.writeToTemporaryFile(data: data, fileName: fileName)
            errorMessage = nil
        } catch {
            errorMessage = "PDF oluşturulamadı: \(error.localizedDescription)"
            generatedPDFURL = nil
        }
    }

    /// Konum ViewModel'inden adres bilgisini önceden doldurur.
    func prefillFromLocation() {
        let location = LocationViewModel.shared
        if address.isEmpty, !location.formattedAddress.isEmpty {
            address = location.formattedAddress
        }
        if rental.propertyDescription.isEmpty, !location.formattedAddress.isEmpty {
            rental.propertyDescription = location.formattedAddress
        }
        if rental.landlordAddress.isEmpty, !location.formattedAddress.isEmpty {
            rental.landlordAddress = location.formattedAddress
        }
    }

    private func buildUserInfo() -> DocumentUserInfo? {
        guard isFormValid else { return nil }

        var rentalDetails = rental
        if selectedType.requiresRentalDetails, rentalDetails.landlordName.isEmpty {
            rentalDetails.landlordName = fullName
        }

        return DocumentUserInfo(
            fullName: fullName,
            address: address,
            parcelInfo: parcelInfo,
            date: Date(),
            rental: selectedType.requiresRentalDetails ? rentalDetails : nil
        )
    }
}
