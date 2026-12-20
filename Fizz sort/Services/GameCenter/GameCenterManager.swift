//
//  GameCenterManager.swift
//  Fizz sort
//
//  Created by Moein on 26/08/2026.
//

import Foundation
import GameKit
import UIKit

// MARK: - Ranking Tiers (Categorized from Best to Novice)
enum RankingTier: String, CaseIterable, Sendable {
    case grandAlchemist   = "Grand Alchemist"
    case masterBrewer     = "Master Brewer"
    case diamondWizard    = "Diamond Wizard"
    case goldSorcerer     = "Gold Sorcerer"
    case silverApprentice = "Silver Apprentice"
    case bronzeNovice     = "Bronze Novice"

    var title: String { rawValue }

    var minStars: Int {
        switch self {
        case .grandAlchemist:   return 500
        case .masterBrewer:     return 250
        case .diamondWizard:    return 100
        case .goldSorcerer:     return 50
        case .silverApprentice: return 20
        case .bronzeNovice:     return 0
        }
    }

    var nextTier: RankingTier? {
        switch self {
        case .bronzeNovice:     return .silverApprentice
        case .silverApprentice: return .goldSorcerer
        case .goldSorcerer:     return .diamondWizard
        case .diamondWizard:    return .masterBrewer
        case .masterBrewer:     return .grandAlchemist
        case .grandAlchemist:   return nil
        }
    }

    var badgeSymbol: String {
        switch self {
        case .grandAlchemist:   return "crown.fill"
        case .masterBrewer:     return "trophy.fill"
        case .diamondWizard:    return "diamond.fill"
        case .goldSorcerer:     return "star.fill"
        case .silverApprentice: return "shield.fill"
        case .bronzeNovice:     return "sparkles"
        }
    }

    var colorHex: (r: CGFloat, g: CGFloat, b: CGFloat) {
        switch self {
        case .grandAlchemist:   return (1.00, 0.82, 0.18) // Pure Gold
        case .masterBrewer:     return (1.00, 0.45, 0.20) // Ruby Fire
        case .diamondWizard:    return (0.35, 0.85, 0.98) // Cyan Crystal
        case .goldSorcerer:     return (0.92, 0.74, 0.30) // Gold
        case .silverApprentice: return (0.80, 0.85, 0.92) // Silver
        case .bronzeNovice:     return (0.75, 0.58, 0.42) // Bronze
        }
    }

    static func tier(for stars: Int) -> RankingTier {
        if stars >= 500 { return .grandAlchemist }
        if stars >= 250 { return .masterBrewer }
        if stars >= 100 { return .diamondWizard }
        if stars >= 50  { return .goldSorcerer }
        if stars >= 20  { return .silverApprentice }
        return .bronzeNovice
    }
}

@MainActor
final class GameCenterManager: NSObject, GKGameCenterControllerDelegate {
    static let shared = GameCenterManager()

    // MARK: - Game Center Identifiers
    nonisolated static let totalStarsLeaderboardID = "fizz.leaderboard.total_stars"

    nonisolated static let achieveFirstBottle = "fizz.achievement.first_pour"
    nonisolated static let achieveStars50     = "fizz.achievement.stars_50"
    nonisolated static let achieveStars100    = "fizz.achievement.stars_100"
    nonisolated static let achieveStars250    = "fizz.achievement.stars_250"
    nonisolated static let achieveStars500    = "fizz.achievement.stars_500"
    nonisolated static let achieveMaster1     = "fizz.achievement.master_ch1"
    nonisolated static let achieveMaster2     = "fizz.achievement.master_ch2"

    // MARK: - State
    private(set) var isAuthenticated: Bool = false
    private(set) var localPlayerName: String = "Guest Player"
    private(set) var localPlayerAlias: String = "Guest"
    private(set) var localPlayerAvatar: UIImage?
    private(set) var localPlayerRank: Int?

    var currentTier: RankingTier {
        RankingTier.tier(for: ProgressStore.shared.totalStars)
    }

    var onAuthStateChanged: ((Bool) -> Void)?

    private override init() {
        super.init()
    }

    // MARK: - Authentication
    func authenticateLocalPlayer(presentingVC: UIViewController? = nil, completion: ((Bool) -> Void)? = nil) {
        let player = GKLocalPlayer.local
        player.authenticateHandler = { [weak self] authVC, error in
            guard let self = self else { return }

            if let authVC = authVC {
                let targetVC = presentingVC ?? UIApplication.shared.topMostViewController()
                targetVC?.present(authVC, animated: true)
                return
            }

            if player.isAuthenticated {
                self.isAuthenticated = true
                self.localPlayerName = player.displayName
                self.localPlayerAlias = player.alias

                player.loadPhoto(for: .small) { image, _ in
                    if let image = image {
                        Task { @MainActor in
                            GameCenterManager.shared.localPlayerAvatar = image
                            GameCenterManager.shared.onAuthStateChanged?(true)
                        }
                    }
                }

                self.syncTotalStars()
                self.syncAchievements()
                self.onAuthStateChanged?(true)
                completion?(true)
            } else {
                self.isAuthenticated = false
                self.localPlayerName = "Guest Player"
                self.localPlayerAlias = "Guest"
                self.localPlayerAvatar = nil
                self.onAuthStateChanged?(false)
                completion?(false)
            }
        }
    }

