//
//  AdsService.swift
//  Fizz sort
//

import Foundation
import GoogleMobileAds

/// The app's one way in and out of AdMob.
///
/// Two ad shapes, and nothing else: an app open ad on the way back into the
/// game, a rewarded video the player chooses to watch when they are short of
/// coins, and an interstitial at infrequent, natural level transitions.
///
/// Everything runs on the main actor: full screen ads present from a view
/// controller, and the SDK expects to be driven from the main thread anyway.
@MainActor
final class AdsService {

    static let shared = AdsService()

    /// The remote kill switch is the single switch that decides whether the
    /// app touches AdMob at all. Callers fall back gracefully when it is off.
    ///
    /// The remote kill switch is layered on top rather than replacing it: the
    /// owner can turn ads off from the Telegram panel at any time, but nothing
    /// the server says can turn them *on* in a build that ships without the SDK.
    var isEnabled: Bool {
        return RemoteConfigManager.shared.areAdsEnabled
    }

    /// The app open ad additionally honours its own remote switch, so the noisiest
    /// format can be silenced without giving up the rewarded video players opt into.
    var isAppOpenEnabled: Bool {
        isEnabled && RemoteConfigManager.shared.isAppOpenAdEnabled
    }

    /// Same, for the rewarded video.
    var isRewardedEnabled: Bool {
        isEnabled && RemoteConfigManager.shared.isRewardedAdEnabled
    }

    var isInterstitialEnabled: Bool {
        isEnabled && RemoteConfigManager.shared.isInterstitialAdEnabled
    }

    /// True while a full screen ad owns the screen, so the game can hold off
    /// on timers and so two ads never race each other to present.
    private(set) var isShowingFullScreenAd = false
    private var hasStarted = false
    private var isStartingSdk = false
    private var sdkStartCallbacks: [() -> Void] = []
    private var appOpenLoadCallbacks: [(Bool) -> Void] = []

    private init() {}

    private var appOpenAd: AppOpenAd?
    private var appOpenLoadedAt: Date?
    private var isLoadingAppOpen = false

    private var rewardedAd: RewardedAd?
    private var isLoadingRewarded = false

    private var interstitialAd: InterstitialAd?
    private var isLoadingInterstitial = false

    /// Kept alive for as long as an ad is on screen: the SDK holds its
    /// delegate weakly, so without this the callbacks never arrive.
    private var presentationDelegate: FullScreenAdDelegate?

    /// An app open ad goes stale after four hours — Google's own guidance, and
    /// showing an expired one is a wasted impression.
    private let appOpenMaxAge: TimeInterval = 4 * 60 * 60

    /// An app-open impression is earned on returning to the game after a meaningful background duration (e.g. 15s+).
    /// This prevents momentary interruptions (switching tabs, notification center, permission alerts) from showing an ad.
    private let minimumBackgroundDurationForAppOpen: TimeInterval = 15.0
    private let minimumIntervalBetweenAppOpenAds: TimeInterval = 45.0
    private var lastAppOpenShownAt: Date?
    private var lastBackgroundedAt: Date?

    // MARK: - Bootstrap

