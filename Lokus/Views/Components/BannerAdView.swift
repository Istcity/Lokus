// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import GoogleMobileAds
import SwiftUI
import UIKit

/// AdMob banner — adaptive genişlik; başarı sonrası yeniler, no-fill'de backoff yapar.
struct BannerAdView: UIViewRepresentable {
    let adUnitID: String

    func makeUIView(context: Context) -> BannerAdContainerView {
        AdMobService.shared.ensureSDKStarted()
        let view = BannerAdContainerView()
        view.configure(adUnitID: resolvedAdUnitID)
        return view
    }

    func updateUIView(_ uiView: BannerAdContainerView, context: Context) {
        uiView.configure(adUnitID: resolvedAdUnitID)
    }

    private var resolvedAdUnitID: String {
        #if DEBUG
        AppConfiguration.AdMobTestIDs.banner
        #else
        AppConfiguration.useAdMobTestAds
            ? AppConfiguration.AdMobTestIDs.banner
            : adUnitID
        #endif
    }
}

/// Banner'ı window'a eklenince yükler; dolu reklamı periyodik yeniler.
final class BannerAdContainerView: UIView, GADBannerViewDelegate {
    private let banner = GADBannerView(adSize: GADAdSizeBanner)
    private var configuredUnitID: String?
    private var isLoadInFlight = false
    private var hasLoadedAd = false
    private var failureCount = 0
    private var heightConstraint: NSLayoutConstraint?
    private var refreshWorkItem: DispatchWorkItem?

