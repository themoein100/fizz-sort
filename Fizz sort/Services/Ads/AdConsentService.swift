//
//  AdConsentService.swift
//  Fizz sort
//

import UIKit
import UserMessagingPlatform

/// Obtains any GDPR / privacy consent AdMob requires before the app requests ads.
///
/// On first launch (or until consent is resolved), attempts to load and present
/// the Google UMP consent form during Splash. Once consent is obtained or deemed not required,
/// subsequent launches bypass any redundant form presentation. If gathering fails
/// (e.g. offline/network error), it will automatically retry on the next launch.
@MainActor
final class AdConsentService {

    static let shared = AdConsentService()

    private init() {}

    private var isGathering = false
    private var pendingCallbacks: [(Bool) -> Void] = []

    /// True if consent has already been determined (either obtained or not required by law).
    var isConsentResolved: Bool {
        let status = ConsentInformation.shared.consentStatus
        return status == .obtained || status == .notRequired
    }

    /// Whether the SDK is allowed to request ads based on current consent information.
    var canRequestAds: Bool {
        ConsentInformation.shared.canRequestAds
    }

    /// Gathers consent from the User Messaging Platform.
    /// - If consent is already resolved, calls back immediately.
    /// - Otherwise, requests consent update and presents the form if required.
    /// - If it fails (e.g. network issue), completes with current fallback and retries next launch.
    func gatherConsent(from viewController: UIViewController? = nil,
                       completion: @escaping (_ canRequestAds: Bool) -> Void) {
        // Fast path: if consent is already obtained or not required, return immediately
        if isConsentResolved {
            completion(ConsentInformation.shared.canRequestAds)
            return
        }

        pendingCallbacks.append(completion)
        guard !isGathering else { return }
        isGathering = true

        let params = RequestParameters()
        #if DEBUG
        let debugSettings = DebugSettings()
        // If testing EEA consent flow in debug/simulator, uncomment the line below:
        // debugSettings.geography = .EEA
        params.debugSettings = debugSettings
        #endif

        Task { @MainActor in
            let presentingVC = viewController ?? Self.topViewController()

            do {
                try await ConsentInformation.shared.requestConsentInfoUpdate(with: params)
                try await ConsentForm.loadAndPresentIfRequired(from: presentingVC)
                Logger.shared.i("AdConsent", "Consent successfully updated (status: \(ConsentInformation.shared.consentStatus.rawValue), canRequest: \(ConsentInformation.shared.canRequestAds))")
            } catch {
                Logger.shared.w("AdConsent", "Consent refresh or presentation failed: \(error.localizedDescription) — will retry on next launch")
            }

            self.isGathering = false
            let canRequest = ConsentInformation.shared.canRequestAds
            let callbacks = self.pendingCallbacks
            self.pendingCallbacks = []
            for callback in callbacks {
                callback(canRequest)
            }
        }
    }

    /// User-initiated settings action for managing available privacy choices (e.g. in Settings tab).
    func presentPrivacyOptions(onUnavailable: @escaping () -> Void) {
        guard ConsentInformation.shared.privacyOptionsRequirementStatus == .required else {
            onUnavailable()
            return
        }
        let presentingVC = Self.topViewController()
        Task { @MainActor in
            do {
                try await ConsentForm.presentPrivacyOptionsForm(from: presentingVC)
            } catch {
                Logger.shared.i("AdConsent", "Privacy options unavailable: \(error.localizedDescription)")
                onUnavailable()
            }
        }
    }

    /// The topmost visible view controller for presenting consent modals cleanly.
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
