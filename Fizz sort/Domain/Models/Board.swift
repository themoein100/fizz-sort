//
//  Board.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import Foundation

/// A pour from one bottle to another.
nonisolated struct Move: Hashable {
    let from: Int
    let to: Int
}

/// The result of performing a pour, used by the presentation layer to animate.
nonisolated struct PourResult {
    let move: Move
    let color: SodaColor
    /// How many units of liquid actually travelled.
    let amount: Int
    /// True when the destination became a finished bottle because of this pour.
    let completedDestination: Bool
}

/// A single bottle: a bottom-to-top stack of colors, packed into one word so
/// that hashing millions of states in the solver stays cheap.
nonisolated struct Tube: Hashable {
    /// Slots are one byte each and the count lives in the top byte, so a bottle
    /// can hold at most 7 units.
    static let maxCapacity = 7

    /// Low 56 bits: 7 slots of 8 bits, slot 0 is the bottom. High 8 bits: count.
    private var storage: UInt64
    let capacity: Int

    init(capacity: Int) {
        precondition((1...Tube.maxCapacity).contains(capacity), "capacity out of range")
        self.capacity = capacity
        self.storage = 0
    }

    init(capacity: Int, colors: [SodaColor]) {
        self.init(capacity: capacity)
        precondition(colors.count <= capacity, "more colors than the bottle holds")
        for color in colors { push(color) }
    }

    // MARK: - Reading

    var count: Int { Int(storage >> 56) }
    var isEmpty: Bool { count == 0 }
    var isFull: Bool { count == capacity }
    var freeSpace: Int { capacity - count }

    /// Color at `index`, where 0 is the bottom of the bottle.
    subscript(index: Int) -> SodaColor {
        precondition(index >= 0 && index < count, "slot index out of range")
        let raw = UInt8((storage >> UInt64(index * 8)) & 0xFF)
        // Colors only ever enter through `push`, so the raw value is always valid.
        return SodaColor(rawValue: raw)!
    }

    var top: SodaColor? { isEmpty ? nil : self[count - 1] }

    /// How many units of the top color sit on top of the stack.
    var topRunLength: Int {
        guard let top else { return 0 }
        var run = 0
        var i = count - 1
        while i >= 0, self[i] == top {
            run += 1
            i -= 1
        }
        return run
    }

    /// True when every unit in the bottle is the same color (empty counts).
    var isUniform: Bool {
        isEmpty || topRunLength == count
    }

    /// A bottle that no longer needs to be touched: full and single-colored.
    var isComplete: Bool {
        isFull && isUniform
    }

    /// Packed bits, used to make permutations of identical bottles hash alike.
    var signature: UInt64 { storage }

    // MARK: - Writing

    mutating func push(_ color: SodaColor) {
        precondition(!isFull, "cannot push into a full bottle")
        let index = count
        storage &= ~(UInt64(0xFF) << UInt64(index * 8))
        storage |= UInt64(color.rawValue) << UInt64(index * 8)
        setCount(index + 1)
    }

    @discardableResult
    mutating func pop() -> SodaColor {
        precondition(!isEmpty, "cannot pop an empty bottle")
        let color = self[count - 1]
        setCount(count - 1)
        // The stale byte stays in `storage`; clear it so equal stacks hash equal.
        storage &= ~(UInt64(0xFF) << UInt64(count * 8))
        return color
    }

    private mutating func setCount(_ newCount: Int) {
        storage = (storage & 0x00FF_FFFF_FFFF_FFFF) | (UInt64(newCount) << 56)
    }

    /// Bottom-to-top list of colors, for rendering and debugging.
    var colors: [SodaColor] {
        (0..<count).map { self[$0] }
    }
}