    /// Starts the SDK and warms the first ad of each kind.
    func start(completion: (() -> Void)? = nil) {
        guard isEnabled else {
            completion?()
            return
        }
        if hasStarted {
            completion?()
            return
        }
        if let completion {
            sdkStartCallbacks.append(completion)
        }
        guard !isStartingSdk else { return }
        isStartingSdk = true

        MobileAds.shared.start { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.hasStarted = true
                self.isStartingSdk = false
                self.loadAppOpenAd()
                self.loadRewardedAd()
                self.loadInterstitialAd()
                let callbacks = self.sdkStartCallbacks
                self.sdkStartCallbacks = []
                for cb in callbacks {
                    cb()
                }
            }
        }
    }

    // MARK: - App open

    /// Loads and displays an App Open ad during the splash screen if available within the timeout window.
    /// On first launch, ensures GDPR consent is cleanly gathered before ad loading/timing begins.
    /// If the splash window expires, the ad is NEVER presented over the active game/home scene.
    /// `afterConsent` runs between the consent form and the ad, and the ad's time limit starts only once it returns.
    func presentAppOpenOnLaunch(minSplashDuration: TimeInterval = 1.0,
                                maxAdTimeout: TimeInterval = 2.5,
                                afterConsent: @escaping @MainActor () async -> Void = {},
                                completion: @escaping () -> Void) {
        let startTime = Date()
        var isCompleted = false

        func finish() {
            guard !isCompleted else { return }
            isCompleted = true
            let elapsed = Date().timeIntervalSince(startTime)
            let remaining = max(0, minSplashDuration - elapsed)
            if remaining > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + remaining) {
                    completion()
                }
            } else {
                completion()
            }
        }

        AdConsentService.shared.gatherConsent { [weak self] canRequestAds in
            Task { @MainActor in
                await afterConsent()
                guard let self else { return }
                guard canRequestAds, self.isAppOpenEnabled else {
                    finish()
                    return
                }

                // Failsafe timeout for ad loading so the user is never stuck on splash
                DispatchQueue.main.asyncAfter(deadline: .now() + maxAdTimeout) { [weak self] in
                    guard let self, !isCompleted, !self.isShowingFullScreenAd else { return }
                    Logger.shared.i("Ads", "Splash App Open wait timed out — continuing to game")
                    finish()
                }

                self.start { [weak self] in
                    guard let self else { return }
                    guard !isCompleted else { return }

                    self.loadAppOpenAd { [weak self] success in
                        guard let self else { return }
                        // Guard against showing ad if splash already finished and user is on Home screen
                        guard !isCompleted else { return }

                        if success, let ad = self.appOpenAd, let root = Self.topViewController() {
                            let elapsed = Date().timeIntervalSince(startTime)
                            let remaining = max(0, minSplashDuration - elapsed)

                            DispatchQueue.main.asyncAfter(deadline: .now() + remaining) {
                                guard !isCompleted else { return }
                                self.appOpenAd = nil
                                self.appOpenLoadedAt = nil
                                self.lastAppOpenShownAt = Date()
                                self.isShowingFullScreenAd = true

                                let delegate = FullScreenAdDelegate(kind: .appOpen) { [weak self] in
                                    guard let self else { return }
                                    self.isShowingFullScreenAd = false
                                    self.presentationDelegate = nil
                                    self.loadAppOpenAd()
                                    finish()
                                }
                                self.presentationDelegate = delegate
                                ad.fullScreenContentDelegate = delegate
                                ad.present(from: root)
                            }
                        } else {
                            finish()
                        }
                    }
                }
            }
        }
    }

    /// Called by the application lifecycle when the player leaves the app.
    func recordBackgrounding() {
        lastBackgroundedAt = Date()
    }

    /// Shows the app open ad when returning to the game after a meaningful background duration.
    /// Consumes the backgrounding timestamp immediately to prevent duplicate or accidental presentations.
    func showAppOpenAdIfReady() {
        guard isAppOpenEnabled, !isShowingFullScreenAd else { return }

        // Only background returns are handled here (never cold starts or tab switches)
        guard let backgroundedAt = lastBackgroundedAt else { return }
        lastBackgroundedAt = nil // consume event

        let durationInBackground = Date().timeIntervalSince(backgroundedAt)
        guard durationInBackground >= minimumBackgroundDurationForAppOpen else {
            return
        }

        if let last = lastAppOpenShownAt,
           Date().timeIntervalSince(last) < minimumIntervalBetweenAppOpenAds {
            return
        }

        guard let ad = appOpenAd,
              let loadedAt = appOpenLoadedAt,
              Date().timeIntervalSince(loadedAt) < appOpenMaxAge,
              let root = Self.topViewController()
        else {
            loadAppOpenAd()
            return
        }

        appOpenAd = nil
        appOpenLoadedAt = nil
        lastAppOpenShownAt = Date()
        isShowingFullScreenAd = true

        let delegate = FullScreenAdDelegate(kind: .appOpen) { [weak self] in
            guard let self else { return }
            self.isShowingFullScreenAd = false
            self.presentationDelegate = nil
            self.loadAppOpenAd()
        }
        presentationDelegate = delegate
        ad.fullScreenContentDelegate = delegate
        ad.present(from: root)
    }

    // MARK: - Rewarded

    /// Whether a rewarded video is ready right now, so the card offering one
    /// can say so instead of promising a video that will not arrive.
    var isRewardedAdReady: Bool {
        isRewardedEnabled && rewardedAd != nil
    }

    /// Plays a rewarded video.
    ///
    /// `onReward` fires once, and only if the player actually earned it. `onFinish`
    /// always fires afterwards, whether the ad played, was dismissed early, or
    /// never existed — the caller uses it to put its own UI back.
    func showRewardedAd(onReward: @escaping () -> Void,
                        onFinish: @escaping (_ played: Bool) -> Void) {
        guard isRewardedEnabled, !isShowingFullScreenAd,
              let ad = rewardedAd,
              let root = Self.topViewController()
        else {
            loadRewardedAd()
            onFinish(false)
            return
        }

        rewardedAd = nil
        isShowingFullScreenAd = true

        var earned = false
        let delegate = FullScreenAdDelegate(kind: .rewarded) { [weak self] in
            guard let self else { return }
            self.isShowingFullScreenAd = false
            self.presentationDelegate = nil
            self.loadRewardedAd()
            if earned { onReward() }
            onFinish(true)
        }
        presentationDelegate = delegate
        ad.fullScreenContentDelegate = delegate
        ad.present(from: root) {
            earned = true
            GameAnalytics.shared.adRewardEarned()
        }
    }

    // MARK: - Level Wins & Interstitials

    private let levelsWonKey = "fizz.ads.levelsWonCount"

    var levelsWonCount: Int {
        get { UserDefaults.standard.integer(forKey: levelsWonKey) }
        set { UserDefaults.standard.set(newValue, forKey: levelsWonKey) }
    }

    /// Records a level completion. Every 3 level wins trigger an interstitial ad.
    func recordLevelWin() {
        levelsWonCount += 1
    }

    /// True when the player has won 3 or more levels since the last interstitial.
    var shouldShowInterstitialAfterWin: Bool {
        return levelsWonCount >= 3
    }

    func resetLevelWinsAfterInterstitial() {
        levelsWonCount = 0
    }

    // MARK: - Interstitial

    /// Shows a preloaded interstitial only at a caller-selected natural break (e.g. every 3 level wins).
    /// The completion always runs so advancing to the next level is never held
    /// hostage by an unavailable ad.
    func showInterstitialIfReady(onFinish: @escaping () -> Void) {
        resetLevelWinsAfterInterstitial()

        guard isInterstitialEnabled, !isShowingFullScreenAd,
              let ad = interstitialAd,
              let root = Self.topViewController()
        else {
            loadInterstitialAd()
            onFinish()
            return
        }

        interstitialAd = nil
        isShowingFullScreenAd = true
        let delegate = FullScreenAdDelegate(kind: .interstitial) { [weak self] in
            guard let self else { return }
            self.isShowingFullScreenAd = false
            self.presentationDelegate = nil
            self.loadInterstitialAd()
            onFinish()
        }
        presentationDelegate = delegate
        ad.fullScreenContentDelegate = delegate
        ad.present(from: root)
    }

    // MARK: - Preloading Helpers

    func preloadRewardedAd() {
        loadRewardedAd()
    }

    func preloadInterstitialAd() {
        loadInterstitialAd()
    }

    func preloadAppOpenAd() {
        loadAppOpenAd()
    }

    // MARK: - Loading

    private func loadAppOpenAd(completion: ((Bool) -> Void)? = nil) {
        if let completion {
            if appOpenAd != nil {
                completion(true)
                return
            }
            appOpenLoadCallbacks.append(completion)
        }
        guard isAppOpenEnabled, !isLoadingAppOpen, appOpenAd == nil else {
            if !isAppOpenEnabled {
                notifyAppOpenCallbacks(success: false)
            }
            return
        }
        let unit = adUnit(production: AdUnits.AppOpen.production, test: AdUnits.AppOpen.test)
        isLoadingAppOpen = true
        AppOpenAd.load(with: unit, request: Request()) { [weak self] ad, error in
            Task { @MainActor in
                guard let self else { return }
                self.isLoadingAppOpen = false
                Self.reportLoad(.appOpen, error: error)
                ad?.paidEventHandler = Self.paidHandler(.appOpen)
                self.appOpenAd = ad
                self.appOpenLoadedAt = ad == nil ? nil : Date()
                let success = ad != nil
                self.notifyAppOpenCallbacks(success: success)
            }
        }
    }

    private func notifyAppOpenCallbacks(success: Bool) {
        let callbacks = appOpenLoadCallbacks
        appOpenLoadCallbacks = []
        for cb in callbacks {
            cb(success)
        }
    }

    private func loadRewardedAd() {
        guard isRewardedEnabled, !isLoadingRewarded, rewardedAd == nil else { return }
        let unit = adUnit(production: AdUnits.Rewarded.production, test: AdUnits.Rewarded.test)
        isLoadingRewarded = true
        RewardedAd.load(with: unit, request: Request()) { [weak self] ad, error in
            Task { @MainActor in
                guard let self else { return }
                self.isLoadingRewarded = false
                Self.reportLoad(.rewarded, error: error)
                ad?.paidEventHandler = Self.paidHandler(.rewarded)
                self.rewardedAd = ad
            }
        }
    }

    private func loadInterstitialAd() {
        guard isInterstitialEnabled, !isLoadingInterstitial, interstitialAd == nil else { return }
        isLoadingInterstitial = true
        InterstitialAd.load(with: adUnit(production: AdUnits.Interstitial.production,
                                         test: AdUnits.Interstitial.test),
                            request: Request()) { [weak self] ad, error in
            Task { @MainActor in
                guard let self else { return }
                self.isLoadingInterstitial = false
                Self.reportLoad(.interstitial, error: error)
                ad?.paidEventHandler = Self.paidHandler(.interstitial)
                self.interstitialAd = ad
            }
        }
    }

    private static func reportLoad(_ kind: GameAnalytics.AdKind, error: Error?) {
        guard let error else { return }
        GameAnalytics.shared.adFailed(kind, stage: "load", error: error)
    }

    /// What AdMob estimates one impression was worth.
    private static func paidHandler(_ kind: GameAnalytics.AdKind) -> (AdValue) -> Void {
        { value in
            GameAnalytics.shared.adRevenue(kind,
                                           value: value.value.doubleValue,
                                           currency: value.currencyCode)
        }
    }

    private func adUnit(production: String, test: String) -> String {
        #if DEBUG
        test
        #else
        production
        #endif
    }

    /// The view controller an ad should present from — the topmost one, so an
    /// ad still appears over Game Center or a share sheet.
    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        guard var top = scene?.keyWindow?.rootViewController else { return nil }
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }

}

/// Bridges the SDK's Objective-C delegate to one closure: "the ad is gone".
///
/// A dismissal and a failure to present need exactly the same handling from
/// the game's side — put the screen back, load the next one — so they share a
/// callback rather than each growing their own.
private final class FullScreenAdDelegate: NSObject, FullScreenContentDelegate {

    private let kind: GameAnalytics.AdKind
    private let onDismiss: () -> Void

    init(kind: GameAnalytics.AdKind, onDismiss: @escaping () -> Void) {
        self.kind = kind
        self.onDismiss = onDismiss
    }

    func adDidRecordImpression(_ ad: FullScreenPresentingAd) {
        GameAnalytics.shared.adShown(kind)
    }

    func adDidRecordClick(_ ad: FullScreenPresentingAd) {
        GameAnalytics.shared.adClicked(kind)
    }

    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        onDismiss()
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        GameAnalytics.shared.adFailed(kind, stage: "present", error: error)
        onDismiss()
    }
}