    // MARK: - Leaderboard Submission
    func syncTotalStars() {
        let stars = ProgressStore.shared.totalStars
        submitScore(stars: stars)
    }

    func submitScore(stars: Int, leaderboardID: String = totalStarsLeaderboardID) {
        guard GKLocalPlayer.local.isAuthenticated else { return }

        GKLeaderboard.submitScore(stars, context: 0, player: GKLocalPlayer.local,
                                  leaderboardIDs: [leaderboardID]) { [weak self] error in
            if let error = error {
                Logger.shared.w("GameCenter", "submitScore error: \(error.localizedDescription)")
            } else {
                Task { @MainActor in
                    self?.fetchLeaderboardRank()
                }
            }
        }
    }

    func fetchLeaderboardRank(completion: ((Int?) -> Void)? = nil) {
        guard GKLocalPlayer.local.isAuthenticated else {
            completion?(nil)
            return
        }

        GKLeaderboard.loadLeaderboards(IDs: [Self.totalStarsLeaderboardID]) { [weak self] leaderboards, error in
            guard let lb = leaderboards?.first else {
                Task { @MainActor in
                    completion?(nil)
                }
                return
            }
            lb.loadEntries(for: [GKLocalPlayer.local], timeScope: .allTime) { localEntry, _, _ in
                Task { @MainActor in
                    if let entry = localEntry {
                        self?.localPlayerRank = entry.rank
                    }
                    completion?(self?.localPlayerRank)
                }
            }
        }
    }

    // MARK: - Achievements
    func reportAchievement(identifier: String, percentComplete: Double) {
        guard GKLocalPlayer.local.isAuthenticated else { return }

        let achievement = GKAchievement(identifier: identifier)
        achievement.percentComplete = min(100.0, max(0.0, percentComplete))
        achievement.showsCompletionBanner = true

        GKAchievement.report([achievement]) { error in
            if let error = error {
                Logger.shared.w("GameCenter", "reportAchievement error: \(error.localizedDescription)")
            }
        }
    }

    func syncAchievements() {
        guard GKLocalPlayer.local.isAuthenticated else { return }
        let total = ProgressStore.shared.totalStars
        let totalMaster1 = ProgressStore.shared.totalMasterStars(chapter: 1)
        let totalMaster2 = ProgressStore.shared.totalMasterStars(chapter: 2)

        if total > 0 {
            reportAchievement(identifier: Self.achieveFirstBottle, percentComplete: 100.0)
        }
        reportAchievement(identifier: Self.achieveStars50, percentComplete: min(100.0, Double(total) / 50.0 * 100.0))
        reportAchievement(identifier: Self.achieveStars100, percentComplete: min(100.0, Double(total) / 100.0 * 100.0))
        reportAchievement(identifier: Self.achieveStars250, percentComplete: min(100.0, Double(total) / 250.0 * 100.0))
        reportAchievement(identifier: Self.achieveStars500, percentComplete: min(100.0, Double(total) / 500.0 * 100.0))

        if totalMaster1 >= 40 {
            reportAchievement(identifier: Self.achieveMaster1, percentComplete: min(100.0, Double(totalMaster1) / 40.0 * 100.0))
        }
        if totalMaster2 >= 40 {
            reportAchievement(identifier: Self.achieveMaster2, percentComplete: min(100.0, Double(totalMaster2) / 40.0 * 100.0))
        }
    }

    // MARK: - UI Presentation
    func showLeaderboards(from presentingVC: UIViewController? = nil) {
        guard let vc = presentingVC ?? UIApplication.shared.topMostViewController() else { return }
        let gcVC = GKGameCenterViewController(state: .leaderboards)
        gcVC.gameCenterDelegate = self
        vc.present(gcVC, animated: true)
    }

    func showAchievements(from presentingVC: UIViewController? = nil) {
        guard let vc = presentingVC ?? UIApplication.shared.topMostViewController() else { return }
        let gcVC = GKGameCenterViewController(state: .achievements)
        gcVC.gameCenterDelegate = self
        vc.present(gcVC, animated: true)
    }

    func showDashboard(from presentingVC: UIViewController? = nil) {
        guard let vc = presentingVC ?? UIApplication.shared.topMostViewController() else { return }
        let gcVC = GKGameCenterViewController(state: .dashboard)
        gcVC.gameCenterDelegate = self
        vc.present(gcVC, animated: true)
    }

    // MARK: - GKGameCenterControllerDelegate
    nonisolated func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        Task { @MainActor in
            gameCenterViewController.dismiss(animated: true)
        }
    }
}

// MARK: - Topmost ViewController Helper
extension UIApplication {
    func topMostViewController(base: UIViewController? = nil) -> UIViewController? {
        let baseVC = base ?? connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?
            .rootViewController

        if let nav = baseVC as? UINavigationController {
            return topMostViewController(base: nav.visibleViewController)
        }
        if let tab = baseVC as? UITabBarController {
            return topMostViewController(base: tab.selectedViewController)
        }
        if let presented = baseVC?.presentedViewController {
            return topMostViewController(base: presented)
        }
        return baseVC
    }
}