    /// Başarılı gösterimden sonra yeniden yükleme aralığı (sn).
    private let successRefreshSeconds: TimeInterval = 45
    private let maxBackoffSeconds: TimeInterval = 60

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        banner.delegate = self
        banner.translatesAutoresizingMaskIntoConstraints = false
        addSubview(banner)
        let height = banner.heightAnchor.constraint(equalToConstant: GADAdSizeBanner.size.height)
        heightConstraint = height
        NSLayoutConstraint.activate([
            banner.centerXAnchor.constraint(equalTo: centerXAnchor),
            banner.topAnchor.constraint(equalTo: topAnchor),
            banner.bottomAnchor.constraint(equalTo: bottomAnchor),
            height
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    deinit {
        refreshWorkItem?.cancel()
    }

    func configure(adUnitID: String) {
        if configuredUnitID != adUnitID {
            configuredUnitID = adUnitID
            banner.adUnitID = adUnitID
            hasLoadedAd = false
            failureCount = 0
            isLoadInFlight = false
            cancelScheduledRefresh()
        }
        requestLoadIfPossible(force: false)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = max(bounds.width, UIScreen.main.bounds.width)
        guard width > 0 else { return }
        let adaptive = GADCurrentOrientationAnchoredAdaptiveBannerAdSizeWithWidth(width)
        if !GADAdSizeEqualToSize(banner.adSize, adaptive) {
            banner.adSize = adaptive
            heightConstraint?.constant = adaptive.size.height
            // Boyut değişince yeniden yükle (önceki boş kalmasın).
            isLoadInFlight = false
            requestLoadIfPossible(force: true)
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            requestLoadIfPossible(force: !hasLoadedAd)
        } else {
            cancelScheduledRefresh()
        }
    }

    private func requestLoadIfPossible(force: Bool) {
        guard window != nil, let unit = configuredUnitID, !unit.isEmpty else { return }
        if isLoadInFlight { return }
        if hasLoadedAd, !force { return }

        banner.rootViewController = Self.topViewController() ?? banner.rootViewController
        guard banner.rootViewController != nil else {
            scheduleRetry(after: 1.5)
            return
        }

        cancelScheduledRefresh()
        isLoadInFlight = true
        AdMobService.shared.noteBannerLoading()
        banner.load(GADRequest())
    }

    func bannerViewDidReceiveAd(_ bannerView: GADBannerView) {
        isLoadInFlight = false
        hasLoadedAd = true
        failureCount = 0
        isHidden = false
        AdMobService.shared.clearBannerError()
        scheduleRefresh(after: successRefreshSeconds)
        #if DEBUG
        print("AdMob banner loaded (\(bannerView.adSize.size.width)x\(bannerView.adSize.size.height))")
        #endif
    }

    func bannerView(_ bannerView: GADBannerView, didFailToReceiveAdWithError error: Error) {
        isLoadInFlight = false
        hasLoadedAd = false
        failureCount += 1
        AdMobService.shared.noteBannerError(error.localizedDescription)
        #if DEBUG
        print("AdMob banner failed: \(error.localizedDescription) — will retry")
        #endif
        // Kesintisiz reklam akışı için 12-20 sn aralıkla sürekli otomatik deneme
        let delay: TimeInterval = failureCount <= 2 ? 12.0 : 20.0
        scheduleRetry(after: delay)
    }

    private func scheduleRefresh(after seconds: TimeInterval) {
        cancelScheduledRefresh()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.window != nil else { return }
            self.hasLoadedAd = false
            self.requestLoadIfPossible(force: true)
        }
        refreshWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    private func scheduleRetry(after seconds: TimeInterval) {
        scheduleRefresh(after: seconds)
    }

    private func cancelScheduledRefresh() {
        refreshWorkItem?.cancel()
        refreshWorkItem = nil
    }

    private static func topViewController() -> UIViewController? {
        let base = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?
            .rootViewController
        return base?.lokus_topMost()
    }
}

private extension UIViewController {
    func lokus_topMost() -> UIViewController {
        if let presented = presentedViewController { return presented.lokus_topMost() }
        if let nav = self as? UINavigationController, let visible = nav.visibleViewController {
            return visible.lokus_topMost()
        }
        if let tab = self as? UITabBarController, let selected = tab.selectedViewController {
            return selected.lokus_topMost()
        }
        return self
    }
}

/// Premium olmayan kullanıcılar için banner şeridi.
struct AdBannerStrip: View {
    @ObservedObject private var revenueCat = RevenueCatService.shared
    @ObservedObject private var adMob = AdMobService.shared
    @Environment(\.lokusSuppressAdBanner) private var suppressAdBanner

    /// `true` ise kart aralarına yerleştirilen yuvarlatılmış şerit.
    var inline: Bool = false
    /// Keşfet haritası üstü — arka plan şeffaf, harita görünür.
    var transparentBackground: Bool = false

    private var shouldShowAds: Bool {
        _ = revenueCat.accessEpoch
        return !suppressAdBanner && !revenueCat.hasPremiumAccess
    }

    private var bannerHeight: CGFloat {
        let width = UIScreen.main.bounds.width
        return GADCurrentOrientationAnchoredAdaptiveBannerAdSizeWithWidth(width).size.height
    }

    private var stripBackground: Color {
        if transparentBackground { return .clear }
        return Color(.secondarySystemBackground).opacity(inline ? 0.98 : 0.92)
    }

    var body: some View {
        Group {
            if shouldShowAds {
                ZStack {
                    BannerAdView(adUnitID: AppConfiguration.bannerAdUnitID)
                        .frame(height: bannerHeight)
                        .frame(maxWidth: .infinity)
                        .opacity(adMob.bannerLoadState == .loaded ? 1 : 0)

                    if adMob.bannerLoadState != .loaded {
                        adPlaceholder
                            .frame(height: bannerHeight)
                            .frame(maxWidth: .infinity)
                    }
                }
                .background(stripBackground)
                .clipShape(RoundedRectangle(cornerRadius: inline ? 12 : 0, style: .continuous))
            }
        }
        .onAppear {
            AdMobService.shared.ensureSDKStarted()
            AdMobService.shared.noteBannerLoading()
        }
        .accessibilityLabel(placeholderAccessibilityLabel)
    }

    private var placeholderAccessibilityLabel: String {
        switch adMob.bannerLoadState {
        case .loading: return "Reklam yükleniyor"
        case .empty: return "Reklam şu an yok"
        case .loaded: return adMob.lastBannerError.map { "Reklam: \($0)" } ?? "Reklam alanı"
        }
    }

    private var adPlaceholder: some View {
        HStack(spacing: 8) {
            if adMob.bannerLoadState == .loading {
                ProgressView()
                    .controlSize(.small)
                    .tint(Color("AccentOrange"))
                Text("Sponsor alanı hazırlanıyor…")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            } else {
                Image(systemName: "sparkles")
                    .font(.caption2)
                    .foregroundStyle(Color("AccentOrange"))
                Text("Lokus · Akıllı Konum & Değerleme Radarı")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .background(
            transparentBackground
                ? Color(.systemBackground).opacity(0.40)
                : Color(.tertiarySystemFill).opacity(0.70)
        )
    }
}

/// Scroll / liste içine gömülü banner (Premium'da boşluk bırakmaz).
struct InlineAdBanner: View {
    var body: some View {
        AdBannerStrip(inline: true)
    }
}

extension View {
    /// Ekranın üstüne yakın ince banner — Premium'da gizlenir.
    func lokusAdBanner() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            AdBannerStrip()
        }
    }

    /// Dokunuşları sayar; yapılandırılan aralıkta tam ekran reklam (Premium hariç).
    @available(*, deprecated, message: "Use InterstitialTapTracker.installIfNeeded()")
    func lokusInterstitialTapTracking() -> some View {
        self
    }
}
