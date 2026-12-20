//
//  AppUpdatePrompt.swift
//  Fizz sort
//

import UIKit

/// Tells the player a newer version has been published, and sends them to the
/// App Store.
///
/// What counts as "newer", and whether the prompt can be dismissed at all, is
/// decided by `RemoteConfigManager` from values the owner sets in the Telegram
/// panel — this type only presents the result.
///
/// The game is a SpriteKit scene rather than a view hierarchy, so this is an
/// alert rather than the styled sheet the SwiftUI apps use. A forced update
/// gets no cancel action, which is what makes an alert non-dismissible.
@MainActor
enum AppUpdatePrompt {

    /// Guards against a second alert while the first is still on screen — the
    /// config is refetched on every foreground, and each answer re-evaluates.
    private static var isShowing = false

    /// Presents the prompt if the config says one is due. Safe to call often;
    /// it does nothing when no update is required.
    static func presentIfNeeded(from presenter: UIViewController) {
        let config = RemoteConfigManager.shared
        guard config.isUpdateRequired, !isShowing else { return }
        guard presenter.presentedViewController == nil else { return }

        let isForced = config.isForceUpdateEnabled
        let alert = UIAlertController(
            title: "نسخهٔ جدید Fizz Sort",
            message: isForced
                ? "برای ادامهٔ بازی باید به نسخهٔ \(config.latestVersion) بروزرسانی کنی."
                : "نسخهٔ \(config.latestVersion) منتشر شد، با بهبودها و قابلیت‌های تازه.",
            preferredStyle: .alert
        )

        alert.addAction(UIAlertAction(title: "بروزرسانی", style: .default) { _ in
            isShowing = false
            GameAnalytics.shared.updatePrompt("update", isForced: isForced)
            openStore(config.appStoreURL)
            // A forced update must not leave the player in the game, so the
            // prompt comes straight back if they return without updating.
            if isForced {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    presentIfNeeded(from: presenter)
                }
            }
        })

        // The snooze lengths are deliberately absent from the labels: naming them
        // invites the player to pick the longer one rather than to update.
        if !isForced {
            alert.addAction(UIAlertAction(title: "بعداً یادآوری کن", style: .default) { _ in
                isShowing = false
                GameAnalytics.shared.updatePrompt("later", isForced: false)
                RemoteConfigManager.shared.snoozeUpdate(days: 3)
            })
            alert.addAction(UIAlertAction(title: "الان نه", style: .cancel) { _ in
                isShowing = false
                GameAnalytics.shared.updatePrompt("later", isForced: false)
                RemoteConfigManager.shared.snoozeUpdate(days: 2)
            })
        }

        isShowing = true
        GameAnalytics.shared.updatePrompt("shown", isForced: isForced)
        presenter.present(alert, animated: true)
    }

    /// A store link that never arrived, or arrived malformed, must not strand a
    /// forced update with a dead button — the App Store search page is the
    /// fallback so there is always somewhere to go.
    private static func openStore(_ urlString: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = URL(string: trimmed).flatMap { $0.scheme?.hasPrefix("http") == true ? $0 : nil }
            ?? URL(string: "https://apps.apple.com/")
        guard let url else { return }
        UIApplication.shared.open(url)
    }
}
