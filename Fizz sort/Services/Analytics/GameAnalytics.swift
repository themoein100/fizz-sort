//
//  GameAnalytics.swift
//  Fizz sort
//

import Foundation
import StoreKit
import FirebaseAnalytics
import FirebaseCore

/// The app's one way in to Firebase Analytics.
///
/// Scenes and services report what happened in game terms; event names,
/// parameter names and the bookkeeping for one attempt at a level live here,
/// so the numbers in the console always mean the same thing.
///
/// Nothing here identifies a player: no account, no name, no advertising ID.
/// Firebase's own app-instance ID is what ties a session together.
final class GameAnalytics {

    static let shared = GameAnalytics()

    private init() {}

    private var isConfigured = false

    // MARK: - Bootstrap

    /// Call first thing at launch: `first_open` and `session_start` are only
    /// counted once Firebase is configured.
    ///
    /// Debug builds stay silent so development never skews the real numbers.
    /// Launch with `-FIRDebugEnabled` to see a debug build in DebugView.
    func configure() {
        guard !isConfigured else { return }
        guard Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil else {
            Logger.shared.e("Analytics", "GoogleService-Info.plist missing — analytics is off")
            return
        }
        FirebaseApp.configure()
        isConfigured = true

        #if DEBUG
        let collects = ProcessInfo.processInfo.arguments.contains("-FIRDebugEnabled")
        #else
        let collects = true
        #endif
        Analytics.setAnalyticsCollectionEnabled(collects)
        Logger.shared.i("Analytics", "Firebase configured, collecting: \(collects)")
    }

    private func log(_ name: String, _ parameters: [String: Any] = [:]) {
        guard isConfigured else { return }
        Analytics.logEvent(name, parameters: parameters)
        Logger.shared.d("Analytics", "\(name) \(parameters)")
    }

    // MARK: - Play session

    /// One stretch with the game on screen. Firebase measures its own sessions
    /// (`session_start`, engagement time); this adds what happened inside one.
    private struct PlaySession {
        let startedAt = Date()
        var levelsStarted = 0
        var levelsWon = 0
        var levelsQuit = 0
        var coinsEarned = 0
        var coinsSpent = 0
        var adsShown = 0
        var rewardedWatched = 0
        var lastScreen = ""
    }

    private var playSession: PlaySession?
    private var currentScreen = ""

    func appBecameActive() {
        guard playSession == nil else { return }
        playSession = PlaySession()
        playSession?.lastScreen = currentScreen
        refreshUserProperties()
    }

    func appEnteredBackground() {
        guard let play = playSession else { return }
        playSession = nil
        var parameters: [String: Any] = [
            "duration_sec": Int(Date().timeIntervalSince(play.startedAt)),
            "levels_started": play.levelsStarted,
            "levels_won": play.levelsWon,
            "levels_quit": play.levelsQuit,
            "coins_earned": play.coinsEarned,
            "coins_spent": play.coinsSpent,
            "ads_shown": play.adsShown,
            "rewarded_watched": play.rewardedWatched,
            "last_screen": play.lastScreen
        ]
        // Which level the player walked away from, when they left mid-board.
        if let attempt { parameters["open_level"] = attempt.levelName }
        log("play_session_end", parameters)
        refreshUserProperties()
    }

    // MARK: - Screens

    /// SpriteKit swaps scenes inside one view controller, so Firebase cannot
    /// see screen changes by itself; every scene reports its own.
    func screen(_ name: String) {
        guard name != currentScreen else { return }
        currentScreen = name
        playSession?.lastScreen = name
        log(AnalyticsEventScreenView, [
            AnalyticsParameterScreenName: name,
            AnalyticsParameterScreenClass: name
        ])
    }

    // MARK: - Levels

    /// One attempt at one board, from the board appearing to win or quit.
    private struct Attempt {
        let mode: String
        let number: Int
        let levelName: String
        var hints = 0
        var undos = 0
        var extraBottles = 0
        var restarts = 0
        var rescues = 0
        /// Time spent before the last restart, which resets the level clock.
        var earlierSeconds = 0
    }

    private var attempt: Attempt?

    private func levelParameters(_ attempt: Attempt) -> [String: Any] {
        [
            AnalyticsParameterLevelName: attempt.levelName,
            "game_mode": attempt.mode,
            "level_number": attempt.number
        ]
    }

    func levelStarted(number: Int, mode: GameMode, masterChapter: Int?) {
        let modeName = masterChapter.map { "master_\($0)" } ?? "\(mode)"
        let new = Attempt(mode: modeName, number: number, levelName: "\(modeName)_\(number)")
        attempt = new
        playSession?.levelsStarted += 1
        log(AnalyticsEventLevelStart, levelParameters(new))
    }

    func levelWon(session: GameSession, isFirstWin: Bool) {
        playSession?.levelsWon += 1
        endLevel(session: session, result: "win", extra: [
            "stars": session.stars,
            "first_win": isFirstWin ? 1 : 0
        ])
        refreshUserProperties()
    }

    /// Does nothing when the level is already over, so every route back to the
    /// map can call it.
    func levelQuit(session: GameSession?) {
        guard attempt != nil, let session else { return }
        playSession?.levelsQuit += 1
        endLevel(session: session, result: "quit", extra: [:])
    }

