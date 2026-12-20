//
//  ProgressStore.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import Foundation

/// Contract defining all progress storage, retrieval, and preference operations.
protocol ProgressManaging: AnyObject, Sendable {
    var hasSeenTutorial: Bool { get set }
    func hasSeenMasterTutorial(chapter: Int) -> Bool
    func setHasSeenMasterTutorial(_ value: Bool, chapter: Int)
    var hapticsEnabled: Bool { get set }
    var sfxEnabled: Bool { get set }
    var musicEnabled: Bool { get set }
    var colorAssistEnabled: Bool { get set }
    var reducedMotionEnabled: Bool { get set }

    var totalStars: Int { get }

    func currentLevel(forMode mode: GameMode) -> Int
    func setCurrentLevel(_ level: Int, forMode mode: GameMode)

    func lastPlayedLevel(forMode mode: GameMode) -> Int
    func setLastPlayedLevel(_ level: Int, forMode mode: GameMode)

    func stars(forLevel level: Int, mode: GameMode) -> Int
    func recordCompletion(level: Int, stars: Int, mode: GameMode)
    func unlockedLevel(forMode mode: GameMode) -> Int

    func isChapterUnlocked(mode: GameMode) -> Bool
    func unlockChapter(mode: GameMode) -> Bool

    func masterStars(forLevel level: Int, chapter: Int) -> Int
    func recordMasterCompletion(level: Int, stars: Int, chapter: Int)
    func unlockedMasterLevel(chapter: Int) -> Int
    func totalMasterStars(chapter: Int) -> Int

    func resetAllProgress()
}

/// High-performance thread-safe progress and settings store with in-memory caching.
/// Eliminates repeated disk plist reads during frame renders and HUD refreshes.
final class ProgressStore: ProgressManaging, @unchecked Sendable {
    static let shared = ProgressStore()

    static let didUpdateProgressNotification = Notification.Name("fizz.progress.didUpdate")

    private let classicCurrentKey  = "fizz.progress.currentLevel"
    private let classicStarsKey    = "fizz.progress.stars"
    private let tutorialKey        = "fizz.progress.hasSeenTutorial"
    private let hapticsKey         = "fizz.preferences.hapticsEnabled"
    private let sfxKey             = "fizz.preferences.sfxEnabled"
    private let musicKey           = "fizz.preferences.musicEnabled"
    private let colorAssistKey     = "fizz.preferences.colorAssistEnabled"
    private let reducedMotionKey   = "fizz.preferences.reducedMotionEnabled"
    private let unlockedChaptersKey = "fizz.progress.unlockedChapters"

    static let defaultUnlockedChapters: Set<Int> = [0] // Only the 1st chapter (Classic) open by default!
    static let chapterUnlockCoinCost: Int = 1000

    /// Returns high coin unlock requirement for each locked chapter
    static func chapterUnlockCoinCost(for mode: GameMode) -> Int {
        max(1000, 500 + mode.rawValue * 500)
    }

    private let defaults = UserDefaults.standard
    private let lock = NSLock()

    // In-memory caches for O(1) instantaneous access
    private var starsCache: [String: [String: Int]] = [:]
    private var currentLevelCache: [String: Int] = [:]
    private var lastPlayedCache: [String: Int] = [:]
    private var preferencesCache: [String: Any] = [:]
    private var _unlockedChapters: Set<Int> = [0]
    private var chaptersBeingUnlocked: Set<Int> = []
    private var cachedTotalStars: Int = 0

    private init() {
        warmCache()
    }

