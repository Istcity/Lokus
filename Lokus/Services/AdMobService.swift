// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı

import GoogleMobileAds
import UIKit

/// Google AdMob — banner, geçiş, ödüllü ve yerel gelişmiş reklamlar.
@MainActor
final class AdMobService: NSObject, ObservableObject {
    static let shared = AdMobService()

    @Published private(set) var isRewardedReady = false
    @Published private(set) var isInterstitialReady = false
    @Published private(set) var isShowingAd = false
    /// Son yükleme/gösterim hata mesajı (UI için).
    @Published private(set) var lastErrorMessage: String?
    @Published private(set) var lastBannerError: String?
    @Published private(set) var bannerLoadState: BannerLoadState = .loading

    enum BannerLoadState {
        case loading
        case loaded
        case empty
    }

    private var rewardedAd: GADRewardedAd?
    private var interstitialAd: GADInterstitialAd?
    private var isSDKStarted = false
    private var rewardedContinuation: CheckedContinuation<Bool, Never>?
    private var didEarnRewarded = false
    private var lastInteractionAt: Date = .distantPast

    private var rewardedAdUnitID: String {
        AppConfiguration.useAdMobTestAds
            ? AppConfiguration.AdMobTestIDs.rewarded
            : AppConfiguration.rewardedAdUnitID
    }

    private var interstitialAdUnitID: String {
        AppConfiguration.useAdMobTestAds
            ? AppConfiguration.AdMobTestIDs.interstitial
            : AppConfiguration.interstitialAdUnitID
    }

    private override init() {
        super.init()
    }

    /// AdMob SDK'yı güvenli şekilde başlatır.
    func ensureSDKStarted() {
        guard !isSDKStarted else { return }
        guard let appID = Bundle.main.object(forInfoDictionaryKey: "GADApplicationIdentifier") as? String,
              !appID.isEmpty,
              appID.contains("~") else {
            lastErrorMessage = "AdMob uygulama kimliği eksik."
            return
        }
        #if DEBUG
        GADMobileAds.sharedInstance().requestConfiguration.testDeviceIdentifiers = ["GADSimulatorID"]
        #endif
        if AppConfiguration.useAdMobTestAds {
            print("AdMob: test ad units enabled")
        }
        GADMobileAds.sharedInstance().start(completionHandler: nil)
        isSDKStarted = true
    }

    /// Tüm reklam türlerini önceden yükler.
    func preloadAds() async {
        await loadRewardedAd()
        await loadInterstitialAd()
    }

    // MARK: - Ödüllü

    func loadRewardedAd() async {
        ensureSDKStarted()
        guard isSDKStarted else { return }

        do {
            let ad = try await GADRewardedAd.load(withAdUnitID: rewardedAdUnitID, request: GADRequest())
            ad.fullScreenContentDelegate = self
            rewardedAd = ad
            isRewardedReady = true
            lastErrorMessage = nil
        } catch {
            isRewardedReady = false
            rewardedAd = nil
            lastErrorMessage = Self.friendlyMessage(for: error)
            #if DEBUG
            print("AdMob rewarded load failed: \(error.localizedDescription)")
            #endif
        }
    }

    /// Ödüllü reklam gösterir. Kullanıcı ödülü kazandıysa `true`.
    func showRewardedAd() async -> Bool {
        ensureSDKStarted()
        guard isSDKStarted else {
            lastErrorMessage = "AdMob başlatılamadı."
            return false
        }

        if rewardedAd == nil {
            await loadRewardedAd()
        }

        guard let rewardedAd else {
            lastErrorMessage = lastErrorMessage ?? "Reklam henüz hazır değil. Tekrar deneyin."
            return false
        }

        guard let rootVC = rootViewController else {
            lastErrorMessage = "Görüntülenecek ekran bulunamadı."
            return false
        }

        guard rewardedContinuation == nil else {
            return false
        }

        isShowingAd = true
        didEarnRewarded = false
        self.rewardedAd = nil
        isRewardedReady = false

        return await withCheckedContinuation { continuation in
            rewardedContinuation = continuation
            rewardedAd.present(fromRootViewController: rootVC) { [weak self] in
                if Thread.isMainThread {
                    MainActor.assumeIsolated {
                        self?.didEarnRewarded = true
                    }
                } else {
                    Task { @MainActor in
                        self?.didEarnRewarded = true
                    }
                }
            }
        }
    }

    // MARK: - Geçiş (Interstitial)