    private func endLevel(session: GameSession, result: String, extra: [String: Any]) {
        guard let finished = attempt else { return }
        attempt = nil
        var parameters = levelParameters(finished)
        parameters[AnalyticsParameterSuccess] = result == "win" ? 1 : 0
        parameters["result"] = result
        parameters["duration_sec"] = Int(session.elapsedTime)
        parameters["total_sec"] = finished.earlierSeconds + Int(session.elapsedTime)
        parameters["moves"] = session.totalMoves
        if let par = session.parMoves { parameters["par_moves"] = par }
        parameters["hints_used"] = finished.hints
        parameters["undos_used"] = finished.undos
        parameters["extra_bottles"] = finished.extraBottles
        parameters["restarts"] = finished.restarts
        parameters["rescues"] = finished.rescues
        parameters.merge(extra) { _, new in new }
        log(AnalyticsEventLevelEnd, parameters)
    }

    /// Call before the session resets itself.
    func levelRestarted(session: GameSession) {
        attempt?.restarts += 1
        attempt?.earlierSeconds += Int(session.elapsedTime)
        guard let attempt else { return }
        var parameters = levelParameters(attempt)
        parameters["moves"] = session.totalMoves
        log("level_restart", parameters)
    }

    /// The game repaired a dead-end board by itself.
    func boardRescued() {
        attempt?.rescues += 1
        guard let attempt else { return }
        log("board_rescue", levelParameters(attempt))
    }

    func tutorialStarted() {
        log(AnalyticsEventTutorialBegin)
    }

    func tutorialEnded(completed: Bool) {
        log(completed ? AnalyticsEventTutorialComplete : "tutorial_skip")
    }

    // MARK: - Economy

    func actionBought(_ action: PurchasableAction) {
        switch action {
        case .hint:        attempt?.hints += 1
        case .undo:        attempt?.undos += 1
        case .extraBottle: attempt?.extraBottles += 1
        }
        coinsSpent(action.cost, on: action.title.lowercased())
    }

    func coinsSpent(_ amount: Int, on item: String) {
        playSession?.coinsSpent += amount
        var parameters: [String: Any] = [
            AnalyticsParameterItemName: item,
            AnalyticsParameterVirtualCurrencyName: "coins",
            AnalyticsParameterValue: amount,
            "coins_left": EconomyStore.shared.coins
        ]
        if let attempt { parameters[AnalyticsParameterLevelName] = attempt.levelName }
        log(AnalyticsEventSpendVirtualCurrency, parameters)
    }

    func coinsEarned(_ amount: Int, from source: String) {
        guard amount > 0 else { return }
        playSession?.coinsEarned += amount
        log(AnalyticsEventEarnVirtualCurrency, [
            AnalyticsParameterVirtualCurrencyName: "coins",
            AnalyticsParameterValue: amount,
            "earn_source": source
        ])
    }

    /// The player wanted something they could not pay for.
    func coinsShort(for action: PurchasableAction) {
        var parameters: [String: Any] = [
            AnalyticsParameterItemName: action.title.lowercased(),
            "coins_left": EconomyStore.shared.coins
        ]
        if let attempt { parameters[AnalyticsParameterLevelName] = attempt.levelName }
        log("coins_short", parameters)
    }

    func purchaseCompleted(_ transaction: Transaction) {
        guard isConfigured else { return }
        Analytics.logTransaction(transaction)
    }

    // MARK: - Ads

    enum AdKind: String {
        case appOpen = "app_open"
        case rewarded
        case interstitial
    }

    /// The `game_` prefix keeps these apart from the `ad_*` events AdMob sends
    /// by itself once it is linked to the Firebase project.
    func adShown(_ kind: AdKind) {
        playSession?.adsShown += 1
        log("game_ad_show", ["ad_kind": kind.rawValue, "from_screen": currentScreen])
    }

    func adClicked(_ kind: AdKind) {
        log("game_ad_click", ["ad_kind": kind.rawValue])
    }

    func adFailed(_ kind: AdKind, stage: String, error: Error) {
        log("game_ad_fail", [
            "ad_kind": kind.rawValue,
            "stage": stage,
            "error_code": (error as NSError).code
        ])
    }

    func adRewardEarned() {
        playSession?.rewardedWatched += 1
        log("game_ad_reward", ["ad_kind": AdKind.rewarded.rawValue])
    }

    func adRevenue(_ kind: AdKind, value: Double, currency: String) {
        log("game_ad_revenue", [
            "ad_kind": kind.rawValue,
            AnalyticsParameterValue: value,
            AnalyticsParameterCurrency: currency
        ])
    }

    // MARK: - Everything else

    func shopOpened() { log("shop_open") }

    func settingChanged(_ name: String, isOn: Bool) {
        log("setting_change", ["setting": name, "enabled": isOn ? 1 : 0])
    }

    func rateTapped() { log("rate_tap") }

    func shareTapped() {
        log(AnalyticsEventShare, [AnalyticsParameterContentType: "app"])
    }

    func pushPermissionAnswered(granted: Bool) {
        log("push_permission", ["granted": granted ? 1 : 0])
        refreshUserProperties()
    }

    func pushOpened() { log("push_open") }

    func updatePrompt(_ action: String, isForced: Bool) {
        log("update_prompt", ["action": action, "forced": isForced ? 1 : 0])
    }

    // MARK: - User properties

    /// Where the player stands, for splitting any report into beginners and
    /// veterans, payers and non-payers.
    private func refreshUserProperties() {
        guard isConfigured else { return }
        let progress = ProgressStore.shared
        let economy = EconomyStore.shared
        let values: [String: String] = [
            "classic_level": String(progress.currentLevel(forMode: .classic)),
            "total_stars": String(progress.totalStars),
            "coins": String(economy.coins),
            "hearts": String(economy.hearts),
            "push_enabled": PushNotificationManager.shared.isEnabled ? "yes" : "no",
            "no_ads": UserDefaults.standard.bool(forKey: "fizz.iap.noAdsPurchased") ? "yes" : "no"
        ]
        for (name, value) in values {
            Analytics.setUserProperty(value, forName: name)
        }
    }
}
