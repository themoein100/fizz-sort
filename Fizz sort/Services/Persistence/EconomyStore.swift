//
//  EconomyStore.swift
//  Fizz sort
//

import Foundation

/// Small, deliberate coin rewards for a newly improved level result.
///
/// Normal levels only pay one coin when they are perfected. Master levels are
/// harder boards, so they pay one coin at two stars and two coins at three.
/// Nothing else pays coins.
struct CoinReward {
    static func coins(stars: Int, isMaster: Bool) -> Int {
        if isMaster {
            switch stars {
            case 3: return 2
            case 2: return 1
            default: return 0
            }
        }
        if stars == 3 { return 1 }
        return 0
    }
}

/// Cost of each in-game action
struct ActionCost {
    static let hint: Int = 8
    static let undo: Int = 3
    static let extraBottle: Int = 12
}

/// The three moves a player can buy during a level.
///
/// The button that spends the coins, the price printed on it, and the card
/// that appears when the purse is empty all read this, so a price can never be
/// advertised in one place and charged in another.
enum PurchasableAction: CaseIterable {
    case undo
    case hint
    case extraBottle

    var cost: Int {
        switch self {
        case .undo:        return ActionCost.undo
        case .hint:        return ActionCost.hint
        case .extraBottle: return ActionCost.extraBottle
        }
    }

    /// Button caption, and the name the out-of-coins card calls it by.
    var title: String {
        switch self {
        case .undo:        return "UNDO"
        case .hint:        return "HINT"
        case .extraBottle: return "BOTTLE"
        }
    }

    /// What the action does, for the card that has to explain itself.
    var explanation: String {
        switch self {
        case .undo:        return "takes back your last pour"
        case .hint:        return "shows you a pour that works"
        case .extraBottle: return "adds one empty bottle to the board"
        }
    }

    var symbol: String {
        switch self {
        case .undo:        return "arrow.uturn.backward"
        case .hint:        return "lightbulb.fill"
        case .extraBottle: return "plus"
        }
    }

    var isAffordable: Bool {
        EconomyStore.shared.coins >= cost
    }
}

/// Thread-safe store for the Economy layer: coins, hearts, and performance stats.
final class EconomyStore: @unchecked Sendable {
    static let shared = EconomyStore()

    static let didUpdateNotification = Notification.Name("fizz.economy.didUpdate")

    private let coinsKey           = "fizz.economy.coins"
    private let fulfilledTransactionsKey = "fizz.iap.fulfilledTransactionIDs"
    private let heartsKey          = "fizz.economy.hearts"
    private let totalWinsKey       = "fizz.economy.totalWins"
    private let winsToNextHeartKey = "fizz.economy.winsToNextHeart"

    private func normalStarKey(_ n: Int) -> String { "fizz.economy.normalStar\(n)" }
    private func masterStarKey(_ n: Int) -> String { "fizz.economy.masterStar\(n)" }

    static let maxHearts = 5

    private let lock = NSLock()
    private var _coins: Int = 0
    private var _hearts: Int = 5
    private var _totalWins: Int = 0
    private var _winsToNextHeart: Int = 5
    private var _normalStars: [Int: Int] = [1: 0, 2: 0, 3: 0]
    private var _masterStars: [Int: Int] = [1: 0, 2: 0, 3: 0]

    private let defaults = UserDefaults.standard

    private init() { warmCache() }

    private func warmCache() {
        lock.lock()
        defer { lock.unlock() }
        _coins  = defaults.integer(forKey: coinsKey)
        _hearts = defaults.object(forKey: heartsKey) as? Int ?? EconomyStore.maxHearts
        _hearts = max(0, min(EconomyStore.maxHearts, _hearts))
        _totalWins = defaults.integer(forKey: totalWinsKey)
        _winsToNextHeart = defaults.object(forKey: winsToNextHeartKey) as? Int ?? 5
        if _winsToNextHeart <= 0 || _winsToNextHeart > 5 { _winsToNextHeart = 5 }
        for n in 1...3 {
            _normalStars[n] = defaults.integer(forKey: normalStarKey(n))
            _masterStars[n] = defaults.integer(forKey: masterStarKey(n))
        }
    }

    var coins: Int {
        lock.lock(); defer { lock.unlock() }
        return _coins
    }

    var hearts: Int {
        lock.lock(); defer { lock.unlock() }
        return _hearts
    }