    func loadInterstitialAd() async {
        ensureSDKStarted()
        guard isSDKStarted else { return }

        do {
            let ad = try await GADInterstitialAd.load(
                withAdUnitID: interstitialAdUnitID,
                request: GADRequest()
            )
            ad.fullScreenContentDelegate = self
            interstitialAd = ad
            isInterstitialReady = true
        } catch {
            isInterstitialReady = false
            interstitialAd = nil
            #if DEBUG
            print("AdMob interstitial load failed: \(error.localizedDescription)")
            #endif
        }
    }

    /// Geçiş reklamını gösterir; başarılıysa `true`.
    @discardableResult
    func showInterstitialAd() async -> Bool {
        ensureSDKStarted()
        guard isSDKStarted, !isShowingAd else { return false }

        // Premium kullanıcılara tam ekran reklam gösterme.
        if PremiumAccess.hasPremium(isSubscribed: RevenueCatService.shared.isPremium) {
            return false
        }

        if interstitialAd == nil {
            await loadInterstitialAd()
        }

        guard let interstitialAd, let rootVC = rootViewController else {
            await loadInterstitialAd()
            return false
        }

        isShowingAd = true
        self.interstitialAd = nil
        isInterstitialReady = false
        interstitialAd.present(fromRootViewController: rootVC)
        return true
    }

    /// Anlamlı dokunuş sayar; her `Constants.interstitialEveryNTaps` tıklamada bir interstitial gösterir.
    func recordUserInteraction() {
        guard !isShowingAd else { return }
        guard !PremiumAccess.hasPremium(isSubscribed: RevenueCatService.shared.isPremium) else { return }

        // Aynı dokunuşun birden fazla gesture ile sayılmasını engelle.
        let now = Date()
        guard now.timeIntervalSince(lastInteractionAt) > 0.35 else { return }
        lastInteractionAt = now

        let defaults = UserDefaults.standard
        let next = defaults.integer(forKey: Constants.interstitialTapCountKey) + 1
        defaults.set(next, forKey: Constants.interstitialTapCountKey)

        guard next > 0, next % Constants.interstitialEveryNTaps == 0 else { return }

        Task {
            _ = await showInterstitialAd()
        }
    }

    func noteBannerError(_ message: String) {
        lastBannerError = message
        bannerLoadState = .empty
    }

    func clearBannerError() {
        lastBannerError = nil
        bannerLoadState = .loaded
    }

    func noteBannerLoading() {
        if bannerLoadState != .loaded {
            bannerLoadState = .loading
        }
    }

    private func finishRewarded(success: Bool) {
        guard let continuation = rewardedContinuation else { return }
        rewardedContinuation = nil
        isShowingAd = false
        continuation.resume(returning: success)
        Task { await loadRewardedAd() }
    }

    private var rootViewController: UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?
            .rootViewController?
            .topMostViewController()
    }

    private static func friendlyMessage(for error: Error) -> String {
        let ns = error as NSError
        // Google Mobile Ads error codes
        switch ns.code {
        case 1: // errorCodeInvalidRequest
            return "Reklam isteği geçersiz. Birim kimliğini kontrol edin."
        case 2: // errorCodeNoFill
            return "Şu an gösterilecek reklam yok. Biraz sonra tekrar deneyin."
        case 3: // errorCodeNetworkError
            return "Ağ hatası. İnternet bağlantınızı kontrol edin."
        case 8: // errorCodeTimeout
            return "Reklam zaman aşımına uğradı. Tekrar deneyin."
        default:
            return "Reklam yüklenemedi (\(ns.code)). Tekrar deneyin."
        }
    }
}

extension AdMobService: GADFullScreenContentDelegate {
    nonisolated func adDidDismissFullScreenContent(_ ad: GADFullScreenPresentingAd) {
        Task { @MainActor in
            if ad is GADRewardedAd {
                finishRewarded(success: didEarnRewarded)
            } else if ad is GADInterstitialAd {
                isShowingAd = false
                await loadInterstitialAd()
            }
        }
    }

    nonisolated func ad(
        _ ad: GADFullScreenPresentingAd,
        didFailToPresentFullScreenContentWithError error: Error
    ) {
        Task { @MainActor in
            lastErrorMessage = Self.friendlyMessage(for: error)
            if ad is GADRewardedAd {
                finishRewarded(success: false)
            } else if ad is GADInterstitialAd {
                isShowingAd = false
                isInterstitialReady = false
                interstitialAd = nil
                await loadInterstitialAd()
            }
        }
    }
}

private extension UIViewController {
    func topMostViewController() -> UIViewController {
        if let presented = presentedViewController {
            return presented.topMostViewController()
        }
        if let navigation = self as? UINavigationController, let visible = navigation.visibleViewController {
            return visible.topMostViewController()
        }
        if let tab = self as? UITabBarController, let selected = tab.selectedViewController {
            return selected.topMostViewController()
        }
        return self
    }
}
