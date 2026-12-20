//
//  Level.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import Foundation

/// Which way the big vessel leans.
nonisolated enum Slant {
    case left
    case right
}

/// The oversized vessels a board can be built around.
nonisolated enum VesselForm {
    /// A long cylinder.
    case tube
    /// The same, drawn longer and thinner.
    case longTube
    /// A tube whose opening is a funnel part-way up its side, so the pour goes
    /// in there rather than over the end.
    case sideSpout
}

/// Placement for hero novelty vessel in arcade lab layouts
nonisolated enum HeroPlacement: Equatable {
    case center
    case left
    case right
    case splitWings
}

/// How a board is arranged on screen.
nonisolated enum BoardStyle: Equatable {
    /// Bottles in balanced horizontal rows, with top hero vessel(s) if present.
    case rows
    /// Pyramid / Staggered triangular layout (fewer bottles on top, wider on bottom)
    case pyramid
    /// Inverted pyramid layout (wider on top, fewer on bottom)
    case invertedPyramid
    /// Flanked Arcade Lab: position of hero chamber (left, center, right, split wings)
    case flankedLab(placement: HeroPlacement, heroCount: Int)
    /// Giant chapter mega-bottle anchored in center, flanked by ordinary bottles on left & right wings
    case grandCenterpiece
}

/// The thematic archetype and special mechanic of a stage.
nonisolated enum StageType: Equatable {
    /// Pure Water/Soda Sort puzzle
    case classic
    /// Mystery level: partially hidden slots with '?'
    case mystery(hiddenCount: Int)
    /// Deep Mystery level: ALL buried slots are '?' until uncovered!
    case deepMystery
    /// Carbonated Fizz Rush: bottles start pre-charged with fizz!
    case fizzSurge(initialFizzLevels: [Int])
    /// Hero Novelty Stage with custom handcrafted fantasy/animal vessel
    case hero(name: String)
    /// Dual Hero Milestone Stage with two distinct novelty vessels
    case dualHero(name1: String, name2: String)
    /// Triple Hero Grand Stage with three distinct novelty vessels
    case tripleHero(name1: String, name2: String, name3: String)
    /// Flanked Arcade Laboratory Stage
    case arcadeLab(heroName: String, layoutName: String)
    /// Frozen Bottle Stage: colored liquids visible through crystal ice, unfreezes upon completing any bottle
    case frozenBottle(frozenCount: Int)
    /// Hybrid Frozen & Mystery Stage: combination of crystal ice and hidden '?' slots
    case frozenMystery(frozenCount: Int, hiddenCount: Int)
    /// Master Alchemist Recipe Target Stage (Matches exact target blueprint pattern)
    case masterRecipe(chapter: Int, levelInChapter: Int, name: String)
    /// Master Chapter 3: Find the Key Stage (Submerged golden key to uncover and lodge in bottle opening)
    case findKey(chapter: Int, levelInChapter: Int, name: String, keyDepth: Int)
    /// Grand Centerpiece Mega-Bottle Stage: Giant chapter bottle in center flanked by side wings
    case grandCenterpiece(name: String, capacity: Int)

    var title: String {
        switch self {
        case .classic:
            return "Classic"
        case .mystery:
            return "❓ Mystery"
        case .deepMystery:
            return "❓ Deep Mystery"
        case .fizzSurge:
            return "⚡ Fizz Surge"
        case .frozenBottle(let count):
            return "🧊 Frozen \(count > 1 ? "\(count) Bottles" : "Bottle")"
        case .frozenMystery(let count, _):
            return "🧊 ❓ Frost & Mystery (\(count > 1 ? "\(count) Ice" : "Ice"))"
        case .hero(let name):
            return "👑 \(name.capitalized)"
        case .dualHero(let n1, let n2):
            return "🔥 \(n1.capitalized) & \(n2.capitalized)"
        case .tripleHero(let n1, let n2, let n3):
            return "✨ \(n1.capitalized), \(n2.capitalized) & \(n3.capitalized)"
        case .arcadeLab(let name, let layout):
            return "🧪 \(name.capitalized) \(layout)"
        case .grandCenterpiece(let name, let cap):
            return "🏺 \(name) (\(cap) Layers)"
        case .masterRecipe(let ch, let lvl, let name):
            return ch == 1 ? "⚗️ Master \(lvl): \(name)" : "💀 Abyss \(lvl): \(name)"
        case .findKey(_, let lvl, let name, _):
            return "🗝️ Relic \(lvl): \(name)"
        }
    }
}

