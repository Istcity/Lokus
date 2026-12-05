// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT
// WARRANTY OF ANY KIND.

import Foundation
import RevenueCat
import StoreKit

/// RevenueCat premium abonelik yönetimi.
@MainActor
final class RevenueCatService: ObservableObject {
    static let shared = RevenueCatService()

    @Published private(set) var isPremium = false
    @Published private(set) var isLoading = false
    @Published private(set) var premiumPriceText: String?
    @Published private(set) var expirationDate: Date?
    @Published private(set) var isConfigured = false
    /// Davet kodu vb. lokal unlock değişince UI yenilemek için.
    @Published private(set) var accessEpoch: Int = 0

    private static let cachedPremiumKey = "lokus_cached_is_premium_v1"
    private static let cachedExpirationKey = "lokus_cached_premium_exp_v1"
    private var purchasesDelegateInstalled = false

    private init() {
        let cachedExp = UserDefaults.standard.object(forKey: Self.cachedExpirationKey) as? Date
        let cachedPremium = UserDefaults.standard.bool(forKey: Self.cachedPremiumKey)
        if cachedPremium, cachedExp == nil || (cachedExp ?? .distantPast) > Date() {
            isPremium = true
            expirationDate = cachedExp
        }
    }

    func bumpAccessEpoch() {
        accessEpoch += 1
    }
    /// RevenueCat SDK yapılandırmasını başlatır.
    func configure() {
        guard AppConfiguration.isRevenueCatConfigured else {
            isConfigured = false
            premiumPriceText = nil
            return
        }

        if !purchasesDelegateInstalled {
            #if DEBUG
            Purchases.logLevel = .warn
            #else
            Purchases.logLevel = .error
            #endif
            Purchases.configure(withAPIKey: AppConfiguration.revenueCatAPIKey)
            Purchases.shared.delegate = PurchasesDelegateHandler.shared
            purchasesDelegateInstalled = true
        }

        isConfigured = true
    }

    /// Premium durumunu ve fiyat bilgisini günceller.
    func checkPremiumStatus() async {
        guard isConfigured else { return }

        isLoading = true
        defer { isLoading = false }

        async let customerTask: Void = refreshCustomerInfo()
        async let offeringsTask: Void = loadOfferings()
        _ = await (customerTask, offeringsTask)
    }

    /// Önceki satın alımları geri yükler.
    func restorePurchases() async throws {
        guard isConfigured else { throw LokusError.premiumRequired }

        isLoading = true
        defer { isLoading = false }

        // Apple oturumu varsa önce RC kimliğini hizala.
        if let appleId = AppleAuthService.shared.appleUserId {
            _ = try? await Purchases.shared.logIn(appleId)
        }

        let customerInfo = try await Purchases.shared.restorePurchases()
        applyCustomerInfo(customerInfo)
    }

    /// Apple kullanıcı kimliğini RevenueCat appUserID ile birleştirir.
    /// Aynı Apple ID ile yeniden girişte Premium entitlement geri gelir.
    @discardableResult
    func linkAppleUser(_ appleUserId: String) async throws -> CustomerInfo {
        guard isConfigured else { throw LokusError.premiumRequired }
        isLoading = true
        defer { isLoading = false }

        let (customerInfo, _) = try await Purchases.shared.logIn(appleUserId)
        applyCustomerInfo(customerInfo)
        return customerInfo
    }

    /// Apple oturumunu kapatır; RC anonim kullanıcıya döner (abonelik App Store’da kalır).
    func unlinkAppleUser() async throws {
        guard isConfigured else { return }
        isLoading = true
        defer { isLoading = false }

        let customerInfo = try await Purchases.shared.logOut()
        applyCustomerInfo(customerInfo)
        AppleAuthService.shared.signOutLocally()
    }

    /// Açılışta kayıtlı Apple ID varsa RC’ye bağla.
    func syncAppleIdentityOnLaunch() async {
        await AppleAuthService.shared.restoreSessionIfNeeded()
        guard isConfigured, let appleId = AppleAuthService.shared.appleUserId else { return }
        do {
            let (customerInfo, _) = try await Purchases.shared.logIn(appleId)
            applyCustomerInfo(customerInfo)
        } catch {
            // Sessiz — network yoksa anonim kalabilir; restore ile telafi edilir.
        }
    }

    /// Yıllık premium aboneliği satın alır.
    func purchasePremium() async throws {
        guard isConfigured else { throw LokusError.premiumRequired }

        isLoading = true
        defer { isLoading = false }

        // Mümkünse Apple kimliğiyle satın al — yeniden kurulumda Premium kalır.
        if let appleId = AppleAuthService.shared.appleUserId {
            _ = try? await Purchases.shared.logIn(appleId)
        }

        // 1) Offering paketi
        if let package = try await resolvePremiumPackage() {
            let result = try await Purchases.shared.purchase(package: package)
            applyCustomerInfo(result.customerInfo)
            return
        }

        // 2) Offering boşsa doğrudan StoreKit ürün ID ile dene
        let products = await Purchases.shared.products([AppConfiguration.premiumProductID])
        guard let product = products.first else {
            throw LokusError.offeringsEmpty
        }
        let result = try await Purchases.shared.purchase(product: product)
        applyCustomerInfo(result.customerInfo)
    }