    var winsToNextHeart: Int {
        lock.lock(); defer { lock.unlock() }
        return _winsToNextHeart
    }

    func normalStarCount(_ stars: Int) -> Int {
        lock.lock(); defer { lock.unlock() }
        return _normalStars[stars] ?? 0
    }

    func masterStarCount(_ stars: Int) -> Int {
        lock.lock(); defer { lock.unlock() }
        return _masterStars[stars] ?? 0
    }

    func addCoins(_ amount: Int) {
        lock.lock()
        _coins += amount
        let v = _coins
        defaults.set(v, forKey: coinsKey)
        lock.unlock()
        postUpdate()
    }

    @discardableResult
    func spendCoins(_ amount: Int) -> Bool {
        guard amount > 0 else { return false }
        lock.lock()
        guard _coins >= amount else { lock.unlock(); return false }
        _coins -= amount
        let v = _coins
        defaults.set(v, forKey: coinsKey)
        lock.unlock()
        postUpdate()
        return true
    }

    func addHeart() {
        lock.lock()
        _hearts = min(EconomyStore.maxHearts, _hearts + 1)
        let v = _hearts
        defaults.set(v, forKey: heartsKey)
        lock.unlock()
        postUpdate()
    }

    @discardableResult
    func spendHeart() -> Bool {
        lock.lock()
        guard _hearts > 0 else { lock.unlock(); return false }
        _hearts -= 1
        let v = _hearts
        defaults.set(v, forKey: heartsKey)
        lock.unlock()
        postUpdate()
        return true
    }

    /// Atomically prevents a consumable StoreKit transaction from granting its
    /// coins more than once if StoreKit replays the transaction after a restart.
    @discardableResult
    func applyCoinPurchase(transactionID: UInt64, amount: Int) -> Bool {
        guard amount > 0 else { return false }
        lock.lock()
        var fulfilled = Set(defaults.array(forKey: fulfilledTransactionsKey) as? [String] ?? [])
        let identifier = String(transactionID)
        guard !fulfilled.contains(identifier) else {
            lock.unlock()
            return false
        }
        fulfilled.insert(identifier)
        _coins += amount
        let coinBalance = _coins
        defaults.set(coinBalance, forKey: coinsKey)
        defaults.set(Array(fulfilled), forKey: fulfilledTransactionsKey)
        lock.unlock()
        postUpdate()
        return true
    }

    /// Records a level result only when it improves the player's best rating.
    /// This keeps the star shelves truthful and prevents replaying a level
    /// from becoming an unlimited coin or heart source.
    @discardableResult
    func recordWin(isMaster: Bool, previousStars: Int, stars: Int) -> (coinsEarned: Int, heartEarned: Bool) {
        let oldStars = max(0, min(3, previousStars))
        let clampedStars = max(1, min(3, stars))
        guard clampedStars > oldStars else { return (0, false) }

        // A replay can only add the small reward missing from an improved
        // result — it never pays twice for the same stars or removes coins.
        let newReward = CoinReward.coins(stars: clampedStars, isMaster: isMaster)
        let previousReward = CoinReward.coins(stars: oldStars, isMaster: isMaster)
        let coins = max(0, newReward - previousReward)
        var heartEarned = false

        lock.lock()
        _coins += coins
        if isMaster {
            if oldStars > 0 { _masterStars[oldStars] = max(0, _masterStars[oldStars, default: 0] - 1) }
            _masterStars[clampedStars, default: 0] += 1
        } else {
            if oldStars > 0 { _normalStars[oldStars] = max(0, _normalStars[oldStars, default: 0] - 1) }
            _normalStars[clampedStars, default: 0] += 1
        }

        // Hearts reward clearing five new levels, not repeating a result.
        if oldStars == 0 {
            _totalWins += 1
            _winsToNextHeart -= 1
            if _winsToNextHeart <= 0 {
                _winsToNextHeart = 5
                if _hearts < EconomyStore.maxHearts {
                    _hearts += 1
                    heartEarned = true
                }
            }
        }
        let cv = _coins; let hv = _hearts; let wv = _totalWins; let whv = _winsToNextHeart
        let ns = _normalStars; let ms = _masterStars
        lock.unlock()

        defaults.set(cv, forKey: coinsKey)
        defaults.set(hv, forKey: heartsKey)
        defaults.set(wv, forKey: totalWinsKey)
        defaults.set(whv, forKey: winsToNextHeartKey)
        for n in 1...3 {
            defaults.set(ns[n] ?? 0, forKey: normalStarKey(n))
            defaults.set(ms[n] ?? 0, forKey: masterStarKey(n))
        }
        postUpdate()
        return (coins, heartEarned)
    }