/// The extra restrictions a level puts on pouring.
///
/// The solver used to know about exactly one of these — the oversized vessel —
/// and guessed at it from the tube capacities. Everything else the game
/// enforces (hero bottles that only receive, bottles encased in ice, blueprint
/// levels where any colour may land on any other) was invisible to it, so it
/// happily "proved" positions solvable through moves the board refuses, and
/// "proved" positions dead that a thaw would have reopened. Passing the real
/// rules in keeps the search and the game playing the same game.
nonisolated struct MoveRules: Hashable {
    /// Bottles that may be poured into but never out of. `nil` means "work it
    /// out from the board", which finds the oversized vessel and nothing else.
    var receiveOnly: Set<Int>?
    /// Bottles frozen solid: not a source, not a destination, until they thaw.
    var frozen: Set<Int>
    /// Blueprint levels let any colour sit on any other.
    var allowAnyColor: Bool

    init(receiveOnly: Set<Int>? = nil, frozen: Set<Int> = [], allowAnyColor: Bool = false) {
        self.receiveOnly = receiveOnly
        self.frozen = frozen
        self.allowAnyColor = allowAnyColor
    }

    /// Plain sorting: derive the vessel, no ice, colours must match.
    static let standard = MoveRules()
}

/// A full puzzle position.
nonisolated struct Board: Hashable {
    private(set) var tubes: [Tube]
    let capacity: Int

    init(tubes: [Tube]) {
        precondition(!tubes.isEmpty, "a board needs at least one bottle")
        self.capacity = tubes[0].capacity
        self.tubes = tubes
    }

    init(capacity: Int, contents: [[SodaColor]]) {
        self.init(tubes: contents.map { Tube(capacity: capacity, colors: $0) })
    }

    var tubeCount: Int { tubes.count }

    subscript(index: Int) -> Tube { tubes[index] }

    /// Every bottle is empty or finished.
    var isSolved: Bool {
        tubes.allSatisfy { $0.isEmpty || $0.isComplete }
    }

    /// Checks whether the non-empty tubes on the board match the target blueprint recipes.
    func matches(targetPattern: [[SodaColor]]) -> Bool {
        let nonEmptyTubes = tubes.filter { !$0.isEmpty }.map { $0.colors }
        guard nonEmptyTubes.count == targetPattern.count else { return false }

        var remainingTargets = targetPattern
        for colors in nonEmptyTubes {
            guard let idx = remainingTargets.firstIndex(of: colors) else { return false }
            remainingTargets.remove(at: idx)
        }
        return remainingTargets.isEmpty
    }

    /// Returns the indices of the tubes that currently match one of the target recipes.
    func matchedTargetIndices(for targetPattern: [[SodaColor]]) -> Set<Int> {
        var matched = Set<Int>()
        var remainingTargets = targetPattern
        for (i, tube) in tubes.enumerated() where !tube.isEmpty {
            if let idx = remainingTargets.firstIndex(of: tube.colors) {
                matched.insert(i)
                remainingTargets.remove(at: idx)
            }
        }
        return matched
    }

    // MARK: - Moves

    /// Identifies this exact starting position. Used to look up answers that
    /// were worked out ahead of time; if the generator ever changes, the
    /// fingerprint stops matching and the lookup misses instead of lying.
    var fingerprint: UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for tube in tubes {
            hash = (hash ^ tube.signature) &* 0x0000_0100_0000_01B3
            hash = (hash ^ UInt64(tube.capacity)) &* 0x0000_0100_0000_01B3
        }
        return hash
    }

    /// The oversized vessel, on the boards built around one. It is the only
    /// bottle whose capacity differs from the rest.
    var vesselIndex: Int? {
        guard let capacity = tubes.first?.capacity,
              tubes.contains(where: { $0.capacity != capacity }) else { return nil }
        return tubes.indices.max { tubes[$0].capacity < tubes[$1].capacity }
    }

    /// The bottles that may only receive, under `rules`.
    func receiveOnlyIndices(_ rules: MoveRules = .standard) -> Set<Int> {
        if let explicit = rules.receiveOnly { return explicit }
        if let vessel = vesselIndex { return [vessel] }
        return []
    }

    /// How many units a pour would move, or `nil` if the pour is illegal.
    func pourAmount(from source: Int, to destination: Int, rules: MoveRules = .standard) -> Int? {
        guard source != destination else { return nil }
        guard !rules.frozen.contains(source), !rules.frozen.contains(destination) else { return nil }
        // The special vessel only ever receives. Letting liquid back out of it
        // undoes the one thing the level is asking for, and the solver has to
        // agree with the rule or its hints would suggest moves that the board
        // then refuses.
        guard !receiveOnlyIndices(rules).contains(source) else { return nil }
        let src = tubes[source]
        let dst = tubes[destination]
        guard let movingColor = src.top, !dst.isFull else { return nil }
        if !rules.allowAnyColor {
            if let destinationTop = dst.top, destinationTop != movingColor { return nil }
        }
        return min(src.topRunLength, dst.freeSpace)
    }

    func canPour(from source: Int, to destination: Int, rules: MoveRules = .standard) -> Bool {
        pourAmount(from: source, to: destination, rules: rules) != nil
    }

    /// Every move the player may make right now. Unlike `usefulMoves`, this
    /// deliberately keeps moves that are strategically redundant: they still
    /// matter to the visible game (for example a player can move a completed
    /// stack into an empty bottle while exploring a mystery board). Use this
    /// when deciding whether the player is physically out of moves.
    func legalMoves(rules: MoveRules = .standard) -> [Move] {
        var moves: [Move] = []
        for source in tubes.indices where !tubes[source].isEmpty {
            for destination in tubes.indices where destination != source {
                if pourAmount(from: source, to: destination, rules: rules) != nil {
                    moves.append(Move(from: source, to: destination))
                }
            }
        }
        return moves
    }

    /// Every legal pour, with only the redundancies that are *provably*
    /// redundant taken out. Anything a search built on this misses, the
    /// position genuinely does not have — which is what lets an exhausted
    /// search be read as "this board is dead" instead of "the search gave up".
    ///
    /// Two prunings survive, and both leave the reachable set of positions
    /// untouched because `canonicalKey` cannot tell the two results apart:
    ///
    ///  * Tipping a whole single-colour bottle into an empty bottle of the same
    ///    size relabels which bottle is which and nothing else.
    ///  * Empty bottles of the same size are interchangeable, so pouring into
    ///    the first of them stands in for pouring into any of them.
    ///
    /// The old version also threw away *partial* pours into an empty bottle and
    /// pours into an empty vessel, neither of which is a relabelling, and then
    /// put the discarded moves back only when nothing else was legal. That is
    /// what let a board with a free bottle still be reported as a dead end.
    func usefulMoves(rules: MoveRules = .standard) -> [Move] {
        var moves: [Move] = []
        let settled = settledColors()
        let receiveOnly = receiveOnlyIndices(rules)

        for source in tubes.indices {
            let src = tubes[source]
            // Nothing to gain from disturbing an empty bottle, or a finished
            // one whose colour has nothing left outstanding anywhere.
            if src.isEmpty { continue }
            if src.isComplete, let top = src.top, settled.contains(top) { continue }

            // One representative empty destination per bottle size.
            var emptySizesUsed = Set<Int>()

            for destination in tubes.indices where destination != source {
                let dst = tubes[destination]
                guard let amount = pourAmount(from: source, to: destination, rules: rules) else { continue }

                if dst.isEmpty && !receiveOnly.contains(destination) {
                    guard emptySizesUsed.insert(dst.capacity).inserted else { continue }
                    // A relabelling only when the entire stack travels into a
                    // bottle of the same size.
                    if src.isUniform, amount == src.count, dst.capacity == src.capacity { continue }
                }

                moves.append(Move(from: source, to: destination))
            }
        }

        return moves
    }

    /// Colours that are completely accounted for: every unit of them already
    /// sits inside a finished bottle, so no finished bottle of that colour ever
    /// needs to be opened again.
    ///
    /// The check has to be a census rather than "is this bottle full", because
    /// a hero vessel holds more than an ordinary bottle — six units against
    /// four — so a colour can be sitting in a "complete" 4/4 bottle and still
    /// owe two units to the vessel. Treating that bottle as done made the level
    /// unwinnable: nothing was ever allowed to pour out of it again. The same
    /// applies whenever a colour spans two bottles.
    func settledColors() -> Set<SodaColor> {
        var total: [SodaColor: Int] = [:]
        var housed: [SodaColor: Int] = [:]

        for tube in tubes {
            guard !tube.isEmpty else { continue }
            for color in tube.colors { total[color, default: 0] += 1 }
            if tube.isComplete, let color = tube.top {
                housed[color, default: 0] += tube.count
            }
        }

        var result: Set<SodaColor> = []
        for (color, count) in total where housed[color] == count { result.insert(color) }
        return result
    }

    /// Applies a legal pour in place.
    @discardableResult
    mutating func apply(_ move: Move, rules: MoveRules = .standard) -> PourResult {
        guard let amount = pourAmount(from: move.from, to: move.to, rules: rules) else {
            preconditionFailure("apply called with an illegal move \(move)")
        }
        let color = tubes[move.from].top!
        for _ in 0..<amount {
            tubes[move.from].pop()
            tubes[move.to].push(color)
        }
        let completed = tubes[move.to].isComplete
        return PourResult(move: move,
                          color: color,
                          amount: amount,
                          completedDestination: completed)
    }

    func applying(_ move: Move, rules: MoveRules = .standard) -> Board {
        var copy = self
        copy.apply(move, rules: rules)
        return copy
    }

    // MARK: - Solver support

    /// Positions that differ only by swapping equivalent bottles are the same
    /// puzzle. Capacity is part of a bottle's identity: two stacks with the
    /// same liquid but different capacities do not have the same legal moves
    /// or completion state. The search adds rule roles (hero, ice) separately.
    var canonicalKey: [UInt64] {
        tubes.map { tube in
            // The high byte of `signature` stores the liquid count (0...7).
            // Replace it with a compact (capacity, count) pair, leaving every
            // liquid slot untouched in the low 56 bits.
            let identity = UInt64((tube.capacity << 3) | tube.count) << 56
            return (tube.signature & 0x00FF_FFFF_FFFF_FFFF) | identity
        }.sorted()
    }

    /// Lower bound on the pours still needed. Two bounds, larger one wins, both
    /// admissible so A* stays optimal.
    ///
    ///  1. Per bottle: a bottle holding `b` colored blocks needs at least `b - 1`
    ///     pours out of it, and pours out of different bottles are different pours.
    ///  2. Per color: a color split across `b` blocks needs at least `b - 1` pours
    ///     to merge, and a single pour only ever moves one color.
    var remainingMovesLowerBound: Int {
        var perBottle = 0
        var blocksPerColor = [Int](repeating: 0, count: SodaColor.allCases.count)

        for tube in tubes where !tube.isEmpty {
            var blocks = 1
            blocksPerColor[Int(tube[0].rawValue)] += 1
            if tube.count > 1 {
                for i in 1..<tube.count where tube[i] != tube[i - 1] {
                    blocks += 1
                    blocksPerColor[Int(tube[i].rawValue)] += 1
                }
            }
            perBottle += blocks - 1
        }

        let perColor = blocksPerColor.reduce(0) { $0 + max($1 - 1, 0) }
        return max(perBottle, perColor)
    }

    /// Exchanges the top unit of two bottles. The smallest change that can
    /// reopen a stuck board, and it keeps every colour's count intact, so the
    /// level stays winnable in principle.
    mutating func swapTopUnits(_ a: Int, _ b: Int) {
        guard a != b, !tubes[a].isEmpty, !tubes[b].isEmpty else { return }
        let fromA = tubes[a].pop()
        let fromB = tubes[b].pop()
        tubes[a].push(fromB)
        tubes[b].push(fromA)
    }

    /// Exchanges two existing liquid units while preserving every colour's
    /// total count. Used only by the verified deadlock recovery when a
    /// top-to-top exchange cannot reopen a truly stuck board.
    @discardableResult
    mutating func swapUnits(in firstTube: Int, at firstOffset: Int,
                            with secondTube: Int, at secondOffset: Int) -> Bool {
        guard tubes.indices.contains(firstTube), tubes.indices.contains(secondTube),
              firstTube != secondTube,
              tubes[firstTube].colors.indices.contains(firstOffset),
              tubes[secondTube].colors.indices.contains(secondOffset) else { return false }

        var first = tubes[firstTube].colors
        var second = tubes[secondTube].colors
        let colour = first[firstOffset]
        first[firstOffset] = second[secondOffset]
        second[secondOffset] = colour
        tubes[firstTube] = Tube(capacity: tubes[firstTube].capacity, colors: first)
        tubes[secondTube] = Tube(capacity: tubes[secondTube].capacity, colors: second)
        return true
    }

    /// Recolours one visible top unit for a mathematically verified recovery.
    /// This keeps the bottle size and every other layer unchanged.
    mutating func replaceTopUnit(at index: Int, with color: SodaColor) -> Bool {
        guard tubes.indices.contains(index), !tubes[index].isEmpty else { return false }
        _ = tubes[index].pop()
        tubes[index].push(color)
        return true
    }

    /// Reshuffles the loose liquid until the board is playable again. Every
    /// candidate goes through the solver first, under the same rules the game
    /// plays by, so a reshuffle can never hand back a dead board.
    ///
    /// Bottles the rules single out are left exactly as they are. Refilling a
    /// frozen bottle rearranges liquid the player cannot reach, and refilling a
    /// receive-only vessel puts colours somewhere nothing can ever pour them
    /// out of; both used to turn a stuck board into an unwinnable one.
    @discardableResult
    mutating func magicReshuffle(rules: MoveRules = .standard) -> Bool {
        let untouchable = rules.frozen.union(receiveOnlyIndices(rules))
        let activeIndices = tubes.indices.filter {
            !tubes[$0].isComplete && !untouchable.contains($0)
        }
        guard activeIndices.count >= 2 else { return false }

        var allColors: [SodaColor] = []
        var capacities: [Int] = []
        for idx in activeIndices {
            allColors.append(contentsOf: tubes[idx].colors)
            capacities.append(tubes[idx].capacity)
        }

        guard !allColors.isEmpty else { return false }

        var rng = SystemRandomNumberGenerator()

        // Up to 200 shuffles. Tight solver budget so this stays fast on big boards.
        for attempt in 0..<200 {
            let shuffled = allColors.shuffled(using: &rng)
            var tempTubes = tubes
            var colorCursor = 0

            for (i, tubeIdx) in activeIndices.enumerated() {
                let cap = capacities[i]
                let count = min(cap, shuffled.count - colorCursor)
                if count > 0 {
                    let tubeColors = Array(shuffled[colorCursor..<(colorCursor + count)])
                    colorCursor += count
                    tempTubes[tubeIdx] = Tube(capacity: cap, colors: tubeColors)
                } else {
                    tempTubes[tubeIdx] = Tube(capacity: cap, colors: [])
                }
            }

            let candidateBoard = Board(tubes: tempTubes)
            guard !candidateBoard.isSolved else { continue }
            guard !candidateBoard.usefulMoves(rules: rules).isEmpty else { continue }

            // Light check first, full check once we are struggling. `isSolvable`
            // is only ever true when the search actually walked a winning line,
            // so a pass here is a proof and not an assumption.
            let nodeLimit = attempt < 50 ? 50_000 : 300_000
            guard Solver.isSolvable(candidateBoard, rules: rules, nodeLimit: nodeLimit) else { continue }

            self = candidateBoard
            return true
        }

        return false
    }
}