    private func resolvePremiumPackage() async throws -> Package? {
        let offerings = try await Purchases.shared.offerings()
        return premiumPackage(from: offerings)
    }

    /// RevenueCat'ten gelen müşteri güncellemesini işler.
    func applyCustomerInfo(_ customerInfo: CustomerInfo) {
        let entitlement = customerInfo.entitlements[AppConfiguration.premiumEntitlementID]
        isPremium = entitlement?.isActive == true
        expirationDate = entitlement?.expirationDate
        UserDefaults.standard.set(isPremium, forKey: Self.cachedPremiumKey)
        if let exp = expirationDate {
            UserDefaults.standard.set(exp, forKey: Self.cachedExpirationKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.cachedExpirationKey)
        }
    }

    private func refreshCustomerInfo() async {
        do {
            let customerInfo = try await Purchases.shared.customerInfo()
            applyCustomerInfo(customerInfo)
        } catch {
            // Ağ hatasında (ör. kırsal alanda çevrimdışı inceleme) mevcut abonelik durumunu koru.
            // Süresi dolmuş önbellek varsa sıfırla.
            if let exp = expirationDate, exp <= Date() {
                isPremium = false
                expirationDate = nil
                UserDefaults.standard.set(false, forKey: Self.cachedPremiumKey)
                UserDefaults.standard.removeObject(forKey: Self.cachedExpirationKey)
            }
        }
    }

    private func loadOfferings() async {
        // Önce StoreKit 2 — App Store vitrin fiyatı (TR → ₺), RC USD önbelleğini bastırır.
        if let storeKitPrice = await storeKitDisplayPrice() {
            premiumPriceText = withYearSuffix(storeKitPrice)
            return
        }

        do {
            let offerings = try await Purchases.shared.offerings()
            if let package = premiumPackage(from: offerings) {
                let product = package.storeProduct
                let formatted = formatStoreProductPrice(product) ?? product.localizedPriceString
                premiumPriceText = withYearSuffix(formatted)
            } else {
                premiumPriceText = nil
            }
        } catch {
            premiumPriceText = nil
        }
    }

    /// App Store’daki gerçek vitrin fiyatı (kullanıcının ülke mağazası).
    private func storeKitDisplayPrice() async -> String? {
        do {
            let products = try await Product.products(for: [AppConfiguration.premiumProductID])
            guard let product = products.first else { return nil }
            return product.displayPrice
        } catch {
            return nil
        }
    }

    private func formatStoreProductPrice(_ product: StoreProduct) -> String? {
        if let formatter = product.priceFormatter {
            return formatter.string(from: product.price as NSDecimalNumber)
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        if let code = product.currencyCode, !code.isEmpty {
            formatter.currencyCode = code
        }
        formatter.locale = Locale(identifier: "tr_TR")
        return formatter.string(from: product.price as NSDecimalNumber)
    }

    private func withYearSuffix(_ price: String) -> String {
        let lower = price.lowercased()
        if lower.contains("/yıl") || lower.contains("year") || lower.contains("/yr") {
            return price
        }
        return "\(price)/yıl"
    }

    /// Yalnızca yıllık paket — aylık veya diğer paketler yok sayılır.
    private func premiumPackage(from offerings: Offerings) -> Package? {
        let packages = offerings.current?.availablePackages ?? []
        if let exact = packages.first(where: {
            $0.storeProduct.productIdentifier == AppConfiguration.premiumProductID
        }) {
            return exact
        }
        if let annual = offerings.current?.annual {
            return annual
        }
        return packages.first {
            $0.packageType == .annual
                || $0.storeProduct.productIdentifier.lowercased().contains("annual")
                || $0.storeProduct.productIdentifier.lowercased().contains("year")
        }
    }

    /// Abonelik veya test bypass ile premium erişim.
    var hasPremiumAccess: Bool {
        // Davet kodu unlock değişince UI yenilensin.
        _ = accessEpoch
        return PremiumAccess.hasPremium(isSubscribed: isPremium)
    }
}

/// RevenueCat müşteri bilgisi delegesi.
private final class PurchasesDelegateHandler: NSObject, PurchasesDelegate {
    static let shared = PurchasesDelegateHandler()

    func purchases(_ purchases: Purchases, receivedUpdated customerInfo: CustomerInfo) {
        Task { @MainActor in
            RevenueCatService.shared.applyCustomerInfo(customerInfo)
        }
    }
}