    private func warmCache() {
        lock.lock()
        defer { lock.unlock() }

        // Cache preferences
        preferencesCache[tutorialKey] = defaults.bool(forKey: tutorialKey)
        preferencesCache[hapticsKey] = defaults.object(forKey: hapticsKey) as? Bool ?? true
        preferencesCache[sfxKey] = defaults.object(forKey: sfxKey) as? Bool ?? true
        preferencesCache[musicKey] = defaults.object(forKey: musicKey) as? Bool ?? true
        preferencesCache[colorAssistKey] = defaults.bool(forKey: colorAssistKey)
        preferencesCache[reducedMotionKey] = defaults.bool(forKey: reducedMotionKey)

        if let saved = defaults.array(forKey: unlockedChaptersKey) as? [Int] {
            _unlockedChapters = Set(saved).union(Self.defaultUnlockedChapters)
        } else {
            _unlockedChapters = Self.defaultUnlockedChapters
        }

        var total = 0

        // Cache mode progress & stars
        for mode in GameMode.allCases {
            let curKey = (mode == .classic) ? classicCurrentKey : mode.currentLevelKey
            let starsKey = (mode == .classic) ? classicStarsKey : mode.starsKey
            let lastKey = mode.lastPlayedLevelKey

            currentLevelCache[curKey] = max(1, defaults.integer(forKey: curKey))
            lastPlayedCache[lastKey] = defaults.integer(forKey: lastKey)

            let table = defaults.dictionary(forKey: starsKey) as? [String: Int] ?? [:]
            starsCache[starsKey] = table
            total += table.values.reduce(0, +)
        }

        // Cache master mode progress & stars
        for ch in 1...3 {
            let sKey = masterStarsKey(chapter: ch)
            let cKey = masterCurrentKey(chapter: ch)
            let table = defaults.dictionary(forKey: sKey) as? [String: Int] ?? [:]
            starsCache[sKey] = table
            currentLevelCache[cKey] = max(1, defaults.integer(forKey: cKey))
            total += table.values.reduce(0, +)
        }

        cachedTotalStars = total
    }

    // MARK: - Tutorial