/// A generated, playable level.
nonisolated struct Level {
    let number: Int
    let board: Board
    /// Indices of the novelty/special hero vessels (e.g. 1 on single hero, 2 on dual hero, 3 on triple hero).
    let heroIndices: Set<Int>
    /// Index of the primary novelty vessel (for backwards compatibility).
    var heroIndex: Int? { heroIndices.sorted().first }
    /// Indices of bottles in the standard grid that feature handcrafted novelty shapes (animal, fantasy, potion)
    let noveltyIndices: Set<Int>
    /// Indices of bottles that start encased in ice / frozen.
    let frozenIndices: Set<Int>
    /// For levels built by walking backwards from the finished position: the
    /// pours that undo that walk. Not necessarily short, but guaranteed to win,
    /// which is what proves the level is finishable without running a search.
    let knownSolution: [Move]?
    /// How many slots start hidden behind a "?".
    let hiddenSlots: Int
    /// Length of the shortest solution, measured while the level was built.
    let par: Int?
    /// How the board is arranged on screen.
    let style: BoardStyle
    /// The stage archetype and mechanic.
    let stageType: StageType
    /// Starting carbonation / fizz for each tube.
    let initialFizz: [Int]
    /// Target recipe / blueprint pattern for Master stages. Each inner array defines the required bottom-to-top colors of a bottle.
    let targetPattern: [[SodaColor]]?
    /// Optimal countdown time in seconds.
    let timeLimit: TimeInterval
    /// Index of the bottle that houses the submerged golden key (in Find the Key mode).
    let keyBottleIndex: Int?
    /// Layer depth (0 = bottom layer) of the submerged key.
    let keyDepth: Int?

    init(number: Int, board: Board, heroIndex: Int? = nil,
         heroIndices: Set<Int>? = nil,
         noveltyIndices: Set<Int> = [],
         frozenIndices: Set<Int> = [],
         knownSolution: [Move]? = nil, hiddenSlots: Int = 0,
         par: Int? = nil, style: BoardStyle = .rows,
         stageType: StageType = .classic,
         initialFizz: [Int] = [],
         targetPattern: [[SodaColor]]? = nil,
         timeLimit: TimeInterval = 60,
         keyBottleIndex: Int? = nil,
         keyDepth: Int? = nil) {
        self.number = number
        self.board = board
        if let heroIndices {
            self.heroIndices = heroIndices
        } else if let heroIndex {
            self.heroIndices = [heroIndex]
        } else {
            self.heroIndices = []
        }
        self.noveltyIndices = noveltyIndices
        self.frozenIndices = frozenIndices
        self.knownSolution = knownSolution
        self.hiddenSlots = hiddenSlots
        self.par = par
        self.style = style
        self.stageType = stageType
        self.initialFizz = initialFizz
        self.targetPattern = targetPattern
        self.timeLimit = timeLimit
        self.keyBottleIndex = keyBottleIndex
        self.keyDepth = keyDepth
    }

    var isHeroLevel: Bool { !heroIndices.isEmpty }
    var isDualHeroLevel: Bool { heroIndices.count == 2 }
    var isTripleHeroLevel: Bool { heroIndices.count >= 3 }
    var isFrozenBottleLevel: Bool { !frozenIndices.isEmpty }
    var isGrandCenterpiece: Bool {
        if case .grandCenterpiece = style { return true }
        if case .grandCenterpiece = stageType { return true }
        return false
    }
    var isFlankedLab: Bool {
        if case .flankedLab = style { return true }
        return false
    }
    var hasHiddenLayers: Bool { hiddenSlots > 0 || isDeepMystery }
    var isDeepMystery: Bool {
        if case .deepMystery = stageType { return true }
        return false
    }
    var isFizzSurge: Bool {
        if case .fizzSurge = stageType { return true }
        return false
    }
    var isMasterLevel: Bool {
        switch stageType {
        case .masterRecipe, .findKey: return true
        default: return targetPattern != nil || isKeyLevel
        }
    }
    var isKeyLevel: Bool { keyBottleIndex != nil }

    var masterLevelInChapter: Int? {
        switch stageType {
        case .masterRecipe(_, let lvl, _): return lvl
        case .findKey(_, let lvl, _, _): return lvl
        default: return nil
        }
    }

    var masterChapterNumber: Int? {
        switch stageType {
        case .masterRecipe(let ch, _, _): return ch
        case .findKey(let ch, _, _, _): return ch
        default: return nil
        }
    }
}
