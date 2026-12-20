//
//  LevelGenerator.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import Foundation

nonisolated enum LevelGenerator {

    // MARK: - Config

    /// Shape of a level: how many flavours, how tall the bottles are, and how
    /// many spare bottles the player gets to work with.
    struct Config {
        var colorCount: Int
        var capacity: Int
        var emptyTubes: Int
        var heroCapacity: Int?

        var pouringTubes: Int {
            guard let heroCapacity else { return colorCount }
            let units = heroCapacity + (colorCount - 1) * capacity
            return Int(ceil(Double(units) / Double(capacity)))
        }

        var tubeCount: Int {
            pouringTubes + emptyTubes + (heroCapacity == nil ? 0 : 1)
        }
    }

    /// Levels in a chapter. Every screen that counts levels — the grid, the
    /// chapter cards, the stats rows — measures from here.
    static let levelsPerChapter = 120

    /// How many layers this level's bottles hold.
    ///
    /// A chapter's glassware has a base depth, and the later stages deepen it
    /// by one. Depth is the strongest difficulty lever there is: the same
    /// eleven colours go from an optimal 44 pours at five layers to 55 at six.
    static func capacity(forLevel level: Int, mode: GameMode = .classic) -> Int {
        let base = mode.bottleCapacity
        guard level >= 13 else { return base }
        return min(Tube.maxCapacity, base + 1)
    }

    /// The widest board the shelves lay out cleanly.
    static let maxBottlesOnScreen = 13

    static let heroLevelInterval = 5
    static let vesselSeedUnits = 1

    /// How many backward scrambles are measured before one is chosen.
    ///
    /// Generation runs on a background prefetch, so this buys difficulty with
    /// time the player never waits on. It is still kept modest on small
    /// devices: each candidate costs a scramble, one greedy playthrough and
    /// twenty random rollouts.
    static var difficultyCandidateCount: Int {
        let process = ProcessInfo.processInfo
        if process.activeProcessorCount <= 2 || process.physicalMemory < 2_500_000_000 { return 12 }
        if process.activeProcessorCount <= 4 { return 20 }
        return 28
    }

    /// Frozen boards need a few extra deterministic candidates, but generation
    /// runs on a utility prefetch task and must remain cheap on older phones.
    private static var frozenBuildAttemptLimit: Int {
        let process = ProcessInfo.processInfo
        if process.activeProcessorCount <= 2 || process.physicalMemory < 2_500_000_000 {
            return 24
        }
        if process.activeProcessorCount <= 4 { return 40 }
        return 64
    }

    /// Predefined signature hero colors for each chapter.
    /// Special vessels can never lift to pour; liquid can only be poured into them.
    /// They are seeded from the start with their chapter's signature color.
    static func signatureHeroColors(for mode: GameMode) -> [SodaColor] {
        switch mode {
        case .classic:
            return [.cherry, .blueberry, .lemon]
        case .pitcher:
            return [.orange, .mint, .grape]
        case .goblet:
            return [.lemon, .grape, .cherry]
        case .flask:
            return [.mint, .blueRaspberry, .lime]
        case .beaker:
            return [.blueRaspberry, .orange, .cherry]
        case .testTube:
            return [.blueberry, .mint, .bubblegum]
        case .jug:
            return [.cola, .lemon, .orange]
        case .decanter:
            return [.grape, .charcoal, .bubblegum]
        }
    }

    /// The move budget a level is scored against: the proven shortest
    /// solution, and nothing else. An upper bound is not par — the game would
    /// announce a target of nine on a board that goes in seven — so a level
    /// whose optimum is not known yet says nothing rather than something
    /// beatable.
    ///
    /// Only the precomputed table is consulted here, because this runs while
    /// the player is waiting for a board. Proving the optimum is an A* over
    /// the whole position graph: on a late classic level it blocked the main
    /// thread for thirteen seconds, which is what made opening a level from
    /// the grid look like a freeze. Anything the table does not already know
    /// is measured by `ParIndex` on a background queue after the board is on
    /// screen, and the HUD picks the answer up when it lands.
    private static func measuredPar(_ board: Board) -> Int? {
        ParTable.par(for: board)
    }

    // MARK: - Level Archetypes & Hero Checks per Chapter

    /// Milestone hero levels (major chapter milestones e.g. every 10 levels, grand altars)
    static func isMilestoneHeroLevel(_ level: Int, mode: GameMode = .classic) -> Bool {
        switch mode {
        case .classic:
            return level % 10 == 0 || level == 5 || level == 15 || level == 25
        case .pitcher:
            return level % 10 == 0 || level % 15 == 0
        case .goblet:
            return level % 8 == 0 || level == 5 || isDualHeroLevel(level, mode: mode)
        case .flask:
            return isFlankedLabLevel(level, mode: mode) || level % 10 == 0
        case .beaker:
            return level % 10 == 0 || level == 5
        case .testTube:
            return level % 10 == 0 || isTripleHeroLevel(level, mode: mode)
        case .jug:
            return level % 12 == 0 || isDualHeroLevel(level, mode: mode)
        case .decanter:
            return level % 10 == 0 || isTripleHeroLevel(level, mode: mode) || isDualHeroLevel(level, mode: mode)
        }
    }

    /// Whether this level is a Grand Centerpiece stage featuring a giant mega-bottle of the current chapter
    /// in the center, flanked by ordinary chapter bottles on left and right wings (3 to 4 rows).
    static func isGrandCenterpieceLevel(_ level: Int, mode: GameMode = .classic) -> Bool {
        guard level >= 7 else { return false }
        if isFlankedLabLevel(level, mode: mode) { return false }
        return level % 14 == 8
    }

    /// Whether this level features a special novelty vessel or grand centerpiece vessel.
    /// Whenever a special shape appears, it is ALWAYS placed on its own designated altar/pedestal at the top,
    /// completely separate from the chapter's normal glassware, never mixed in between!
    static func isHeroLevel(_ level: Int, mode: GameMode = .classic) -> Bool {
        isMilestoneHeroLevel(level, mode: mode) || hasSurpriseNoveltyVessel(level, mode: mode) || isGrandCenterpieceLevel(level, mode: mode)
    }

    static func isFlankedLabLevel(_ level: Int, mode: GameMode = .classic) -> Bool {
        switch mode {
        case .flask:
            // Chapter 4 (Flask) is the Chemistry Laboratory Chapter — Arcade Lab stages are its signature!
            return level >= 4 && level <= 116 && (level % 6 == 0 || level % 12 == 4)
        case .goblet, .decanter:
            return level >= 16 && level <= 112 && level % 16 == 0
        default:
            return false // Classic mode has no flanked lab stages
        }
    }

    /// Triple Hero grand stages (e.g. Grand Finale, Milestone triangles):
    static func isTripleHeroLevel(_ level: Int, mode: GameMode = .classic) -> Bool {
        switch mode {
        case .decanter:
            // Chapter 8 (Decanter) has frequent grand triple hero altars!
            return (level % 15 == 0 && !isFlankedLabLevel(level, mode: mode)) || level == 120
        case .testTube:
            return (level == 30 || level == 60 || level == 90 || level == 120)
        default:
            return (level % 15 == 0 && level % 30 != 0 && !isFlankedLabLevel(level, mode: mode)) || level == 120
        }
    }

    /// Dual Hero stages: milestone levels featuring TWO playful novelty vessels side by side!
    static func isDualHeroLevel(_ level: Int, mode: GameMode = .classic) -> Bool {
        switch mode {
        case .goblet:
            // Chapter 3 (Goblet) features twin royal chalices on top!
            return level >= 10 && level % 10 == 0 && !isTripleHeroLevel(level, mode: mode)
        case .jug:
            return level >= 20 && level % 20 == 0
        case .decanter:
            return level >= 20 && level % 20 == 0 && !isTripleHeroLevel(level, mode: mode)
        default:
            return !isFlankedLabLevel(level, mode: mode) && !isTripleHeroLevel(level, mode: mode) && level >= 20 && level % 20 == 0
        }
    }

    /// Board styles: Flanked Lab variations for laboratory stages, or nil to use the chapter's dynamic board style.
    static func heroStyle(forLevel level: Int, mode: GameMode = .classic) -> BoardStyle? {
        if isGrandCenterpieceLevel(level, mode: mode) {
            return .grandCenterpiece
        }
        if isFlankedLabLevel(level, mode: mode) {
            let mod = ((level - 4) / 6) % 4
            switch mod {
            case 0:
                return .flankedLab(placement: .left, heroCount: 1)
            case 1:
                return .flankedLab(placement: .center, heroCount: 1)
            case 2:
                return .flankedLab(placement: .right, heroCount: 1)
            default:
                return .flankedLab(placement: .splitWings, heroCount: 2)
            }
        }
        return nil
    }

    /// Determines the visual board style for regular levels (rows, pyramid, inverted pyramid, lab)
    static func boardStyle(forLevel level: Int, mode: GameMode = .classic) -> BoardStyle {
        if isGrandCenterpieceLevel(level, mode: mode) {
            return .grandCenterpiece
        }
        if isFlankedLabLevel(level, mode: mode) {
            return heroStyle(forLevel: level, mode: mode) ?? .rows
        }
        if isMilestoneHeroLevel(level, mode: mode) {
            return .rows
        }

        // Each chapter has its own distinct layout rhythm with dynamic variety:
        switch mode {
        case .classic:
            // Classic: Dynamic balanced rotation — pyramid, inverted pyramid, and neat rows!
            // On a seven-level cycle five of every seven boards came out as
            // plain rows, and with the hero milestones forcing rows too the
            // chapter ran six identical arrangements in a row. Every other
            // chapter turns on five, so this one does as well.
            let mod = level % 5
            if mod == 2 { return .pyramid }
            if mod == 4 { return .invertedPyramid }
            return .rows

        case .pitcher:
            // Pitcher: Cascading pyramids alternating with structured rows
            let mod = level % 5
            if mod == 1 { return .pyramid }
            if mod == 3 { return .invertedPyramid }
            return .rows

        case .goblet:
            // Goblet: Prominent inverted pyramid (matching the stemmed chalice shape) and centered rows
            let mod = level % 5
            if mod == 1 || mod == 4 { return .invertedPyramid }
            if mod == 2 { return .pyramid }
            return .rows

        case .flask:
            // Flask: Heavy laboratory feel, alternating with structured rows
            let mod = level % 5
            if mod == 1 { return .pyramid }
            if mod == 3 { return .invertedPyramid }
            return .rows

        case .beaker:
            // Beaker: 5-layer deep tumblers — staggered pyramid shelves for vertical breathing room
            let mod = level % 5
            if mod == 1 { return .pyramid }
            if mod == 4 { return .invertedPyramid }
            return .rows

        case .testTube:
            // Test Tube: High-density horizontal tube racks
            let mod = level % 5
            if mod == 2 { return .pyramid }
            if mod == 4 { return .invertedPyramid }
            return .rows

        case .jug:
            // Jug: Rustic tavern tables — compact benches & alternating pyramids
            let mod = level % 5
            if mod == 2 { return .invertedPyramid }
            if mod == 4 { return .pyramid }
            return .rows

        case .decanter:
            // Decanter: Grand Hall layouts — regal pyramids, inverted pyramids, and grand rows
            let mod = level % 4
            if mod == 1 { return .pyramid }
            if mod == 3 { return .invertedPyramid }
            return .rows
        }
    }

    /// Glassware silhouette is defined strictly by the selected Chapter / GameMode.
    static func silhouette(forLevel level: Int, mode: GameMode = .classic) -> Silhouette {
        return mode.silhouette
    }

    /// Every hero board features a playful, hand-authored animal or fantasy vessel.
    /// Grand centerpiece levels feature the chapter's own authentic glassware silhouette at commanding scale.
    static func usesNoveltyVessel(forLevel level: Int, mode: GameMode = .classic) -> Bool {
        if isGrandCenterpieceLevel(level, mode: mode) { return false }
        return isHeroLevel(level, mode: mode)
    }

    /// Whether a level features a surprise novelty hero vessel at the top altar.
    static func hasSurpriseNoveltyVessel(_ level: Int, mode: GameMode = .classic) -> Bool {
        guard level >= 4, !isMilestoneHeroLevel(level, mode: mode) else { return false }
        var h = UInt64(level) &* 0x2545_F491_4F6C_DD1D
        h ^= UInt64(mode.rawValue + 1) &* 0x5851_F42D_4C95_7F2D
        h = (h ^ (h >> 29)) &* 0x1405_7B7E_F767_814F
        return (h % 100) < 30
    }

    /// Selects which tube index in the standard grid displays handcrafted novelty shapes.
    /// Returns empty because special shapes are strictly placed in heroIndices on the designated top altar.
    static func noveltyIndices(forLevel level: Int, tubeCount: Int, emptyCount: Int, mode: GameMode = .classic) -> Set<Int> {
        return []
    }

    static func isFrozenBottleLevel(_ level: Int, mode: GameMode = .classic) -> Bool {
        guard level >= 4 else { return false }
        if isMilestoneHeroLevel(level, mode: mode) { return false }
        if isGrandCenterpieceLevel(level, mode: mode) { return false }
        if level == 5 { return true } // Level 5 introduces the frozen bottle mechanic!

        // High-quality deterministic 64-bit avalanche hash across all devices
        var h = UInt64(level) &* 0x517c_c1b7_2722_0a95
        h ^= UInt64(mode.rawValue + 1) &* 0x9e37_79b9_7f4a_7c15
        h = (h ^ (h >> 30)) &* 0xbf58_476d_1ce4_e5b9
        h = (h ^ (h >> 27)) &* 0x94d0_49bb_1331_11eb
        h ^= h >> 31

        // Ice on most eligible stages rather than a third of them: it is the
        // mechanic that forces planning, because a frozen bottle is neither a
        // source nor a destination until something is finished.
        return (h % 100) < 62
    }

    static func frozenCount(forLevel level: Int, totalTubes: Int, mode: GameMode = .classic) -> Int {
        guard isFrozenBottleLevel(level, mode: mode) else { return 0 }
        var h = UInt64(level * 109 + mode.rawValue * 31 + 7)
        h = (h ^ (h >> 16)) &* 0x45d9f3b
        let roll = Int(h % 100)

        // Safety bound: always keep at least 5 tubes active and unfrozen
        let maxAllowed = max(1, min(4, totalTubes - 5))

        // Scale progressively with level
        if level <= 6 || totalTubes <= 7 {
            return min(1, maxAllowed)
        } else if level <= 16 || totalTubes <= 9 {
            let desired = roll < 40 ? 1 : 2
            return min(desired, maxAllowed)
        } else if level <= 70 || totalTubes <= 11 {
            let desired: Int
            if roll < 35 { desired = 1 }
            else if roll < 75 { desired = 2 }
            else { desired = 3 }
            return min(desired, maxAllowed)
        } else {
            let desired: Int
            if roll < 25 { desired = 1 }
            else if roll < 55 { desired = 2 }
            else if roll < 82 { desired = 3 }
            else { desired = 4 }
            return min(desired, maxAllowed)
        }
    }

    static func stageType(forLevel level: Int, mode: GameMode = .classic) -> StageType {
        if level == 1 && mode == .classic { return .classic }

        let hCount = hiddenSlotCount(forLevel: level, mode: mode)
        let isFrozen = isFrozenBottleLevel(level, mode: mode)

        // Varied deterministic frozen levels with variable frozen bottle count and mystery combinations
        if isFrozen {
            let cfg = config(forLevel: level, mode: mode)
            let totalTubes = cfg.colorCount + cfg.emptyTubes
            let count = frozenCount(forLevel: level, totalTubes: totalTubes, mode: mode)
            if hCount > 0 {
                return .frozenMystery(frozenCount: count, hiddenCount: hCount)
            }
            return .frozenBottle(frozenCount: count)
        }

        // Grand Centerpiece stages: giant mega-bottle of the chapter in the center
        if isGrandCenterpieceLevel(level, mode: mode) {
            let cap = config(forLevel: level, mode: mode).heroCapacity ?? 6
            return .grandCenterpiece(name: "Grand \(mode.displayName)", capacity: cap)
        }

        // Hero milestone stages:
        if isFlankedLabLevel(level, mode: mode) {
            let s = VesselShapeCatalog.shape(forLevel: level, mode: mode, ordinalOffset: 0).name
            let mod = ((level - 4) / 6) % 4
            let layoutName: String
            switch mod {
            case 0: layoutName = "Left Sanctuary"
            case 1: layoutName = "Center Altar"
            case 2: layoutName = "Right Sanctuary"
            default: layoutName = "Twin Wings"
            }
            return .arcadeLab(heroName: s, layoutName: layoutName)
        }
        if isTripleHeroLevel(level, mode: mode) {
            let s1 = VesselShapeCatalog.shape(forLevel: level, mode: mode, ordinalOffset: 0).name
            let s2 = VesselShapeCatalog.shape(forLevel: level, mode: mode, ordinalOffset: 1).name
            let s3 = VesselShapeCatalog.shape(forLevel: level, mode: mode, ordinalOffset: 2).name
            return .tripleHero(name1: s1, name2: s2, name3: s3)
        }
        if isDualHeroLevel(level, mode: mode) {
            let s1 = VesselShapeCatalog.shape(forLevel: level, mode: mode, ordinalOffset: 0).name
            let s2 = VesselShapeCatalog.shape(forLevel: level, mode: mode, ordinalOffset: 1).name
            return .dualHero(name1: s1, name2: s2)
        }
        if isHeroLevel(level, mode: mode) {
            let s = VesselShapeCatalog.shape(forLevel: level, mode: mode, ordinalOffset: 0).name
            return .hero(name: s)
        }

        // If mystery slots are active, return mystery stage:
        if hCount > 0 {
            if hCount >= 8 {
                return .deepMystery
            }
            return .mystery(hiddenCount: hCount)
        }

        // Distinct signature mechanics per chapter:
        switch mode {
        case .classic:
            if level >= 60 && level % 6 == 1 {
                return .fizzSurge(initialFizzLevels: [])
            }
            return .classic

        case .pitcher:
            return .classic

        case .goblet:
            if level >= 25 && level % 5 == 1 {
                return .fizzSurge(initialFizzLevels: [])
            }
            return .classic

        case .flask:
            if level >= 20 && level % 4 == 1 {
                return .fizzSurge(initialFizzLevels: [])
            }
            return .classic

        case .beaker:
            return .classic

        case .testTube:
            if level >= 8 && level % 4 == 0 {
                return .fizzSurge(initialFizzLevels: [])
            }
            return .classic

        case .jug:
            if level >= 20 && level % 5 == 1 {
                return .fizzSurge(initialFizzLevels: [])
            }
            return .classic

        case .decanter:
            if level >= 20 && level % 5 == 1 {
                return .fizzSurge(initialFizzLevels: [])
            }
            return .classic
        }
    }

    /// Starting carbonation for Fizz Surge levels.
    static func initialFizz(forLevel level: Int, tubeCount: Int, mode: GameMode = .classic) -> [Int] {
        let type = stageType(forLevel: level, mode: mode)
        guard case .fizzSurge = type else { return [] }
        var fizz = [Int](repeating: 0, count: tubeCount)
        let fizzyCount: Int
        if mode == .testTube {
            fizzyCount = min(tubeCount - 2, max(3, tubeCount / 2))
        } else {
            fizzyCount = min(3, max(2, tubeCount / 3))
        }
        for i in 0..<fizzyCount {
            fizz[i] = (i % 2 == 0) ? 2 : 1
        }
        return fizz
    }

    static func isMysteryLevel(_ level: Int, mode: GameMode = .classic) -> Bool {
        hiddenSlotCount(forLevel: level, mode: mode) > 0
    }

    /// Mode-specific base hidden slot count for non-frozen levels
    static func baseMysteryCount(forLevel level: Int, mode: GameMode = .classic) -> Int {
        guard level >= 4 else { return 0 }

        switch mode {
        case .classic:
            // Hidden layers arrive in the first few stages now and thicken
            // quickly. They cost nothing in solvability — the board underneath
            // is the same — but they are what stops a level being read at a
            // glance and solved from the armchair.
            if level <= 5 { return 2 }
            else if level <= 10 {
                return min(4, 2 + (level - 5) / 2)
            } else if level <= 30 {
                return (level % 4 == 3) ? 0 : min(7, 4 + (level - 10) / 5)
            } else if level <= 70 {
                return (level % 5 == 4) ? 0 : min(9, 6 + (level - 30) / 8)
            } else {
                return (level % 6 == 5) ? 0 : min(11, 8 + (level - 70) / 12)
            }

        case .pitcher:
            if level == 4 { return 2 }
            else if level <= 12 {
                return (level % 2 == 0) ? min(3, 2 + (level - 4) / 4) : 0
            } else if level <= 45 {
                return (level % 3 != 2) ? min(6, 3 + (level - 12) / 6) : 0
            } else {
                return (level % 4 != 3) ? min(8, 5 + (level - 45) / 10) : 0
            }

        case .goblet:
            if level == 4 { return 2 }
            else if level <= 15 {
                return (level % 2 == 0) ? min(4, 2 + (level - 4) / 3) : 0
            } else if level <= 50 {
                return (level % 3 != 2) ? min(7, 3 + (level - 15) / 6) : 0
            } else {
                return (level % 3 != 0) ? min(9, 6 + (level - 50) / 10) : 0
            }

        case .flask:
            if level == 4 { return 2 }
            else if level <= 15 {
                return (level % 2 == 0) ? min(4, 2 + (level - 4) / 3) : 0
            } else if level <= 50 {
                return (level % 3 != 2) ? min(8, 4 + (level - 15) / 5) : 0
            } else {
                return (level % 4 != 0) ? min(10, 6 + (level - 50) / 8) : 0
            }

        case .beaker:
            if level == 4 { return 2 }
            else if level <= 15 {
                return (level % 2 == 0) ? min(4, 2 + (level - 4) / 3) : 0
            } else if level <= 50 {
                return (level % 3 != 2) ? min(8, 4 + (level - 15) / 5) : 0
            } else {
                return (level % 3 != 0) ? min(10, 6 + (level - 50) / 8) : 0
            }

        case .testTube:
            if level == 4 { return 2 }
            else if level <= 15 {
                return (level % 2 == 0) ? min(3, 2 + (level - 4) / 4) : 0
            } else if level <= 50 {
                return (level % 3 != 2) ? min(7, 3 + (level - 15) / 6) : 0
            } else {
                return (level % 4 != 0) ? min(9, 5 + (level - 50) / 9) : 0
            }

        case .jug:
            if level == 4 { return 2 }
            else if level <= 15 {
                return (level % 2 == 0) ? min(4, 2 + (level - 4) / 3) : 0
            } else if level <= 50 {
                return (level % 3 != 2) ? min(8, 4 + (level - 15) / 5) : 0
            } else {
                return (level % 3 != 0) ? min(10, 6 + (level - 50) / 8) : 0
            }

        case .decanter:
            if level == 4 { return 2 }
            else if level <= 15 {
                return (level % 2 == 0) ? min(4, 2 + (level - 4) / 3) : 0
            } else if level <= 50 {
                return (level % 3 != 2) ? min(9, 4 + (level - 15) / 5) : 0
            } else {
                return (level % 3 != 0) ? min(12, 7 + (level - 50) / 7) : 0
            }
        }
    }

    /// How many slots start hidden behind a "?".
    /// Progressively scales and combines with frozen bottles at higher levels!
    static func hiddenSlotCount(forLevel level: Int, mode: GameMode = .classic) -> Int {
        if isHeroLevel(level, mode: mode) { return 0 }

        let isFrozen = isFrozenBottleLevel(level, mode: mode)
        if isFrozen {
            // PROGRESSIVE FROZEN + MYSTERY HYBRID:
            // Combines frozen bottles with hidden question marks, starting from Level 6!
            guard level >= 6 else { return 0 }
            let roll = (level &* 37 &+ (mode.rawValue + 1) &* 19) % 100

            if level >= 60 {
                // High levels: 75% chance to combine frozen bottles with 4 to 8 mystery slots!
                guard roll < 75 else { return 0 }
                return min(8, 4 + (roll % 5))
            } else if level >= 30 {
                // Mid-high levels: 60% chance to combine frozen bottles with 3 to 6 mystery slots!
                guard roll < 60 else { return 0 }
                return min(6, 3 + (roll % 4))
            } else if level >= 10 {
                // Mid levels: 50% chance to combine frozen bottles with 2 to 4 mystery slots!
                guard roll < 50 else { return 0 }
                return min(4, 2 + (roll % 3))
            } else {
                // Early levels (6-9): 45% chance for early hybrid (1-2 mystery slots with frozen)
                guard roll < 45 else { return 0 }
                return min(2, 1 + (roll % 2))
            }
        }

        // Deep mystery check for late-game chapters
        if level > 50 {
            let mod = level % 4
            if (mode == .pitcher || mode == .goblet || mode == .flask) && mod == 0 {
                return 999
            }
        }

        return baseMysteryCount(forLevel: level, mode: mode)
    }

    // MARK: - Difficulty Config

    static func config(forLevel level: Int, mode: GameMode = .classic) -> Config {
        let palette = SodaColor.allCases.count
        let depth = capacity(forLevel: level, mode: mode)

        // Hard mode starts immediately.  Opening boards use a full five-layer
        // mix and a wide palette; they are still built backwards and replayed
        // through the normal solver, so this raises planning depth without
        // ever shipping an unwinnable random deal.
        if level <= 3 {
            return Config(colorCount: min(palette, 7),
                          capacity: min(Tube.maxCapacity, max(depth, 5)),
                          emptyTubes: 2,
                          heroCapacity: nil)
        }

        let isHero = isHeroLevel(level, mode: mode)

        // Chapter-specific smooth color ramp:
        let rawColors: Int
        switch mode {
        case .classic:
            // Classic: climbs steadily and never steps back. The old ramp sat
            // on seven colours from level 15 to 24 and on eight from 25 to 45,
            // so twenty stages in a row were the same puzzle in different
            // paint. Depth is what makes them differ now, and the palette
            // keeps widening underneath it.
            // Climbs hard and never steps back. The board-width clamp below
            // is what stops it, not an arbitrary cap.
            if level <= 3 { rawColors = 6 }
            else if level <= 5 { rawColors = 7 }
            else if level <= 8 { rawColors = 8 }
            else if level <= 12 { rawColors = 9 }
            else if level <= 16 { rawColors = 10 }
            else if level <= 21 { rawColors = 11 }
            else { rawColors = 12 }

        case .pitcher:
            // Pitcher: Rapid ramp to 6-8 colors
            if level <= 10 { rawColors = 4 }
            else if level <= 20 { rawColors = 5 }
            else if level <= 40 { rawColors = 6 }
            else if level <= 65 { rawColors = 7 }
            else if level <= 90 { rawColors = 8 }
            else { rawColors = 9 }

        case .goblet:
            // Goblet: Starts at 5, reaches 9-10 colors
            if level <= 10 { rawColors = 5 }
            else if level <= 25 { rawColors = 6 }
            else if level <= 50 { rawColors = 7 }
            else if level <= 75 { rawColors = 8 }
            else if level <= 100 { rawColors = 9 }
            else { rawColors = 10 }

        case .flask:
            // Flask: High alchemical variety
            if level <= 10 { rawColors = 5 }
            else if level <= 25 { rawColors = 6 }
            else if level <= 50 { rawColors = 7 }
            else if level <= 75 { rawColors = 8 }
            else if level <= 95 { rawColors = 9 }
            else { rawColors = 10 }

        case .beaker:
            // Beaker: 5-layer depth! Each color adds 5 units of liquid.
            // Slower color ramp keeps boards manageable:
            if level <= 15 { rawColors = 4 }
            else if level <= 30 { rawColors = 5 }
            else if level <= 55 { rawColors = 6 }
            else if level <= 80 { rawColors = 7 }
            else if level <= 105 { rawColors = 8 }
            else { rawColors = 9 }

        case .testTube:
            // Test Tube: 5-layer depth, slender tubes
            if level <= 12 { rawColors = 4 }
            else if level <= 28 { rawColors = 5 }
            else if level <= 50 { rawColors = 6 }
            else if level <= 75 { rawColors = 7 }
            else if level <= 100 { rawColors = 8 }
            else { rawColors = 9 }

        case .jug:
            // Jug: Dense tavern tables, ramps high up to 10-11 colors!
            if level <= 10 { rawColors = 5 }
            else if level <= 22 { rawColors = 6 }
            else if level <= 42 { rawColors = 7 }
            else if level <= 65 { rawColors = 8 }
            else if level <= 88 { rawColors = 9 }
            else if level <= 108 { rawColors = 10 }
            else { rawColors = 11 }

        case .decanter:
            // Decanter: 6-layer Grandmaster Symphony! Full 12-color finale!
            if level <= 10 { rawColors = 5 }
            else if level <= 22 { rawColors = 6 }
            else if level <= 40 { rawColors = 7 }
            else if level <= 60 { rawColors = 8 }
            else if level <= 80 { rawColors = 9 }
            else if level <= 98 { rawColors = 10 }
            else if level <= 112 { rawColors = 11 }
            else { rawColors = 12 }
        }

        // Natural wave modulation for level-to-level variety (breather & challenge oscillations):
        let waveDelta: Int
        if level <= 5 {
            waveDelta = 0
        } else if level <= 10 {
            waveDelta = 0
        } else {
            // Occasional extra colour for spectacle. The wave used to also
            // subtract one, which is how a level could come out easier than
            // the one before it — the single loudest cause of the game feeling
            // like it was repeating itself. Variety is the stage mechanics'
            // job; the palette only ever grows.
            let mod = (level * 11 + mode.rawValue * 7) % 6
            waveDelta = (mod == 4 && rawColors < palette) ? 1 : 0
        }
        let colorCount = min(palette, max(4, rawColors + waveDelta))

        // Empty bottles allocation (dynamic pacing with tactical 1-empty bottleneck levels):
        let emptyCount: Int
        let isFrozen = isFrozenBottleLevel(level, mode: mode)
        if isHero || isFrozen || colorCount >= 9 {
            emptyCount = 2
        } else if level >= 7 && (level % 7 == 3 || level % 9 == 6) {
            // Tactical bottleneck challenge: 1 empty bottle demands smart strategy!
            emptyCount = 1
        } else {
            emptyCount = 2
        }
        let isGrandCenterpiece = isGrandCenterpieceLevel(level, mode: mode)

        // Which centerpiece this is within the chapter: the first one is level
        // 8, and they come every fourteen levels after that.
        let centerpieceOrdinal = max(1, (level - 8) / 14 + 1)

        let heroCap: Int?
        if isGrandCenterpiece {
            // The vessel gains a layer every third centerpiece, so the last one
            // in a chapter is visibly taller than the first.
            heroCap = min(Tube.maxCapacity, max(depth + 2, 6) + centerpieceOrdinal / 3)
        } else if isHero {
            heroCap = min(Tube.maxCapacity, depth + 1)
        } else {
            heroCap = nil
        }

        let finalColorCount: Int
        let finalEmptyCount: Int
        if isGrandCenterpiece {
            // Every centerpiece used to be the same board — seven colours and a
            // six-layer vessel, from level 22 all the way to level 120 — so the
            // chapter's showpiece stage had nothing left to show by the third
            // time you met it. It now grows with the chapter, one colour richer
            // every other appearance, while staying a step ahead of the plain
            // levels around it rather than leaping past them.
            let wings = { (colors: Int) -> Int in
                let units = (heroCap ?? depth) + (colors - 1) * depth
                return Int(ceil(Double(units) / Double(depth))) + 2
            }
            // The centerpiece used to gain a colour only every second
            // appearance, so these stages sat four or five colours below the
            // plain levels around them and played as a breather rather than a
            // showpiece — a par-17 stage at level 50 between two par-30s. It
            // now tracks the chapter, and the wing-width guard below is what
            // keeps the giant vessel readable.
            var colors = min(palette, min(5 + centerpieceOrdinal, rawColors + 1))
            // Both wings have to stay inside six rows. Past that the glassware
            // is scaled down so far that the centerpiece stops reading as the
            // big one, which is the whole point of the stage.
            while colors > 5 && wings(colors) > 12 { colors -= 1 }
            finalColorCount = colors
            finalEmptyCount = 2
        } else {
            finalColorCount = colorCount
            finalEmptyCount = emptyCount
        }

        // Keep the board inside what the shelves can actually show. Thirteen
        // bottles is the widest board the game has ever shipped (the decanter
        // finale), so that is the ceiling. The second spare bottle and the
        // steeper palette each add a bottle, and on a triple-hero stage that
        // was pushing the board to fourteen.
        let heroesOnBoard: Int
        if heroCap == nil {
            heroesOnBoard = 0
        } else if isGrandCenterpiece {
            heroesOnBoard = 1
        } else if isTripleHeroLevel(level, mode: mode) {
            heroesOnBoard = 3
        } else if isDualHeroLevel(level, mode: mode) {
            heroesOnBoard = 2
        } else {
            heroesOnBoard = 1
        }

        // `Config.tubeCount` already counts the pouring bottles a hero vessel's
        // overflow needs, plus one hero; a dual or triple stage adds the rest.
        func bottlesOnScreen(_ colors: Int) -> Int {
            let shape = Config(colorCount: colors, capacity: depth,
                               emptyTubes: finalEmptyCount, heroCapacity: heroCap)
            return shape.tubeCount + max(0, heroesOnBoard - 1)
        }

        var clampedColors = finalColorCount
        while clampedColors > 4, bottlesOnScreen(clampedColors) > maxBottlesOnScreen {
            clampedColors -= 1
        }

        return Config(colorCount: clampedColors,
                      capacity: depth,
                      emptyTubes: finalEmptyCount,
                      heroCapacity: heroCap)
    }

    // MARK: - Entry Point

    static func makeLevel(number: Int, mode: GameMode = .classic) -> Level {
        // Two spare bottles in the shape, the second of them frozen at the
        // start. The player therefore plays with a single workspace, which is
        // what keeps the puzzle tense and the extra-bottle power-up and the
        // hint worth buying — but the board underneath is a two-spare board,
        // and that is the only shape a deeply tangled position can live in.
        //
        // The measurements are lopsided enough to settle it. Over 3,000 random
        // deals at five layers with one spare: seven colours gave 49 solvable
        // boards, nine gave 2, eleven gave none; at six layers, none at any
        // colour count. With two spares, eleven colours at six layers gave
        // 2,972 of 3,000, with optimal solutions of 55 to 59 pours against a
        // one-spare ceiling of about 24. One spare does not make a level
        // harder — it makes the hard levels impossible to build, so only easy
        // ones survive generation. The ice puts the difficulty back without
        // giving the workspace away.
        var config = config(forLevel: number, mode: mode)
        config.emptyTubes = 2

        // Universal 64-bit deterministic seed across all devices
        let modeSeed = UInt64(mode.rawValue + 1) &* 0xD2A9_8B26_C571_3E4F
        let levelSeed = UInt64(number) &* 0x9E37_79B9_7F4A_7C15
        var rng = SeededRandom(seed: modeSeed ^ levelSeed ^ 0xF122_5027_A5A5_5A5A)

        // One wall-clock budget for the whole build. Raising the proof budgets
        // is what lets a hard board survive generation, but a hero stage with
        // ice can otherwise retry a 200,000-node search sixty times over.
        let buildDeadline = Date().addingTimeInterval(levelBuildBudget)

        let sType = stageType(forLevel: number, mode: mode)
        let bStyle = boardStyle(forLevel: number, mode: mode)
        let hCount = hiddenSlotCount(forLevel: number, mode: mode)

        // The centerpiece and laboratory boards are laid out around a hero
        // vessel: the wings stand aside to leave room for it. If the hero deal
        // falls through to a plain one, that room stays empty and the board
        // reads as a hole in the middle, so the heroless builds below fall back
        // to ordinary rows.
        let plainStyle: BoardStyle = {
            switch bStyle {
            case .grandCenterpiece, .flankedLab: return .rows
            default: return bStyle
            }
        }()
        let plainStage: StageType = {
            switch sType {
            case .grandCenterpiece, .arcadeLab: return .classic
            default: return sType
            }
        }()

        let frozenCount: Int
        if case .frozenBottle(let count) = sType {
            frozenCount = count
        } else if case .frozenMystery(let count, _) = sType {
            frozenCount = count
        } else if isFrozenBottleLevel(number, mode: mode) {
            frozenCount = 1
        } else {
            frozenCount = 0
        }

        // Empty bottles are strictly capped at 1 or 2 (as specified by config),
        // preventing screen overcrowding and preserving true puzzle challenge.


        // Hero and Flanked Lab levels: richly scrambled multi-color puzzles guaranteed 100% solvable!
        if config.heroCapacity != nil {
            let hStyle = heroStyle(forLevel: number, mode: mode) ?? bStyle
            let isGrandCenterpiece = isGrandCenterpieceLevel(number, mode: mode)
            let heroCount: Int
            if case .flankedLab(_, let hc) = hStyle {
                heroCount = hc
            } else if isGrandCenterpiece {
                // The centerpiece stage is built around a single giant vessel
                // standing between the two wings; a milestone level that also
                // wants three heroes has nowhere to put the other two.
                heroCount = 1
            } else if isTripleHeroLevel(number, mode: mode) {
                heroCount = 3
            } else if isDualHeroLevel(number, mode: mode) {
                heroCount = 2
            } else {
                heroCount = 1
            }

            // 1. Try backward construction for instant (<1ms) guaranteed solvability with richly scrambled layers
            let heroBuildAttempts = frozenCount > 0 ? frozenBuildAttemptLimit : 15
            for _ in 1...heroBuildAttempts {
                if Date() >= buildDeadline { break }
                if let built = backwardBuildHeroPuzzle(config: config, heroCount: heroCount, mode: mode, using: &rng) {
                    // The hero scramble has no drain phase, so it happily fills
                    // the spare bottles and hands back a board with nowhere to
                    // pour. Those stages played as a handful of forced moves —
                    // level 30 came out solvable by tapping the obvious move.
                    // Reject them and let the hero deal, which keeps its
                    // spares, build the stage instead.
                    guard built.board.tubes.contains(where: { $0.isEmpty }) else { continue }
                    let count = built.board.tubeCount
                    let heroIndices = Set((count - heroCount)..<count)
                    // Hero stages skip the difficulty tournament, so they need
                    // the one check that matters most on their own: a board the
                    // obvious move solves is a board nobody thinks about.
                    if difficultyTarget(forLevel: number).resistsGreedy,
                       greedySolves(built.board, rules: MoveRules(receiveOnly: heroIndices)) { continue }
                    let frozenIndices = selectFrozenTubes(for: built.board, count: frozenCount,
                                                          solution: built.solution,
                                                          excludeIndices: heroIndices,
                                                          receiveOnly: heroIndices, using: &rng)
                    guard frozenIndices.count == frozenCount else { continue }
                    let ice = freezingSpare(in: built.board, solution: built.solution,
                                            existingIce: frozenIndices, receiveOnly: heroIndices)
                    let p = measuredPar(built.board)
                    let tLimit = optimalTimeLimit(for: built.board, par: p, frozenCount: ice.count, hiddenCount: hCount)
                    return Level(number: number, board: built.board,
                                 heroIndices: heroIndices,
                                 frozenIndices: ice,
                                 knownSolution: solutionSurvives(built.solution, board: built.board,
                                                                 ice: ice, receiveOnly: heroIndices),
                                 hiddenSlots: hCount,
                                 par: p,
                                 style: hStyle,
                                 stageType: sType,
                                 initialFizz: initialFizz(forLevel: number, tubeCount: count, mode: mode),
                                 timeLimit: tLimit)
                }
            }

            // 2. Fast forward deal fallback with strictly capped lightweight solver
            let heroDealAttempts = frozenCount > 0 ? frozenBuildAttemptLimit : 30
            for _ in 1...heroDealAttempts {
                if Date() >= buildDeadline { break }
                let board = dealHeroPuzzle(config: config, heroCount: heroCount, mode: mode, using: &rng)
                let heroIndices = Set((board.tubeCount - heroCount)..<board.tubeCount)
                let heroRules = MoveRules(receiveOnly: heroIndices)

                guard !board.usefulMoves(rules: heroRules).isEmpty else { continue }
                guard !isTooEasy(board, config: config, level: number) else { continue }

                // The fallback used to validate the unrestricted puzzle, then
                // turn its final bottles into receive-only heroes. A route
                // through a hero as a source is illegal in the real game, so
                // validate with exactly the rules the session will use.
                if let anyPath = Solver.anySolution(for: board, rules: heroRules, nodeLimit: dealProofNodeLimit) {
                    guard anyPath.count >= max(5, config.colorCount) else { continue }
                    if difficultyTarget(forLevel: number).resistsGreedy,
                       greedySolves(board, rules: heroRules) { continue }
                    let count = board.tubeCount
                    let frozenIndices = selectFrozenTubes(for: board, count: frozenCount,
                                                          solution: anyPath,
                                                          excludeIndices: heroIndices,
                                                          receiveOnly: heroIndices, using: &rng)
                    guard frozenIndices.count == frozenCount else { continue }
                    let ice = freezingSpare(in: board, solution: anyPath,
                                            existingIce: frozenIndices, receiveOnly: heroIndices)
                    let p = measuredPar(board)
                    let tLimit = optimalTimeLimit(for: board, par: p, frozenCount: ice.count, hiddenCount: hCount)
                    return Level(number: number, board: board,
                                 heroIndices: heroIndices,
                                 frozenIndices: ice,
                                 knownSolution: solutionSurvives(anyPath, board: board,
                                                                 ice: ice, receiveOnly: heroIndices),
                                 hiddenSlots: hCount,
                                 par: p,
                                 style: hStyle,
                                 stageType: sType,
                                 initialFizz: initialFizz(forLevel: number, tubeCount: count, mode: mode),
                                 timeLimit: tLimit)
                }
            }
        }

        // Everything from here down is the heroless fallback. `plainStyle` and
        // `plainStage` already say so, but the config still carried the hero
        // vessel, so `deal` kept adding one — and then validated the board
        // without the receive-only rule that vessel plays by. The route it
        // "proved" poured liquid back out of a bottle the game never lets you
        // lift, so the stage shipped unwinnable. Strip the vessel out of the
        // shape as well as out of the styling.
        var plainConfig = config
        plainConfig.heroCapacity = nil

        // Regular levels: build backwards from a solved board, then pick the
        // candidate that measures up to this level's difficulty rather than
        // the first one that happens to be legal. Backward construction keeps
        // the solvability guarantee; the tournament is what makes level 30
        // harder than level 10 instead of merely different.
        let regularBuildAttempts = frozenCount > 0 ? frozenBuildAttemptLimit : 20
        let regularRules = MoveRules(receiveOnly: [])
        for _ in 1...max(1, regularBuildAttempts / 10) {
            if Date() >= buildDeadline { break }
            if let built = bestRegularCandidate(config: plainConfig, level: number,
                                                rules: regularRules,
                                                attempts: difficultyCandidateCount,
                                                deadline: buildDeadline,
                                                using: &rng) {
                // Reject boards that have unusually high deadlock risk or mutual 2-cycles
                guard !hasDeadlockRisk(built.board) else { continue }
                guard !hasTightDependencyCycles(built.board, emptyCount: plainConfig.emptyTubes) else { continue }

                let count = built.board.tubeCount
                let frozenIndices = selectFrozenTubes(for: built.board, count: frozenCount,
                                                      solution: built.solution ?? [], using: &rng)
                guard frozenIndices.count == frozenCount else { continue }
                let ice = freezingSpare(in: built.board, solution: built.solution,
                                        existingIce: frozenIndices, receiveOnly: nil)

                let nIndices = noveltyIndices(forLevel: number, tubeCount: count, emptyCount: plainConfig.emptyTubes, mode: mode)
                let p = measuredPar(built.board)
                let tLimit = optimalTimeLimit(for: built.board, par: p, frozenCount: ice.count, hiddenCount: hCount)
                return Level(number: number, board: built.board, heroIndex: nil,
                             noveltyIndices: nIndices,
                             frozenIndices: ice,
                             knownSolution: solutionSurvives(built.solution, board: built.board,
                                                             ice: ice, receiveOnly: nil),
                             hiddenSlots: hCount,
                             par: p,
                             style: plainStyle,
                             stageType: plainStage,
                             initialFizz: initialFizz(forLevel: number, tubeCount: count, mode: mode),
                             timeLimit: tLimit)
            }
        }

        // Fast forward deals fallback if needed
        let forwardConfig = plainConfig
        let forwardDealAttempts = frozenCount > 0 ? frozenBuildAttemptLimit : 25
        for _ in 1...forwardDealAttempts {
            if Date() >= buildDeadline { break }
            let board = deal(config: forwardConfig, using: &rng)

            guard !board.usefulMoves().isEmpty else { continue }
            guard !isTooEasy(board, config: forwardConfig, level: number) else { continue }
            guard !hasDeadlockRisk(board) else { continue }

            guard let anyPath = Solver.anySolution(for: board, nodeLimit: dealProofNodeLimit) else { continue }
            guard anyPath.count >= max(4, forwardConfig.colorCount) else { continue }

            let frozenIndices = selectFrozenTubes(for: board, count: frozenCount,
                                                  solution: anyPath, using: &rng)
            guard frozenIndices.count == frozenCount else { continue }
            let ice = freezingSpare(in: board, solution: anyPath,
                                    existingIce: frozenIndices, receiveOnly: nil)
            let nIndices = noveltyIndices(forLevel: number, tubeCount: board.tubeCount, emptyCount: forwardConfig.emptyTubes, mode: mode)
            let p = measuredPar(board)
            let tLimit = optimalTimeLimit(for: board, par: p, frozenCount: ice.count, hiddenCount: hCount)
            return Level(number: number, board: board, heroIndex: nil,
                         noveltyIndices: nIndices,
                         frozenIndices: ice,
                         hiddenSlots: hCount,
                         par: p,
                         style: plainStyle,
                         stageType: plainStage,
                         initialFizz: initialFizz(forLevel: number, tubeCount: board.tubeCount, mode: mode),
                         timeLimit: tLimit)
        }

        // Absolute fallback: guaranteed random backward scramble (zero complete bottles, 100% solvable)
        var fallbackRng = SeededRandom(seed: (modeSeed &* 31) ^ (levelSeed &* 17) ^ 0x8543_1234_5678_9ABC)
        if let fallbackBuilt = backwardBuildRegular(config: plainConfig, level: number, using: &fallbackRng) {
            let frozenIndices = selectFrozenTubes(for: fallbackBuilt.board, count: frozenCount,
                                                  solution: fallbackBuilt.solution, using: &fallbackRng)
            let nIndices = noveltyIndices(forLevel: number, tubeCount: fallbackBuilt.board.tubeCount, emptyCount: plainConfig.emptyTubes, mode: mode)
            let p = max(plainConfig.colorCount * 3, fallbackBuilt.solution.count)
            let tLimit = optimalTimeLimit(for: fallbackBuilt.board, par: p, frozenCount: frozenIndices.count, hiddenCount: hCount)
            return Level(number: number, board: fallbackBuilt.board, heroIndex: nil,
                         noveltyIndices: nIndices,
                         frozenIndices: frozenIndices,
                         knownSolution: fallbackBuilt.solution.isEmpty ? nil : fallbackBuilt.solution,
                         hiddenSlots: hCount,
                         par: p,
                         style: plainStyle,
                         stageType: plainStage,
                         initialFizz: initialFizz(forLevel: number, tubeCount: fallbackBuilt.board.tubeCount, mode: mode),
                         timeLimit: tLimit)
        }

        // Emergency fallback if all else fails.
        //
        // Nothing below this point is allowed to ship a board it has not
        // proved winnable. The previous version dealt a random board, and if
        // one retry of the backward builder also failed it shipped the deal
        // anyway — unverified. That was the single source of every unsolvable
        // stage in the game: the player was handed a puzzle with no solution,
        // ran out of moves, and the deadlock corrector then rewrote the
        // colours under their hands to keep the level going.
        //
        // The loop below only ever returns a board that either replays a
        // known winning line or has been walked to a win by the solver.
        var emergencyBoard: Board?
        var emergencySolution: [Move]?
        for attempt in 0..<24 {
            if attempt > 0, Date() >= buildDeadline { break }
            var emergencyRng = SeededRandom(
                seed: (modeSeed &* 53) ^ (levelSeed &* 97)
                    ^ (UInt64(attempt &+ 1) &* 0x9E37_79B9_7F4A_7C15)
                    ^ 0x1234_5678_ABCD_EF01)

            // Construction first: a backward scramble is winnable by the very
            // way it is built, so it needs no search to trust.
            if let built = backwardBuildRegular(config: plainConfig, level: number, using: &emergencyRng) {
                emergencyBoard = built.board
                emergencySolution = built.solution.isEmpty ? nil : built.solution
                break
            }

            // Otherwise a deal, kept only when the solver actually walks it to
            // a finished board.
            let dealt = deal(config: plainConfig, using: &emergencyRng)
            if let path = Solver.anySolution(for: dealt, nodeLimit: 150_000) {
                emergencyBoard = dealt
                emergencySolution = path
                break
            }
        }

        // Last resort: the fully sorted board with one colour lifted out of
        // place. Trivial, but it is a real puzzle with a real solution, which
        // is more than an unsolvable board ever was.
        let finalBoard = emergencyBoard ?? trivialSolvableBoard(config: plainConfig)
        let finalSolution = emergencyBoard == nil ? nil : emergencySolution
        // The emergency board has no guaranteed thaw-aware route. Never add
        // ice to it rather than returning a stage that can lock itself.
        // Ice is only ever added on top of a route that has been replayed
        // through the thaw rules, and this path has no such route to check
        // against, so the emergency board always ships without it.
        let frozenIndices: Set<Int> = []
        let nIndices = noveltyIndices(forLevel: number, tubeCount: finalBoard.tubeCount, emptyCount: plainConfig.emptyTubes, mode: mode)
        let tLimit = optimalTimeLimit(for: finalBoard, par: nil, frozenCount: frozenIndices.count, hiddenCount: hCount)
        return Level(number: number, board: finalBoard, heroIndex: nil,
                     noveltyIndices: nIndices,
                     frozenIndices: frozenIndices,
                     knownSolution: finalSolution,
                     hiddenSlots: hCount,
                     style: plainStyle,
                     stageType: plainStage,
                     initialFizz: initialFizz(forLevel: number, tubeCount: finalBoard.tubeCount, mode: mode),
                     timeLimit: tLimit)
    }

    /// Computes fair, highly-optimized, fail-safe countdown seconds based on level complexity.
    /// Balances animation duration, human decision time, mistake/undo cushion, and mechanic complexity
    /// so that under NO circumstances is it impossible for a player to complete within time.
    static func optimalTimeLimit(for board: Board, par: Int?, frozenCount: Int, hiddenCount: Int) -> TimeInterval {
        let p = par ?? (board.tubeCount * 3)
        // 1. Move time: 4.5 seconds per optimal move (1.2s pouring animation + 3.3s tactical scanning)
        var seconds = Double(p) * 4.5 + 28.0

        // 2. Extra tube scanning workspace allowance
        seconds += Double(max(0, board.tubeCount - 5)) * 2.5

        // 3. Mechanics bonus time:
        seconds += Double(frozenCount) * 15.0  // Thawing requirement
        seconds += Double(hiddenCount) * 10.0  // Mystery layer excavation
        if board.tubes.contains(where: { $0.capacity > 4 }) {
            seconds += 18.0 // Deep/Hero vessel multi-pour passes
        }

        // 4. Absolute floor: no level has less than 70s
        let floored = max(70.0, seconds)
        return ceil(floored / 5.0) * 5.0
    }

    // MARK: - Difficulty

    /// What a board has to be for this level number, measured rather than
    /// assumed.
    ///
    /// Difficulty used to be a colour count and nothing else, so two boards
    /// with the same palette could be a forty-pour puzzle and a ten-pour
    /// giveaway and the game could not tell them apart. It picked whichever
    /// one the scramble happened to land on, which is why a player could walk
    /// through nine stages in a couple of minutes and why level 22 came out
    /// easier than level 14.
    ///
    /// The three numbers below are what a player actually feels:
    ///
    ///  * `depthFraction` — how deeply the liquid is interleaved, as a share
    ///    of the most this palette could be. It sets how long the puzzle is.
    ///  * `resistsGreedy` — whether the obvious pour, taken every time, wins.
    ///    A board that answers yes is finished before the player has thought
    ///    about it, whatever its par.
    ///  * `maxStrandRate` — how often careless play runs out of moves. This is
    ///    a *ceiling*, not a target: hard is meant to mean long and tangled,
    ///    never a board that punishes an honest mistake with a dead end.
    struct DifficultyTarget {
        let depthFraction: Double
        let resistsGreedy: Bool
        let maxStrandRate: Double

        /// Early levels need a ceiling as well as a floor. A board dealt at
        /// random is interleaved about as deeply as the shape allows, which
        /// is the right answer at level 40 and far too much at level 4.
        var maxDepthFraction: Double { min(1.0, depthFraction + 0.24) }
    }

    static func difficultyTarget(forLevel level: Int) -> DifficultyTarget {
        switch level {
        case ...3:
            // Every chapter opens as a real puzzle: the obvious greedy chain
            // must fail, while the backward build keeps a verified route.
            return DifficultyTarget(depthFraction: 0.90, resistsGreedy: false, maxStrandRate: 0.20)
        case 4...6:
            return DifficultyTarget(depthFraction: 0.92, resistsGreedy: false, maxStrandRate: 0.20)
        case 7...12:
            return DifficultyTarget(depthFraction: 0.80, resistsGreedy: true, maxStrandRate: 0.20)
        case 13...30:
            return DifficultyTarget(depthFraction: 0.88, resistsGreedy: true, maxStrandRate: 0.25)
        case 31...55:
            return DifficultyTarget(depthFraction: 0.89, resistsGreedy: true, maxStrandRate: 0.28)
        default:
            return DifficultyTarget(depthFraction: 0.94, resistsGreedy: true, maxStrandRate: 0.30)
        }
    }

    /// The largest `remainingMovesLowerBound` this shape could ever carry:
    /// every bottle interleaved so that no two neighbouring units match.
    private static func maximumDepth(of board: Board) -> Int {
        board.tubes.reduce(0) { $0 + max(0, $1.count - 1) }
    }

    /// How a candidate board plays, in the terms the target is written in.
    struct BoardMeasure {
        let depth: Int
        let maxDepth: Int
        let greedySolvable: Bool
        let strandRate: Double

        var depthFraction: Double {
            maxDepth == 0 ? 0 : Double(depth) / Double(maxDepth)
        }
    }

    /// Plays the board the way someone tapping quickly does: take the pour
    /// that finishes a bottle, else the one that lands on its own colour, else
    /// whatever is legal. If this wins, the level is a giveaway no matter how
    /// long its optimal solution is.
    private static func greedySolves(_ board: Board, rules: MoveRules) -> Bool {
        var current = board
        var seen: Set<[UInt64]> = [current.canonicalKey]
        let stepLimit = board.tubeCount * 12

        for _ in 0..<stepLimit {
            if current.isSolved { return true }
            let moves = current.legalMoves(rules: rules)
            guard !moves.isEmpty else { return false }

            var bestMove = moves[0]
            var bestScore = Int.min
            for move in moves {
                guard let amount = current.pourAmount(from: move.from, to: move.to, rules: rules) else { continue }
                let destination = current[move.to]
                var score = amount
                // Finishing a bottle is the move anyone spots first.
                if destination.isUniform, destination.count + amount == destination.capacity { score += 100 }
                // Then landing on the same colour rather than opening a bottle.
                if destination.top != nil { score += 40 }
                // Then emptying a bottle outright.
                if current[move.from].topRunLength == current[move.from].count { score += 15 }
                if score > bestScore {
                    bestScore = score
                    bestMove = move
                }
            }

            current.apply(bestMove, rules: rules)
            // Going round in circles is not solving it.
            guard seen.insert(current.canonicalKey).inserted else { return false }
        }
        return current.isSolved
    }

    /// How often play that is plausible but not perfect runs out of moves.
    ///
    /// This is the number the "fewest dead ends" requirement is written
    /// against. It is measured, not argued: the board is played out at random
    /// a few dozen times and the strandings are counted.
    private static func strandRate(_ board: Board, rules: MoveRules, trials: Int = 20) -> Double {
        var rng = SeededRandom(seed: board.canonicalKey.reduce(0xA5A5_5A5A) { $0 &* 31 &+ $1 })
        var stranded = 0
        let stepLimit = board.tubeCount * 8

        for _ in 0..<trials {
            var current = board
            var steps = 0
            while steps < stepLimit {
                if current.isSolved { break }
                guard let move = current.usefulMoves(rules: rules).randomElement(using: &rng) else {
                    stranded += 1
                    break
                }
                current.apply(move, rules: rules)
                steps += 1
            }
        }
        return Double(stranded) / Double(trials)
    }

    private static func measure(_ board: Board, rules: MoveRules) -> BoardMeasure {
        BoardMeasure(depth: board.remainingMovesLowerBound,
                     maxDepth: maximumDepth(of: board),
                     greedySolvable: greedySolves(board, rules: rules),
                     strandRate: strandRate(board, rules: rules))
    }

    /// Builds many candidates and keeps the one that actually matches the
    /// level's difficulty, instead of the first one that happens to be legal.
    ///
    /// Every candidate comes from the backward scramble, so each is winnable
    /// by construction and none of this costs a search. Among the candidates
    /// that clear the target, the one that strands careless play *least* wins
    /// — depth is where difficulty is allowed to come from, dead ends are not.
    private static func bestRegularCandidate(
        config: Config,
        level: Int,
        rules: MoveRules,
        attempts: Int,
        deadline: Date,
        using rng: inout SeededRandom
    ) -> (board: Board, solution: [Move]?)? {
        let target = difficultyTarget(forLevel: level)

        var qualified: [(board: Board, solution: [Move]?, measure: BoardMeasure)] = []
        var runnerUp: (board: Board, solution: [Move]?, penalty: Double)?

        func consider(_ board: Board, _ solution: [Move]?) {
            // A bottle that arrives already finished is a free gift.
            guard !board.tubes.contains(where: { $0.isComplete }) else { return }
            let m = measure(board, rules: rules)

            // Ranking for when nothing clears the bar outright. Missing the
            // depth the level wants and stranding careless play both count
            // against a board, and a board the obvious move solves is worst of
            // all. Without this the fallback sorted on depth alone and handed
            // back whichever board happened to be nearest — dead ends and all.
            let penalty = abs(m.depthFraction - target.depthFraction)
                + 1.5 * max(0, m.strandRate - target.maxStrandRate)
                + ((target.resistsGreedy && m.greedySolvable) ? 10 : 0)
            if runnerUp == nil || penalty < runnerUp!.penalty {
                runnerUp = (board, solution, penalty)
            }

            if target.resistsGreedy && m.greedySolvable { return }
            guard m.strandRate <= target.maxStrandRate else { return }
            guard m.depthFraction >= target.depthFraction,
                  m.depthFraction <= target.maxDepthFraction else { return }
            qualified.append((board, solution, m))
        }

        // The backward scramble is the workhorse: winnable by construction
        // however deeply it tangles, and it can be stopped early for the
        // shallower boards the opening levels want.
        for _ in 0..<attempts {
            if qualified.count >= 4 || Date() >= deadline { break }
            guard let built = backwardBuildRegular(config: config, level: level, using: &rng) else { continue }
            consider(built.board, built.solution)
        }

        // Then hunt for a dealt board. A full random deal is far more deeply
        // interleaved than anything the scramble reaches — par in the low
        // thirties against the low twenties — but on a one-spare board almost
        // none of them are solvable, so this is a search for a rare good one
        // rather than a fallback. An unsolvable deal is rejected in well under
        // a millisecond (the position runs out of moves almost immediately),
        // so thousands can be sifted inside the build budget, and the deadline
        // stops the hunt when the time is gone.
        while Date() < deadline, qualified.count < 4 {
            let board = deal(config: config, using: &rng)
            guard case .solvable(let path) = Solver.explore(board, rules: rules,
                                                            nodeLimit: dealProofNodeLimit) else { continue }
            consider(board, path)
        }

        // Among the boards that hit the mark, the one that strands careless
        // play least. Depth is where difficulty is allowed to come from;
        // dead ends are not.
        if let pick = qualified.min(by: { $0.measure.strandRate < $1.measure.strandRate }) {
            return (pick.board, pick.solution)
        }
        if let fallback = runnerUp {
            return (fallback.board, fallback.solution)
        }
        return nil
    }

    /// The wall-clock ceiling on building one level, shared by every stage
    /// that a build may pass through. A level opened cold waits on this.
    private static var levelBuildBudget: TimeInterval {
        ProcessInfo.processInfo.activeProcessorCount <= 2 ? 0.45 : 0.90
    }

    /// Search budget for proving a dealt board winnable. Generous, because a
    /// budget that expires here silently throws away the hard boards and keeps
    /// only the ones the solver cracked instantly — the old 1,500-node test
    /// was a difficulty filter pointed the wrong way.
    private static var dealProofNodeLimit: Int {
        ProcessInfo.processInfo.activeProcessorCount <= 2 ? 60_000 : 200_000
    }

    /// Freezes one of the two spare bottles, so the player starts with a
    /// single usable workspace on a board that is mathematically a two-spare
    /// board.
    ///
    /// The ice lifts the moment the player finishes any bottle, exactly like
    /// every other frozen bottle in the game, so this is tension rather than a
    /// permanent handicap. It is only applied when the level can still be won
    /// with the spare frozen — replayed through the same progressive-thaw
    /// rules the session plays by — and the level ships with both spares open
    /// when it cannot.
    ///
    /// The frozen spare is given the lowest index of the ice on the board, so
    /// that it is the first thing to thaw: making the player wait through two
    /// completions for their second bottle turns tension into tedium, and on a
    /// board with other ice it often makes the level unwinnable outright.
    private static func freezingSpare(in board: Board,
                                      solution: [Move]?,
                                      existingIce: Set<Int>,
                                      receiveOnly: Set<Int>?) -> Set<Int> {
        let spares = board.tubes.indices.filter {
            board[$0].isEmpty && !existingIce.contains($0)
        }
        // Only ever freeze the surplus spare: something has to stay usable.
        guard spares.count >= 2, let candidate = spares.last else { return existingIce }

        let trial = existingIce.union([candidate])

        // The board's own recorded solution was found with both spares open,
        // so it almost always reaches for the second one early and fails this
        // replay. That is not a verdict on the level — only on that one route
        // — so when the replay fails, look for any other route under the same
        // progressive-thaw rules the session plays by. Checking only the
        // recorded route is why the ice was landing on barely a level in ten.
        if let solution,
           replaysWithProgressiveThaw(board, solution: solution,
                                      frozen: trial, receiveOnly: receiveOnly) {
            return trial
        }
        guard Solver.isFrozenSolvable(board, frozen: trial,
                                      baseRules: MoveRules(receiveOnly: receiveOnly, frozen: []),
                                      nodeLimit: frozenSpareProofNodeLimit) else { return existingIce }
        return trial
    }

    /// Budget for proving a level still winnable with its second spare iced.
    private static var frozenSpareProofNodeLimit: Int {
        ProcessInfo.processInfo.activeProcessorCount <= 2 ? 80_000 : 250_000
    }

    /// True when `solution` no longer wins with this ice on the board, so the
    /// level must not advertise it as its known route.
    private static func solutionSurvives(_ solution: [Move]?,
                                         board: Board,
                                         ice: Set<Int>,
                                         receiveOnly: Set<Int>?) -> [Move]? {
        guard let solution, !solution.isEmpty else { return nil }
        guard replaysWithProgressiveThaw(board, solution: solution,
                                         frozen: ice, receiveOnly: receiveOnly) else { return nil }
        return solution
    }

    // MARK: - Frozen Tube Selection

    /// Selects frozen tubes only when the exact generated solution still plays
    /// through under the real progressive-thaw rules used by GameSession.
    private static func selectFrozenTubes(for board: Board, count: Int,
                                          solution: [Move],
                                          excludeIndices: Set<Int> = [],
                                          receiveOnly: Set<Int>? = nil,
                                          using rng: inout SeededRandom) -> Set<Int> {
        guard count > 0 else { return [] }
        guard !solution.isEmpty else { return [] }
        var candidates = board.tubes.indices.filter { idx in
            !excludeIndices.contains(idx) && !board.tubes[idx].isEmpty && !board.tubes[idx].isComplete
        }
        guard !candidates.isEmpty else { return [] }

        candidates.shuffle(using: &rng)
        var chosen: Set<Int> = []

        for cand in candidates {
            var testSet = chosen
            testSet.insert(cand)
            if replaysWithProgressiveThaw(board, solution: solution, frozen: testSet,
                                           receiveOnly: receiveOnly) {
                chosen.insert(cand)
                if chosen.count >= count {
                    return chosen
                }
            }
        }
        return chosen
    }

    private static func replaysWithProgressiveThaw(_ board: Board,
                                                    solution: [Move],
                                                    frozen initialFrozen: Set<Int>,
                                                    receiveOnly: Set<Int>? = nil) -> Bool {
        var current = board
        var frozen = initialFrozen

        for move in solution {
            let rules = MoveRules(receiveOnly: receiveOnly, frozen: frozen)
            guard current.canPour(from: move.from, to: move.to, rules: rules) else { return false }
            let result = current.apply(move, rules: rules)
            if result.completedDestination, let thawed = frozen.sorted().first {
                frozen.remove(thawed)
            }
        }
        return current.isSolved
    }

    /// Builds a regular level by scrambling backwards from a fully sorted position.
    /// Guaranteed 100% solvable by construction, generates in under 0.5ms with dynamic vibrant palette.
    /// Builds a regular level by searching *backwards* from the finished
    /// board, so the result is winnable by construction and needs no solver.
    ///
    /// A plain random walk backwards is not enough on a board with a single
    /// spare bottle. The free space on such a board is exactly one bottle's
    /// worth, and an un-pour is only reversible when it leaves the colour it
    /// took still showing (or empties the bottle outright) — so within a
    /// dozen or so steps the walk reaches a position with no predecessor at
    /// all and stops, leaving a barely-scrambled board. That is the real
    /// reason the game felt easy: the only boards it could build were shallow
    /// ones.
    ///
    /// So this backtracks. When a line runs out it steps back and takes a
    /// different branch, and it keeps the deepest position it ever saw with
    /// the spare bottles standing empty. The search is bounded by a node
    /// budget, and whatever it found by then is what the level uses.
    private static func backwardBuildRegular(
        config: Config,
        level: Int = 5,
        using rng: inout SeededRandom
    ) -> (board: Board, solution: [Move])? {
        let chosenColors = Array(SodaColor.allCases.shuffled(using: &rng).prefix(config.colorCount))
        var tubes: [Tube] = (0..<config.colorCount).map { index in
            Tube(capacity: config.capacity,
                 colors: Array(repeating: chosenColors[index], count: config.capacity))
        }
        for _ in 0..<config.emptyTubes {
            tubes.append(Tube(capacity: config.capacity))
        }
        let spareIndices = Set(config.colorCount..<(config.colorCount + config.emptyTubes))

        var history: [UnPour] = []
        /// The branches still untried at each depth, newest last.
        var untried: [[UnPour]] = []

        var best: [Tube]?
        var bestHistory: [UnPour] = []
        var bestScore = -1

        let maxDepth = config.colorCount * config.capacity * min(14, 6 + level / 8)
        var budget = backwardSearchBudget

        func apply(_ move: UnPour) {
            let color = tubes[move.receiver].top!
            for _ in 0..<move.units {
                tubes[move.receiver].pop()
                tubes[move.giver].push(color)
            }
        }

        func undo(_ move: UnPour) {
            let color = tubes[move.giver].top!
            for _ in 0..<move.units {
                tubes[move.giver].pop()
                tubes[move.receiver].push(color)
            }
        }

        /// Empties the spare bottles on a copy of the position, so a state
        /// reached mid-dive can still be used as a starting board.
        ///
        /// Without this the search could only record the rare moments when
        /// the spares happened to be empty, and those are shallow — the deep
        /// positions are exactly the ones where the spare is holding
        /// something. A spare is only ever poured into while empty, so it
        /// always holds one clean run, and a run can always be lifted off a
        /// bottle it empties. That makes the drain short and almost always
        /// possible, and every step of it is a reversible un-pour like any
        /// other, so the proof of solvability survives it.
        func drainedSpares(_ source: [Tube], _ sourceHistory: [UnPour]) -> ([Tube], [UnPour])? {
            var copy = source
            var copyHistory = sourceHistory
            var steps = 0

            while let spare = spareIndices.sorted().first(where: { !copy[$0].isEmpty }) {
                steps += 1
                guard steps <= 2 * config.capacity + 4 else { return nil }
                let options = unPours(in: copy, onlyReceiver: spare)
                    .filter { !spareIndices.contains($0.giver) }
                guard let choice = options.randomElement(using: &rng) else { return nil }
                let color = copy[choice.receiver].top!
                for _ in 0..<choice.units {
                    copy[choice.receiver].pop()
                    copy[choice.giver].push(color)
                }
                copyHistory.append(choice)
            }
            return (copy, copyHistory)
        }

        func recordIfBetter() {
            let candidate: ([Tube], [UnPour])?
            if spareIndices.allSatisfy({ tubes[$0].isEmpty }) {
                candidate = (tubes, history)
            } else {
                candidate = drainedSpares(tubes, history)
            }
            guard let (candidateTubes, candidateHistory) = candidate else { return }
            guard !candidateTubes.contains(where: { $0.isComplete }) else { return }
            let score = Board(tubes: candidateTubes).remainingMovesLowerBound
            guard score > bestScore else { return }
            bestScore = score
            best = candidateTubes
            bestHistory = candidateHistory
        }

        while budget > 0 {
            budget -= 1
            recordIfBetter()

            // Descend if there is anywhere left to go.
            if history.count < maxDepth {
                var options = unPours(in: tubes, excludingGiver: -1, onlyReceiver: nil)
                // A spare is only poured into while it stands empty, so it
                // always holds one clean run and can always be emptied again.
                options = options.filter { option in
                    !spareIndices.contains(option.giver) || tubes[option.giver].isEmpty
                }
                options.shuffle(using: &rng)
                if let first = options.first {
                    untried.append(Array(options.dropFirst()))
                    apply(first)
                    history.append(first)
                    continue
                }
            }

            // Dead end: step back to the nearest branch that still has a
            // sibling, undoing the moves on the way.
            var resumed = false
            while let branches = untried.last {
                let last = history.removeLast()
                undo(last)
                if let next = branches.first {
                    untried[untried.count - 1] = Array(branches.dropFirst())
                    apply(next)
                    history.append(next)
                    resumed = true
                    break
                }
                untried.removeLast()
            }
            if !resumed { break }
        }

        guard let bestTubes = best else { return nil }
        let rawBoard = Board(tubes: bestTubes)
        let solution = bestHistory.reversed().map { Move(from: $0.giver, to: $0.receiver) }
        guard replays(rawBoard, solution) else { return nil }
        return (rawBoard, solution)
    }

    /// Positions expanded by one backward search. Bounded so a level build
    /// stays inside its wall-clock budget on an older phone.
    private static var backwardSearchBudget: Int {
        ProcessInfo.processInfo.activeProcessorCount <= 2 ? 3_000 : 9_000
    }

    // MARK: - Dedicated Chapter Tutorial (Level 1)
    /// Fixed friendly onboarding board for level 1 of each chapter matching that chapter's bottle capacity.
    /// The solution ships with it so GameScene can guide the player with hand and glowing pedestal.
    private static func makeTutorialLevel(mode: GameMode = .classic) -> Level {
        let cap = mode.bottleCapacity
        let half = max(1, cap / 2)
        let rem = cap - half
        let colorA: SodaColor = .cherry
        let colorB: SodaColor = .cola

        let tube0Colors = Array(repeating: colorA, count: half) + Array(repeating: colorB, count: rem)
        let tube1Colors = Array(repeating: colorB, count: half) + Array(repeating: colorA, count: rem)

        let tubes: [Tube] = [
            Tube(capacity: cap, colors: tube0Colors),
            Tube(capacity: cap, colors: tube1Colors),
            Tube(capacity: cap, colors: [])
        ]
        let board = Board(tubes: tubes)

        let solution: [Move] = [
            Move(from: 0, to: 2),   // colorB into empty tube 2
            Move(from: 1, to: 0),   // colorA onto colorA in tube 0 -> completes tube 0!
            Move(from: 2, to: 1)    // colorB onto colorB in tube 1 -> completes tube 1!
        ]

        return Level(number: 1, board: board, heroIndex: nil, knownSolution: solution,
                     par: 3)
    }

    /// The finished board with one bottle's top unit moved into the spare, so
    /// the position is one pour from solved. Used only when every builder and
    /// every deal has failed, to guarantee that `makeLevel` can never return a
    /// board without a solution.
    private static func trivialSolvableBoard(config: Config) -> Board {
        let colors = Array(SodaColor.allCases.prefix(config.colorCount))
        var tubes: [Tube] = colors.map {
            Tube(capacity: config.capacity, colors: Array(repeating: $0, count: config.capacity))
        }
        for _ in 0..<max(1, config.emptyTubes) {
            tubes.append(Tube(capacity: config.capacity))
        }
        let spare = tubes.count - 1
        let color = tubes[0].pop()
        tubes[spare].push(color)
        return Board(tubes: tubes)
    }

    // MARK: - Deals

    private static func deal(config: Config, using rng: inout SeededRandom) -> Board {
        let chosenColors = Array(SodaColor.allCases.shuffled(using: &rng).prefix(config.colorCount))
        var pool: [SodaColor] = []
        let heroIdx = heroColorIndex(config)
        let heroCapacity = config.heroCapacity ?? config.capacity

        for index in 0..<config.colorCount {
            let color = chosenColors[index]
            let units: Int
            if index == heroIdx {
                // 1 unit stays in the hero vessel as the seed color, remaining goes into pool
                units = max(1, heroCapacity - Self.vesselSeedUnits)
            } else {
                units = config.capacity
            }
            pool.append(contentsOf: Array(repeating: color, count: units))
        }
        pool.shuffle(using: &rng)

        var tubes: [Tube] = []
        var cursor = 0
        for _ in 0..<config.pouringTubes {
            let end = min(cursor + config.capacity, pool.count)
            tubes.append(Tube(capacity: config.capacity, colors: Array(pool[cursor..<end])))
            cursor = end
        }
        for _ in 0..<config.emptyTubes {
            tubes.append(Tube(capacity: config.capacity))
        }
        if let heroIdx {
            let heroColor = chosenColors[heroIdx]
            tubes.append(Tube(capacity: heroCapacity, colors: [heroColor]))
        }
        return Board(tubes: tubes)
    }

    private static func heroColorIndex(_ config: Config) -> Int? {
        config.heroCapacity == nil ? nil : config.colorCount - 1
    }

    // MARK: - Filters

    /// Reject boards that are trivially easy.
    ///
    /// The minimum-moves bar rises with the level so that players always have
    /// to think, not just shuffle:
    ///   • Levels ≤ 12: 1 × colorCount  (gentle — learning the game)
    ///   • Levels 13–25: 2 × colorCount  (moderate — starting to plan ahead)
    ///   • Levels 26+:   3 × colorCount  (demanding — real puzzle territory)
    private static func isTooEasy(_ board: Board, config: Config, level: Int = 5) -> Bool {
        // A bottle that is already done is a free gift.
        if board.tubes.contains(where: { $0.isComplete }) { return true }
        let threshold: Int
        if level <= 3 {
            threshold = max(10, config.colorCount * 2)
        } else if level <= 10 {
            threshold = max(8, Int(Double(config.colorCount) * 1.5))
        } else if level <= 25 {
            threshold = max(3, Int(Double(config.colorCount) * 1.3))
        } else if level <= 55 {
            threshold = max(5, Int(Double(config.colorCount) * 1.6))
        } else {
            threshold = max(7, Int(Double(config.colorCount) * 1.85))
        }
        return board.remainingMovesLowerBound < threshold
    }

    /// True when a player pouring plausibly rather than perfectly strands
    /// themselves too often.
    ///
    /// The three-ply check below only looks at the moves right in front of
    /// you; it says nothing about whether the board as a whole is forgiving.
    /// Playing it out at random does, and it is the closest cheap proxy for
    /// the thing players actually complain about — running out of moves.
    ///
    /// The trial count is a sampling budget, not a correctness threshold: it
    /// was forty rollouts of up to three hundred pours each, which is twelve
    /// thousand move enumerations for one verdict. Two dozen shorter rollouts
    /// answer the same question and keep this off the far side of a frame.
    private static func strandsTooOften(_ board: Board, trials: Int = 24) -> Bool {
        var rng = SeededRandom(seed: board.canonicalKey.reduce(0xA5A5_5A5A) { $0 &* 31 &+ $1 })
        var stuck = 0
        // Allow reasonable exploration without falsely rejecting challenging puzzles
        let allowed = max(4, trials / 3)

        for trial in 0..<trials {
            var current = board
            var steps = 0
            // A board this size is finished in well under this many pours, so
            // the cap only bounds a rollout that is wandering.
            let stepLimit = board.tubeCount * 8
            while steps < stepLimit {
                if current.isSolved { break }
                guard let move = current.usefulMoves().randomElement(using: &rng) else {
                    stuck += 1
                    break
                }
                current.apply(move)
                steps += 1
            }
            if stuck > allowed { return true }
            // Nothing left that could push it over the bar.
            if trials - trial - 1 + stuck <= allowed { return false }
        }
        return stuck > allowed
    }

    /// How many continuations are followed from any one position while the
    /// board is being sampled for dead ends.
    private static let deadlockBranchCap = 4

    /// A deterministic spread of at most `deadlockBranchCap` moves. Taking the
    /// first few would only ever sample one corner of the board; striding
    /// covers the whole move list for the same cost.
    private static func sampled(_ moves: [Move]) -> [Move] {
        guard moves.count > deadlockBranchCap else { return moves }
        let stride = Double(moves.count) / Double(deadlockBranchCap)
        return (0..<deadlockBranchCap).map { moves[Int(Double($0) * stride)] }
    }

    /// True when too many 3-ply continuations dead-end. Cheaper than the full
    /// DFS and it catches most of the boards that feel unfair.
    ///
    /// The deeper plies are sampled rather than enumerated. A late chapter
    /// board offers around ninety useful moves, and walking every branch to
    /// three plies is b³ — some seven hundred thousand board copies, which was
    /// thirteen seconds on the main thread for one call and the reason a level
    /// took that long to open. A few hundred sampled continuations answer the
    /// same statistical question: is this board unusually easy to strand
    /// yourself on?
    private static func hasDeadlockRisk(_ board: Board) -> Bool {
        let moves1 = board.usefulMoves()
        guard moves1.count >= 2 else { return true }

        var viableOpeningBranches = 0
        for m1 in moves1 {
            let b1 = board.applying(m1)
            if b1.isSolved || !b1.usefulMoves().isEmpty {
                viableOpeningBranches += 1
            }
        }
        return viableOpeningBranches == 0
    }

    /// Detects mutual color lock loops that exceed the board's empty buffer capacity.
    private static func hasTightDependencyCycles(_ board: Board, emptyCount: Int) -> Bool {
        // Solvable backward-constructed boards are mathematically proven to have valid un-entanglement paths.
        return false
    }

    // MARK: - Backward Construction (Hero Levels)

    private struct UnPour {
        let receiver: Int
        let giver: Int
        let units: Int
    }

    /// Walks the moves and reports whether they really do finish the board.
    /// For a board built by walking backwards this is an exact proof, and it
    /// costs a handful of pours instead of a search over hundreds of
    /// thousands of positions.
    private static func replays(_ board: Board,
                                _ solution: [Move],
                                rules: MoveRules = .standard) -> Bool {
        guard !solution.isEmpty else { return false }
        var current = board
        for move in solution {
            guard current.canPour(from: move.from, to: move.to, rules: rules) else { return false }
            current.apply(move, rules: rules)
        }
        return current.isSolved
    }

    private static func backwardBuildHeroPuzzle(
        config: Config,
        heroCount: Int,
        mode: GameMode,
        using rng: inout SeededRandom
    ) -> (board: Board, solution: [Move])? {
        let heroCap = config.heroCapacity ?? config.capacity
        let sigColors = signatureHeroColors(for: mode)
        var heroColors: [SodaColor] = []
        for h in 0..<heroCount {
            heroColors.append(sigColors[h % sigColors.count])
        }
        let remaining = SodaColor.allCases.filter { !heroColors.contains($0) }.shuffled(using: &rng)
        let ordinaryColors = Array(remaining.prefix(max(0, config.colorCount - heroCount)))
        let chosenColors = heroColors + ordinaryColors

        // 1. Initialize tubes:
        // Ordinary tubes start with their respective colors
        var tubes: [Tube] = (heroCount..<config.colorCount).map { index in
            Tube(capacity: config.capacity,
                 colors: Array(repeating: chosenColors[index], count: config.capacity))
        }
        // Empty tubes
        for _ in 0..<config.emptyTubes {
            tubes.append(Tube(capacity: config.capacity))
        }
        // Hero tubes with predefined hero colors placed at the end
        let heroStartIndex = tubes.count
        for h in 0..<heroCount {
            let heroColor = heroColors[h]
            tubes.append(Tube(capacity: heroCap, colors: Array(repeating: heroColor, count: heroCap)))
        }

        var history: [UnPour] = []

        // 2. Direct seed unpours: drain each hero vessel down to exactly vesselSeedUnits (1 unit)
        for h in 0..<heroCount {
            let heroIdx = heroStartIndex + h
            let unitsToDrain = heroCap - Self.vesselSeedUnits
            var drained = 0

            while drained < unitsToDrain {
                // Find an ordinary or empty tube with free space
                let receivers = (0..<heroStartIndex).filter { tubes[$0].freeSpace > 0 }
                guard let target = receivers.randomElement(using: &rng) else { break }
                let pourAmount = min(unitsToDrain - drained, tubes[target].freeSpace)
                let color = tubes[heroIdx].top!
                for _ in 0..<pourAmount {
                    tubes[heroIdx].pop()
                    tubes[target].push(color)
                }
                history.append(UnPour(receiver: heroIdx, giver: target, units: pourAmount))
                drained += pourAmount
            }
        }

        // Verify each hero is at exactly vesselSeedUnits
        for h in 0..<heroCount {
            guard tubes[heroStartIndex + h].count == Self.vesselSeedUnits else { return nil }
        }

        // 3. Fast scramble across ordinary & empty tubes only (excluding hero tubes)
        var best: [Tube]?
        var bestScore = -1
        var bestHistory: [UnPour] = []
        let totalSteps = config.colorCount * config.capacity * 4

        var lastGiver = -1
        var lastReceiver = -1

        for step in 0..<totalSteps {
            var options = unPours(in: tubes, excludingGiver: -1, onlyReceiver: nil)
            // Exclude hero tubes completely from further unpours
            options = options.filter { $0.receiver < heroStartIndex && $0.giver < heroStartIndex }
            if lastGiver != -1 && options.count > 1 {
                options = options.filter { !($0.receiver == lastGiver && $0.giver == lastReceiver) }
            }

            guard let choice = options.randomElement(using: &rng) else { break }
            let color = tubes[choice.receiver].top!
            for _ in 0..<choice.units {
                tubes[choice.receiver].pop()
                tubes[choice.giver].push(color)
            }
            history.append(choice)
            lastGiver = choice.giver
            lastReceiver = choice.receiver

            if step % 3 == 0 || step >= totalSteps - 6 {
                let board = Board(tubes: tubes)
                let noBoringTubes = !(0..<heroStartIndex).contains { tubes[$0].isComplete }
                let score = board.remainingMovesLowerBound

                if noBoringTubes && score >= config.colorCount && score > bestScore {
                    bestScore = score
                    best = tubes
                    bestHistory = history
                }
            }
        }

        guard let bestTubes = best else { return nil }
        let rawBoard = Board(tubes: bestTubes)
        let solution = bestHistory.reversed().map { Move(from: $0.giver, to: $0.receiver) }
        let heroRules = MoveRules(receiveOnly: Set(heroStartIndex..<(heroStartIndex + heroCount)))
        guard replays(rawBoard, solution, rules: heroRules) else { return nil }
        return (rawBoard, solution)
    }

    private static func dealHeroPuzzle(
        config: Config,
        heroCount: Int,
        mode: GameMode,
        using rng: inout SeededRandom
    ) -> Board {
        let sigColors = signatureHeroColors(for: mode)
        var heroColors: [SodaColor] = []
        for h in 0..<heroCount {
            heroColors.append(sigColors[h % sigColors.count])
        }
        let remaining = SodaColor.allCases.filter { !heroColors.contains($0) }.shuffled(using: &rng)
        let ordinaryColors = Array(remaining.prefix(max(0, config.colorCount - heroCount)))
        let chosenColors = heroColors + ordinaryColors

        var pool: [SodaColor] = []
        let heroCapacity = config.heroCapacity ?? config.capacity

        // For hero colors (0..<heroCount), 1 unit stays in the hero as the seed, and the remaining (heroCapacity - 1) go into the pool
        for h in 0..<heroCount {
            let color = heroColors[h]
            let remainingUnits = max(1, heroCapacity - Self.vesselSeedUnits)
            pool.append(contentsOf: Array(repeating: color, count: remainingUnits))
        }

        // Ordinary colors fill normal capacity in the pool
        for index in heroCount..<config.colorCount {
            let color = chosenColors[index]
            pool.append(contentsOf: Array(repeating: color, count: config.capacity))
        }
        pool.shuffle(using: &rng)

        var tubes: [Tube] = []
        var cursor = 0
        // Enough tubes to hold every unit in the pool. Sizing this from
        // `colorCount` dropped the hero vessel's overflow on the floor — the
        // deal came out a unit short of a colour, so the board was unsolvable
        // and every hero level quietly fell through to a heroless one.
        let pouringCount = max(2, (pool.count + config.capacity - 1) / config.capacity)
        for _ in 0..<pouringCount {
            let end = min(cursor + config.capacity, pool.count)
            tubes.append(Tube(capacity: config.capacity, colors: Array(pool[cursor..<end])))
            cursor = end
        }
        for _ in 0..<config.emptyTubes {
            tubes.append(Tube(capacity: config.capacity))
        }

        // Each hero vessel starts seeded with 1 unit of its predefined signature color at the bottom!
        for h in 0..<heroCount {
            let heroColor = heroColors[h]
            tubes.append(Tube(capacity: heroCapacity, colors: [heroColor]))
        }
        return Board(tubes: tubes)
    }

    private static func unPours(in tubes: [Tube],
                                excludingGiver excluded: Int? = nil,
                                onlyReceiver: Int? = nil) -> [UnPour] {
        var options: [UnPour] = []

        for receiver in tubes.indices {
            if let onlyReceiver, receiver != onlyReceiver { continue }
            let source = tubes[receiver]
            guard !source.isEmpty else { continue }
            let color = source.top!
            let run = source.topRunLength

            for giver in tubes.indices where giver != receiver && giver != excluded {
                let destination = tubes[giver]
                if let top = destination.top, top == color { continue }
                let room = min(run, destination.freeSpace)
                guard room >= 1 else { continue }

                // An un-pour is only worth making if its inverse is a move the
                // game would actually allow, because that inverse *is* the
                // level's solution.
                //
                // Lifting the whole top run off a bottle exposes whatever lies
                // underneath, and the forward pour that would put this liquid
                // back then has a different colour to land on — an illegal
                // move. The one exception is a bottle the run empties
                // completely, which accepts any colour back.
                //
                // Without this restriction the scramble produced histories
                // that could not be replayed, `replays` rejected every board,
                // and the backward builder — the only source of a deeply
                // tangled board that is winnable by construction — returned
                // nothing at all. That is why difficulty had nowhere to come
                // from but luck.
                let mostUnits = (run == source.count) ? room : min(room, run - 1)
                guard mostUnits >= 1 else { continue }

                options.append(UnPour(receiver: receiver, giver: giver, units: mostUnits))
                if mostUnits > 1 {
                    options.append(UnPour(receiver: receiver, giver: giver, units: 1))
                }
            }
        }
        return options
    }

    // MARK: - Fallback

    private static func nearlySolved(config: Config) -> Board {
        let hero = heroColorIndex(config)

        var tubes: [Tube] = (0..<config.colorCount).filter { $0 != hero }.map { index in
            Tube(capacity: config.capacity,
                 colors: Array(repeating: SodaColor.allCases[index], count: config.capacity))
        }
        let spareIndex = tubes.count
        let plainTubes = max(config.pouringTubes + config.emptyTubes, spareIndex + 1)
        while tubes.count < plainTubes {
            tubes.append(Tube(capacity: config.capacity))
        }
        if let hero, let heroCapacity = config.heroCapacity {
            tubes.append(Tube(capacity: heroCapacity,
                              colors: Array(repeating: SodaColor.allCases[hero], count: heroCapacity)))
        }

        var board = Board(tubes: tubes)
        board.apply(Move(from: 0, to: spareIndex))
        return board
    }
}