    var hasSeenTutorial: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return preferencesCache[tutorialKey] as? Bool ?? false
        }
        set {
            lock.lock()
            preferencesCache[tutorialKey] = newValue
            lock.unlock()
            defaults.set(newValue, forKey: tutorialKey)
        }
    }

    private let masterTutorialKeyPrefix = "fizz.progress.hasSeenMasterTutorial_ch"

    func hasSeenMasterTutorial(chapter: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let key = masterTutorialKeyPrefix + "\(chapter)"
        return preferencesCache[key] as? Bool ?? false
    }

    func setHasSeenMasterTutorial(_ value: Bool, chapter: Int) {
        lock.lock()
        let key = masterTutorialKeyPrefix + "\(chapter)"
        preferencesCache[key] = value
        lock.unlock()
        defaults.set(value, forKey: key)
    }

    // MARK: - Game preferences

    var hapticsEnabled: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return preferencesCache[hapticsKey] as? Bool ?? true
        }
        set {
            lock.lock()
            preferencesCache[hapticsKey] = newValue
            lock.unlock()
            defaults.set(newValue, forKey: hapticsKey)
        }
    }

    var sfxEnabled: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return preferencesCache[sfxKey] as? Bool ?? true
        }
        set {
            lock.lock()
            preferencesCache[sfxKey] = newValue
            lock.unlock()
            defaults.set(newValue, forKey: sfxKey)
        }
    }

    var musicEnabled: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return preferencesCache[musicKey] as? Bool ?? true
        }
        set {
            lock.lock()
            preferencesCache[musicKey] = newValue
            lock.unlock()
            defaults.set(newValue, forKey: musicKey)
        }
    }

    var colorAssistEnabled: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return preferencesCache[colorAssistKey] as? Bool ?? false
        }
        set {
            lock.lock()
            preferencesCache[colorAssistKey] = newValue
            lock.unlock()
            defaults.set(newValue, forKey: colorAssistKey)
        }
    }

    var reducedMotionEnabled: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return preferencesCache[reducedMotionKey] as? Bool ?? false
        }
        set {
            lock.lock()
            preferencesCache[reducedMotionKey] = newValue
            lock.unlock()
            defaults.set(newValue, forKey: reducedMotionKey)
        }
    }

    // MARK: - Complete Reset

    func resetAllProgress() {
        lock.lock()
        for mode in GameMode.allCases {
            let curKey = (mode == .classic) ? classicCurrentKey : mode.currentLevelKey
            let starsKey = (mode == .classic) ? classicStarsKey : mode.starsKey
            defaults.removeObject(forKey: curKey)
            defaults.removeObject(forKey: starsKey)
            defaults.removeObject(forKey: mode.lastPlayedLevelKey)
        }
        for ch in 1...3 {
            defaults.removeObject(forKey: masterStarsKey(chapter: ch))
            defaults.removeObject(forKey: masterCurrentKey(chapter: ch))
            defaults.removeObject(forKey: masterTutorialKeyPrefix + "\(ch)")
        }
        defaults.removeObject(forKey: tutorialKey)
        defaults.synchronize()

        starsCache.removeAll()
        currentLevelCache.removeAll()
        lastPlayedCache.removeAll()
        cachedTotalStars = 0
        lock.unlock()

        warmCache()

        NotificationCenter.default.post(name: Self.didUpdateProgressNotification, object: self)

        Task { @MainActor in
            GameCenterManager.shared.syncTotalStars()
        }
    }

    // MARK: - Per-mode Progress

    func currentLevel(forMode mode: GameMode) -> Int {
        let key = (mode == .classic) ? classicCurrentKey : mode.currentLevelKey
        lock.lock()
        defer { lock.unlock() }
        return currentLevelCache[key] ?? 1
    }

    func setCurrentLevel(_ level: Int, forMode mode: GameMode) {
        let key = (mode == .classic) ? classicCurrentKey : mode.currentLevelKey
        let val = max(1, level)
        lock.lock()
        currentLevelCache[key] = val
        lock.unlock()
        defaults.set(val, forKey: key)
    }

    func lastPlayedLevel(forMode mode: GameMode) -> Int {
        let key = mode.lastPlayedLevelKey
        lock.lock()
        let val = lastPlayedCache[key] ?? 0
        let fallback = currentLevelCache[(mode == .classic) ? classicCurrentKey : mode.currentLevelKey] ?? 1
        lock.unlock()
        return val > 0 ? val : fallback
    }

    func setLastPlayedLevel(_ level: Int, forMode mode: GameMode) {
        let val = max(1, level)
        lock.lock()
        lastPlayedCache[mode.lastPlayedLevelKey] = val
        lock.unlock()
        defaults.set(val, forKey: mode.lastPlayedLevelKey)
    }

    func stars(forLevel level: Int, mode: GameMode) -> Int {
        let key = (mode == .classic) ? classicStarsKey : mode.starsKey
        lock.lock()
        defer { lock.unlock() }
        return starsCache[key]?[String(level)] ?? 0
    }

    func recordCompletion(level: Int, stars: Int, mode: GameMode) {
        let starsKey = (mode == .classic) ? classicStarsKey : mode.starsKey
        let levelKey = String(level)

        lock.lock()
        var table = starsCache[starsKey] ?? [:]
        let previous = table[levelKey] ?? 0
        let newStars = max(previous, stars)
        table[levelKey] = newStars
        starsCache[starsKey] = table

        if newStars > previous {
            cachedTotalStars += (newStars - previous)
        }

        let curKey = (mode == .classic) ? classicCurrentKey : mode.currentLevelKey
        let cur = currentLevelCache[curKey] ?? 1
        if level >= cur {
            currentLevelCache[curKey] = level + 1
            defaults.set(level + 1, forKey: curKey)
        }
        lastPlayedCache[mode.lastPlayedLevelKey] = level + 1
        defaults.set(level + 1, forKey: mode.lastPlayedLevelKey)
        lock.unlock()

        defaults.set(table, forKey: starsKey)

        NotificationCenter.default.post(name: Self.didUpdateProgressNotification, object: self)

        Task { @MainActor in
            GameCenterManager.shared.syncTotalStars()
            GameCenterManager.shared.syncAchievements()
        }
    }

    func unlockedLevel(forMode mode: GameMode) -> Int {
        #if DEBUG
        return LevelGenerator.levelsPerChapter
        #else
        var next = 1
        while next <= LevelGenerator.levelsPerChapter, stars(forLevel: next, mode: mode) > 0 {
            next += 1
        }
        return next
        #endif
    }

    func isChapterUnlocked(mode: GameMode) -> Bool {
        lock.lock(); defer { lock.unlock() }
        if mode == .classic { return true }
        return _unlockedChapters.contains(mode.rawValue)
    }

    func unlockChapter(mode: GameMode) -> Bool {
        lock.lock()
        if _unlockedChapters.contains(mode.rawValue) {
            lock.unlock()
            return true
        }
        guard chaptersBeingUnlocked.insert(mode.rawValue).inserted else {
            lock.unlock()
            return false
        }
        lock.unlock()

        let cost = Self.chapterUnlockCoinCost(for: mode)
        guard EconomyStore.shared.spendCoins(cost) else {
            lock.lock()
            chaptersBeingUnlocked.remove(mode.rawValue)
            lock.unlock()
            return false
        }

        lock.lock()
        chaptersBeingUnlocked.remove(mode.rawValue)
        _unlockedChapters.insert(mode.rawValue)
        let list = Array(_unlockedChapters)
        lock.unlock()

        defaults.set(list, forKey: unlockedChaptersKey)
        GameAnalytics.shared.coinsSpent(cost, on: "chapter_\(mode)")
        NotificationCenter.default.post(name: Self.didUpdateProgressNotification, object: self)
        return true
    }

    // MARK: - Legacy API (Classic mode shortcuts)

    var currentLevel: Int {
        get { currentLevel(forMode: .classic) }
        set { setCurrentLevel(newValue, forMode: .classic) }
    }

    var lastPlayedLevel: Int {
        get { lastPlayedLevel(forMode: .classic) }
        set { setLastPlayedLevel(newValue, forMode: .classic) }
    }

    func stars(forLevel level: Int) -> Int {
        stars(forLevel: level, mode: .classic)
    }

    func recordCompletion(level: Int, stars: Int) {
        recordCompletion(level: level, stars: stars, mode: .classic)
    }

    // MARK: - Aggregates

    var totalStars: Int {
        lock.lock()
        defer { lock.unlock() }
        return cachedTotalStars
    }

    // MARK: - Master Recipe Challenge Progress

    private func masterStarsKey(chapter: Int) -> String {
        "fizz.progress.master.stars.ch\(chapter)"
    }

    private func masterCurrentKey(chapter: Int) -> String {
        "fizz.progress.master.current.ch\(chapter)"
    }

    func masterStars(forLevel level: Int, chapter: Int) -> Int {
        let key = masterStarsKey(chapter: chapter)
        lock.lock()
        defer { lock.unlock() }
        return starsCache[key]?[String(level)] ?? 0
    }

    func recordMasterCompletion(level: Int, stars: Int, chapter: Int) {
        let starsKey = masterStarsKey(chapter: chapter)
        let curKey = masterCurrentKey(chapter: chapter)
        let levelKey = String(level)

        lock.lock()
        var table = starsCache[starsKey] ?? [:]
        let previous = table[levelKey] ?? 0
        let newStars = max(previous, stars)
        table[levelKey] = newStars
        starsCache[starsKey] = table

        if newStars > previous {
            cachedTotalStars += (newStars - previous)
        }

        let cur = currentLevelCache[curKey] ?? 1
        if level >= cur {
            currentLevelCache[curKey] = level + 1
            defaults.set(level + 1, forKey: curKey)
        }
        lock.unlock()

        defaults.set(table, forKey: starsKey)

        NotificationCenter.default.post(name: Self.didUpdateProgressNotification, object: self)

        Task { @MainActor in
            GameCenterManager.shared.syncTotalStars()
            GameCenterManager.shared.syncAchievements()
        }
    }

    func unlockedMasterLevel(chapter: Int) -> Int {
        #if DEBUG
        return MasterLevelGenerator.levelsPerChapter
        #else
        if chapter == 2 {
            let ch1Stars = totalMasterStars(chapter: 1)
            guard ch1Stars >= 40 else { return 0 }
        }
        var next = 1
        while next <= MasterLevelGenerator.levelsPerChapter, masterStars(forLevel: next, chapter: chapter) > 0 {
            next += 1
        }
        return next
        #endif
    }

    func totalMasterStars(chapter: Int) -> Int {
        let key = masterStarsKey(chapter: chapter)
        lock.lock()
        defer { lock.unlock() }
        return starsCache[key]?.values.reduce(0, +) ?? 0
    }
}
