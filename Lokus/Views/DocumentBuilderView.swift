// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı

import SwiftUI

/// Premium PDF belge oluşturucu ekranı.
struct DocumentBuilderView: View {
    @StateObject private var viewModel = DocumentViewModel()
    @ObservedObject private var revenueCat = RevenueCatService.shared
    @ObservedObject private var router = AppRouter.shared
    @State private var showTypePicker = false
    @State private var showTextPreview = false
    @State private var showPremiumExportAlert = false
    @State private var isPurchasing = false
    @State private var isCreatingPDF = false
    @State private var showError = false
    @State private var errorText = ""
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case fullName, address, parcelInfo
        case landlordName, landlordID, landlordAddress
        case tenantName, tenantID, tenantAddress
        case propertyDescription, monthlyRent, deposit
        case leaseStart, leaseEnd, paymentDay
    }

    private var hasExportAccess: Bool {
        _ = revenueCat.accessEpoch
        return PremiumFeatureGate.hasExportAccess
    }

    var body: some View {
        formContent
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                viewModel.prefillFromLocation()
                if router.pendingDocumentType == .kiraSozlesmesi {
                    viewModel.selectedType = .kiraSozlesmesi
                    router.pendingDocumentType = nil
                }
                Task { await revenueCat.checkPremiumStatus() }
            }
            .alert("Bilgi", isPresented: Binding(
                get: { viewModel.errorMessage != nil || showError },
                set: { if !$0 { viewModel.errorMessage = nil; showError = false } }
            )) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? errorText)
            }
            .alert("Premium veya reklam", isPresented: $showPremiumExportAlert) {
                Button("Tamam", role: .cancel) {}
                Button("Reklam İzle") {
                    Task {
                        if await PremiumFeatureGate.unlockExportWithRewardedAd() {
                            // erişim açıldı — kullanıcı tekrar PDF’e basabilir
                        }
                    }
                }
                if revenueCat.isConfigured {
                    Button("Premium Satın Al") { purchasePremium() }
                }
            } message: {
                Text(PremiumFeatureGate.exportDenialMessage)
            }
            .sheet(isPresented: $showTypePicker) {
                NavigationStack {
                    DocumentTypePickerView(selection: $viewModel.selectedType) {
                        showTypePicker = false
                    }
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showTextPreview) {
                NavigationStack {
                    ScrollView {
                        Text(viewModel.renderedPreviewText)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                    }
                    .navigationTitle("Metin Önizleme")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Kapat") { showTextPreview = false }
                        }
                    }
                }
            }
            .lokusAdBanner()
    }

    private var formContent: some View {
        Form {
            Section {
                InfoTitle(
                    title: "Belge Türü",
                    info: "Resmi dilekçe veya sözleşme seçin. Metinler hukuki başvuruya uygun kapsamda doldurulur; imza / noter / tapu işlemi kurum şartlarına bağlıdır."
                )
                Button {
                    showTypePicker = true
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Şablon")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(viewModel.selectedType.rawValue)
                                .font(.body.weight(.medium))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
                Text(viewModel.selectedType.shortInfo)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if viewModel.selectedType.requiresRentalDetails {
                rentalFormSections
            } else {
                Section("Bilgileriniz") {
                    TextField("Ad Soyad *", text: $viewModel.fullName)
                        .focused($focusedField, equals: .fullName)
                    TextField("Adres *", text: $viewModel.address, axis: .vertical)
                        .lineLimit(2...4)
                        .focused($focusedField, equals: .address)
                    TextField("Parsel / Taşınmaz Bilgisi *", text: $viewModel.parcelInfo, axis: .vertical)
                        .lineLimit(2...3)
                        .focused($focusedField, equals: .parcelInfo)
                }
            }

            Section {
                Button {
                    guard viewModel.isFormValid else {
                        viewModel.errorMessage = "Lütfen zorunlu alanları (*) doldurun."
                        return
                    }
                    showTextPreview = true
                } label: {
                    Label("Metni Önizle", systemImage: "doc.text")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    createPDF()
                } label: {
                    if isCreatingPDF {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else {
                        Label(
                            hasExportAccess ? "PDF Oluştur ve Paylaş" : "PDF Oluştur (Premium)",
                            systemImage: hasExportAccess ? "doc.richtext" : "crown.fill"
                        )
                        .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(Color("AccentOrange"))
                .disabled(isCreatingPDF)
            } footer: {
                Text("Zorunlu alanları (*) doldurun. Metin önizleme ücretsiz; PDF çıktısı Premium ile açılır.")
            }

            Section {
                documentLegalWarning
            }
        }
        .lokusInteractiveKeyboardDismiss()
        .lokusKeyboardDoneToolbar()
    }

    private var documentLegalWarning: some View {
        Label {
            Text("Bu belgeler örnek şablondur; hukuki danışmanlık yerine geçmez. İmza, noter veya tapu işlemi öncesi uzman kontrolü önerilir. PDF çıktısında Lokus logosu veya hologram yoktur.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color("WarningAmber"))
        }
        .accessibilityLabel("Uyarı: belgeler örnek şablondur, hukuki danışmanlık değildir")
    }

    @ViewBuilder
    private var rentalFormSections: some View {
        Section("Kiraya Veren (Mal Sahibi)") {
            TextField("Ad Soyad / Unvan *", text: $viewModel.rental.landlordName)
                .focused($focusedField, equals: .landlordName)
            TextField("T.C. Kimlik / Vergi No", text: $viewModel.rental.landlordID)
                .focused($focusedField, equals: .landlordID)
            TextField("Tebligat Adresi *", text: $viewModel.rental.landlordAddress, axis: .vertical)
                .focused($focusedField, equals: .landlordAddress)
        }
        Section("Kiracı") {
            TextField("Ad Soyad / Unvan *", text: $viewModel.rental.tenantName)
                .focused($focusedField, equals: .tenantName)
            TextField("T.C. Kimlik / Vergi No", text: $viewModel.rental.tenantID)
                .focused($focusedField, equals: .tenantID)
            TextField("Tebligat Adresi *", text: $viewModel.rental.tenantAddress, axis: .vertical)
                .focused($focusedField, equals: .tenantAddress)
        }
        Section("Taşınmaz") {
            TextField("Açıklama / Adres *", text: $viewModel.rental.propertyDescription, axis: .vertical)
                .focused($focusedField, equals: .propertyDescription)
            TextField("Aylık Kira *", text: $viewModel.rental.monthlyRent)
                .keyboardType(.decimalPad)
                .focused($focusedField, equals: .monthlyRent)
            TextField("Depozito *", text: $viewModel.rental.deposit)
                .keyboardType(.decimalPad)
                .focused($focusedField, equals: .deposit)
            TextField("Başlangıç *", text: $viewModel.rental.leaseStart)
                .focused($focusedField, equals: .leaseStart)
            TextField("Bitiş *", text: $viewModel.rental.leaseEnd)
                .focused($focusedField, equals: .leaseEnd)
            TextField("Ödeme Günü", text: $viewModel.rental.paymentDay)
                .focused($focusedField, equals: .paymentDay)
        }
    }

    private func createPDF() {
        focusedField = nil
        KeyboardDismiss.resign()
        isCreatingPDF = true
        Task { @MainActor in
            defer { isCreatingPDF = false }
            guard await PremiumFeatureGate.ensureExportAccess() else {
                showPremiumExportAlert = true
                return
            }
            guard viewModel.isFormValid else {
                viewModel.errorMessage = "Lütfen zorunlu alanları (*) doldurun."
                return
            }
            viewModel.generatePDF()
            if let message = viewModel.errorMessage {
                _ = message
                return
            }
            guard let url = viewModel.generatedPDFURL,
                  FileManager.default.fileExists(atPath: url.path) else {
                viewModel.errorMessage = "PDF oluşturulamadı."
                return
            }
            // Kısa gecikme: klavye/alert kapanışı bitmeden sheet boş açılmasın.
            try? await Task.sleep(for: .milliseconds(150))
            ActivitySharePresenter.present(items: [url])
        }
    }

    private func purchasePremium() {
        isPurchasing = true
        Task {
            do {
                try await revenueCat.purchasePremium()
                if !revenueCat.hasPremiumAccess {
                    errorText = "Satın alma tamamlanamadı."
                    showError = true
                }
            } catch {
                errorText = error.localizedDescription
                showError = true
            }
            isPurchasing = false
        }
    }
}

/// Belge türü seçim listesi (sheet).
struct DocumentTypePickerView: View {
    @Binding var selection: DocumentType
    var onDone: (() -> Void)?

    var body: some View {
        List {
            ForEach(DocumentType.allCases) { type in
                Button {
                    selection = type
                    onDone?()
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(type.rawValue)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            Text(type.shortInfo)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 8)
                        if selection == type {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color("AccentOrange"))
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Şablon Seç")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Kapat") { onDone?() }
            }
        }
    }
}