    /// Records a failed purchase result at most once for a given level run.
    /// Prevents a quick repeat tap or overlapping callbacks from charging twice.
    @discardableResult
    func recordQuit(runID: String) -> Bool {
        let key = "fizz.economy.chargedQuitRuns"
        lock.lock()
        var chargedRuns = Set(defaults.array(forKey: key) as? [String] ?? [])
        guard !chargedRuns.contains(runID), _hearts > 0 else {
            lock.unlock()
            return false
        }
        chargedRuns.insert(runID)
        _hearts -= 1
        let balance = _hearts
        defaults.set(balance, forKey: heartsKey)
        defaults.set(Array(chargedRuns), forKey: key)
        lock.unlock()
        postUpdate()
        return true
    }

    // MARK: - Rewarded Ads
    
    var canWatchRewardedAd: Bool {
        return true
    }

    func recordRewardedAdWatched() {
        lock.lock()
        _coins += AdReward.coins
        let cv = _coins
        lock.unlock()

        defaults.set(cv, forKey: coinsKey)
        GameAnalytics.shared.coinsEarned(AdReward.coins, from: "rewarded_ad")
        postUpdate()
    }

    private func postUpdate() {
        NotificationCenter.default.post(name: Self.didUpdateNotification, object: self)
    }
}

// MARK: - Migration from ProgressStore

extension EconomyStore {
    /// One-time migration: reads existing star counts from ProgressStore
    /// and seeds EconomyStore's star breakdown. Safe to call multiple times
    /// (guarded by a "migrated" flag in UserDefaults).
    func migrateFromProgressStoreIfNeeded() {
        let migKey = "fizz.economy.didMigrateStars"
        guard !defaults.bool(forKey: migKey) else { return }

        let normalKeys = (1...3).map(normalStarKey)
        let masterKeys = (1...3).map(masterStarKey)
        let existingNormalKeys = Set(normalKeys.filter { defaults.object(forKey: $0) != nil })
        let existingMasterKeys = Set(masterKeys.filter { defaults.object(forKey: $0) != nil })
        if existingNormalKeys.count == normalKeys.count && existingMasterKeys.count == masterKeys.count {
            defaults.set(true, forKey: migKey)
            return
        }

        // Count normal mode stars from ProgressStore
        var normal1 = 0, normal2 = 0, normal3 = 0
        for mode in GameMode.allCases {
            let starsKey = (mode == .classic) ? "fizz.progress.stars" : mode.starsKey
            guard let table = UserDefaults.standard.dictionary(forKey: starsKey) as? [String: Int] else { continue }
            for stars in table.values {
                switch stars {
                case 1: normal1 += 1
                case 2: normal2 += 1
                case 3: normal3 += 1
                default: break
                }
            }
        }

        // Count master mode stars (ch 1–3) — key format must match ProgressStore.masterStarsKey
        var master1 = 0, master2 = 0, master3 = 0
        for ch in 1...3 {
            let sKey = "fizz.progress.master.stars.ch\(ch)"
            guard let table = UserDefaults.standard.dictionary(forKey: sKey) as? [String: Int] else { continue }
            for stars in table.values {
                switch stars {
                case 1: master1 += 1
                case 2: master2 += 1
                case 3: master3 += 1
                default: break
                }
            }
        }

        lock.lock()
        if !existingNormalKeys.contains(normalStarKey(1)) { _normalStars[1] = normal1 }
        if !existingNormalKeys.contains(normalStarKey(2)) { _normalStars[2] = normal2 }
        if !existingNormalKeys.contains(normalStarKey(3)) { _normalStars[3] = normal3 }
        if !existingMasterKeys.contains(masterStarKey(1)) { _masterStars[1] = master1 }
        if !existingMasterKeys.contains(masterStarKey(2)) { _masterStars[2] = master2 }
        if !existingMasterKeys.contains(masterStarKey(3)) { _masterStars[3] = master3 }
        let ns = _normalStars; let ms = _masterStars
        lock.unlock()

        for n in 1...3 {
            defaults.set(ns[n] ?? 0, forKey: normalStarKey(n))
            defaults.set(ms[n] ?? 0, forKey: masterStarKey(n))
        }
        defaults.set(true, forKey: migKey)
    }
}
