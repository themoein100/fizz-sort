//
//  GameSession.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import Foundation

/// Thread-safe cancellation flag for the bounded, background board proof.
/// It is intentionally tiny: the solver reads it periodically without ever
/// touching SpriteKit or session state off the main thread.
nonisolated private final class SolvabilityCancellation: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }
}

/// Everything the scene needs to animate one pour.
nonisolated struct PourOutcome {
    let result: PourResult
    /// Fizz level of the destination bottle after the pour, 0...maxFizz.
    let destinationFizz: Int
    /// The destination was already saturated and foamed over.
    let didOverflow: Bool
    let solvedLevel: Bool
    /// Index of a frozen bottle that shattered and unlocked on this pour, if any.
    let unfrozenBottle: Int?
    /// Whether the golden key was freed and lodged on this pour.
    let keyFreed: Bool

    init(result: PourResult, destinationFizz: Int, didOverflow: Bool, solvedLevel: Bool, unfrozenBottle: Int?, keyFreed: Bool = false) {
        self.result = result
        self.destinationFizz = destinationFizz
        self.didOverflow = didOverflow
        self.solvedLevel = solvedLevel
        self.unfrozenBottle = unfrozenBottle
        self.keyFreed = keyFreed
    }
}

final class GameSession {

    /// Exactly one low-priority proof runs at a time across game sessions.
    /// This protects older phones from several expensive searches competing
    /// with SpriteKit's render loop after fast consecutive pours.
    private static let backgroundSolverQueue = DispatchQueue(
        label: "com.fizzsort.background-solver",
        qos: .utility
    )

    /// Tuned so every probe yields quickly even on a low-core phone. A budget
    /// overrun is an honest "unknown", never a false deadlock. Faster devices
    /// get a wider proof window without making the main thread wait.
    private static var backgroundNodeLimit: Int {
        let process = ProcessInfo.processInfo
        if process.activeProcessorCount <= 2 || process.physicalMemory < 2_500_000_000 {
            return 10_000
        }
        if process.activeProcessorCount <= 4 {
            return 24_000
        }
        return 45_000
    }

    /// A bottle at this carbonation level foams over on the next pour into it.
    static let maxFizz = 3

    /// Extra moves added to the counter when a bottle foams over.
    static let overflowPenalty = 2

    private struct Snapshot {
        let board: Board
        let fizz: [Int]
        let hidden: [UInt8]
        let frozenTubes: Set<Int>
        let moveCount: Int
        let penalty: Int
        let usedExtraBottle: Bool
        let isKeyRetrieved: Bool

        init(board: Board, fizz: [Int], hidden: [UInt8], frozenTubes: Set<Int>,
             moveCount: Int, penalty: Int, usedExtraBottle: Bool, isKeyRetrieved: Bool = false) {
            self.board = board
            self.fizz = fizz
            self.hidden = hidden
            self.frozenTubes = frozenTubes
            self.moveCount = moveCount
            self.penalty = penalty
            self.usedExtraBottle = usedExtraBottle
            self.isKeyRetrieved = isKeyRetrieved
        }
    }

    private(set) var level: Level
    private(set) var board: Board
    /// Carbonation per bottle, same indexing as `board.tubes`.
    private(set) var fizz: [Int]
    /// Mystery levels: which slots are still behind a "?", one bit per slot,
    /// bit 0 being the bottom of the bottle. A slot is revealed for good once
    /// it has been on top.
    ///
    /// This used to be a single depth per bottle — everything below slot N was
    /// hidden — so a mystery bottle was always a solid block of question marks
    /// sitting under the part you could read. Question marks now sit wherever
    /// the level put them, exactly like the colours do, and two in a row are
    /// as ordinary as two blues in a row.
    private(set) var hidden: [UInt8]
    /// Bottles encased in ice that cannot pour or be poured into until thawed
    private(set) var frozenTubes: Set<Int>
    private(set) var moveCount: Int = 0
    private(set) var penaltyMoves: Int = 0
    private(set) var usedExtraBottle = false

    /// The immediate last move made (used to prevent ping-pong loops in hints and detection)
    private(set) var lastMove: Move?
    /// Number of consecutive returns to an *exact* earlier board state.
    /// Bottle positions are included, so moving a stack into a spare bottle is
    /// not mistaken for a loop merely because it is symmetric to the solver.
    private(set) var recentCycleCount: Int = 0
    /// Stores recently swapped tube pairs to strictly avoid reversing recent rescues (anti-ping-pong guarantee)
    private(set) var recentRescuePairs: [Set<Int>] = []
    /// True if an automatic rescue was performed for the current board state and no player move has happened yet
    private(set) var hasRescuedCurrentState: Bool = false

    /// True only after an actual, repeated on-screen cycle — not a canonical
    /// solver-equivalence or a single exploratory undo-like move.
    var isLoopDetected: Bool {
        recentCycleCount >= 2
    }

    /// A tiny, exact safety check run before an automatic board correction.
    /// It asks whether the player has three legal pours ahead without revisiting
    /// the same visible board/ice state. This is deliberately independent of
    /// hint ordering and solver canonicalisation: a short, genuine continuation
    /// must never be mistaken for a loop merely because it looks symmetrical.
    func hasNonLoopContinuation(ofLength length: Int = 3) -> Bool {
        guard length > 0, !board.isSolved else { return false }

        struct State: Hashable {
            let board: Board
            let frozen: Set<Int>
        }

        func nextStates(from state: State) -> [State] {
            let rules = MoveRules(receiveOnly: moveRules.receiveOnly,
                                  frozen: state.frozen,
                                  allowAnyColor: moveRules.allowAnyColor)
            return state.board.legalMoves(rules: rules).map { move in
                var nextBoard = state.board
                let result = nextBoard.apply(move, rules: rules)
                var nextFrozen = state.frozen
                if result.completedDestination, let thawed = nextFrozen.sorted().first {
                    nextFrozen.remove(thawed)
                }
                return State(board: nextBoard, frozen: nextFrozen)
            }
        }

        let initial = State(board: board, frozen: frozenTubes)
        func reachesDepth(_ state: State, remaining: Int, seen: Set<State>) -> Bool {
            if remaining == 0 { return true }
            for next in nextStates(from: state) where !seen.contains(next) {
                var path = seen
                path.insert(next)
                if reachesDepth(next, remaining: remaining - 1, seen: path) { return true }
            }
            return false
        }

        return reachesDepth(initial, remaining: length, seen: [initial])
    }

    /// Shortest solution length for this level. Starts out unknown and is
    /// filled in from the background search; see `ParIndex`.
    private(set) var parMoves: Int?
    /// False while the optimum is still being proved in the background. The
    /// HUD shows a placeholder where the target goes until this turns true,
    /// whether or not the search actually found an answer.
    private(set) var isParSettled = true
    /// Called when the background par search finishes, so the HUD can print
    /// the target — or stop waiting for one.
    var onParResolved: (() -> Void)?

    private var history: [Snapshot] = []
    private var activeSolvabilityCancellation: SolvabilityCancellation?

    private func cancelActiveSolvabilityCheck() {
        activeSolvabilityCancellation?.cancel()
        activeSolvabilityCancellation = nil
    }

    let mode: GameMode
    private let parResolver: (any ParResolving)?

    init(level: Level, mode: GameMode = .classic, parResolver: (any ParResolving)? = nil) {
        self.level = level
        self.mode = mode
        self.parResolver = parResolver
        self.board = level.board
        self.frozenTubes = level.frozenIndices
        if !level.initialFizz.isEmpty, level.initialFizz.count == level.board.tubeCount {
            self.fizz = level.initialFizz
        } else {
            self.fizz = Array(repeating: 0, count: level.board.tubeCount)
        }
        self.hidden = Self.initialHidden(for: level)
        // Measured while the board was built, so it is right for this exact
        // board rather than for whatever chapter last cached this level number.
        self.parMoves = level.par ?? parResolver?.par(forLevel: level.number, mode: mode)

        if let par = level.par {
            parResolver?.record(par: par, forLevel: level.number, mode: mode)
            isParSettled = true
        } else if let resolver = parResolver {
            isParSettled = false
            resolver.computePar(forLevel: level.number, mode: mode,
                                board: level.board) { [weak self] par in
                self?.parMoves = par
                self?.isParSettled = true
                self?.onParResolved?()
            }
        } else {
            isParSettled = true
        }
    }

    var elapsedTime: TimeInterval = 0
    private(set) var isKeyRetrieved: Bool = false

    // MARK: - State

    var isSolved: Bool {
        if level.isKeyLevel {
            // In "Find the Key" mode, the ONLY victory condition is retrieving the golden key!
            // Filling or sorting all bottles does NOT win until the key is uncovered.
            return isKeyRetrieved
        }
        if let target = level.targetPattern {
            return board.matches(targetPattern: target)
        }
        // A Mystery level is not complete while even one question-mark layer
        // remains on screen.  The underlying colours may already be sorted,
        // but declaring victory at that point leaves the player looking at an
        // unfinished bottle and makes the final reveal meaningless.
        return board.isSolved && !hasUnrevealedHiddenLayers
    }

    /// Whether the player can still see at least one `?` layer. Kept separate
    /// from `Board.isSolved` because the board deliberately contains the real
    /// colours, not presentation-only mystery markers.
    var hasUnrevealedHiddenLayers: Bool {
        hidden.contains(where: { $0 != 0 })
    }
    var canUndo: Bool { !history.isEmpty }

    /// In Fizz Sort an empty bottle is always player workspace. Automatic
    /// recovery must never override the player while this workspace exists.
    var hasEmptyBottle: Bool {
        board.tubes.contains(where: { $0.isEmpty })
    }

    /// Moves on the counter, carbonation penalties included.
    var totalMoves: Int { moveCount + penaltyMoves }

    /// Three stars threshold: Rewards clean, thoughtful play.
    var threeStarMoves: Int? {
        guard let par = parMoves else { return nil }
        return max(par + 2, Int(ceil(Double(par) * 1.30)))
    }

    /// Two stars threshold: Forgiving for players exploring different paths.
    var twoStarMoves: Int? {
        guard let par = parMoves else { return nil }
        return max(par + 6, Int(ceil(Double(par) * 1.80)))
    }

    /// 1...3 Stars based on completion time!
    /// Level 1 / Tutorial always awards 3 stars.
    /// Solving within countdown timeLimit awards 3 stars (★★★).
    /// Solving within 1.35x overtime awards 2 stars (★★☆).
    /// Otherwise 1 star (★☆☆).
    var stars: Int {
        if level.number == 1 { return 3 }
        let limit = level.timeLimit
        guard limit > 0 else { return 3 }
        if elapsedTime <= limit { return 3 }
        if elapsedTime <= limit * 1.35 { return 2 }
        return 1
    }

    // MARK: - Rules

    /// The restrictions this level places on pouring, in the form the solver
    /// understands. Every search now goes through this, so the solver and the
    /// board agree on which moves exist — hero bottles, ice and blueprint
    /// pouring included.
    var moveRules: MoveRules {
        var receiveOnly = level.heroIndices
        if let vessel = board.vesselIndex { receiveOnly.insert(vessel) }
        return MoveRules(receiveOnly: receiveOnly,
                         frozen: frozenTubes,
                         allowAnyColor: level.targetPattern != nil && !level.isKeyLevel)
    }

    /// Whether the solver is actually playing this level's game.
    ///
    /// It knows one goal: every bottle empty or filled with a single colour.
    /// Blueprint levels win by matching recipes, key levels win by uncovering
    /// the key, and master levels are hand-built — for all of those the solver
    /// would be answering a question nobody asked, and answering "no solution"
    /// to it used to trigger a rescue that wrecked a perfectly good board.
    ///
    /// Frozen stages are included: the proof state carries the current ice
    /// set and applies the same "complete one bottle, thaw one bottle" rule
    /// used by `pour(from:to:)`.
    var solverUnderstandsLevel: Bool {
        level.targetPattern == nil
            && !level.isKeyLevel
            && !level.isMasterLevel
            // The generic solver does not carry the reveal-mask state. It can
            // still supply legal hints, but it must not pronounce a Mystery
            // position unwinnable and trigger a board-changing recovery.
            && !level.hasHiddenLayers
    }

    func canPour(from source: Int, to destination: Int) -> Bool {
        board.canPour(from: source, to: destination, rules: moveRules)
    }

    /// Debug-only, human-readable snapshot of one bottle. Used by the tap log
    /// so a "why won't this pour?" report carries the real state of both sides.
    func bottleDescription(_ index: Int) -> String {
        guard board.tubes.indices.contains(index) else { return "B\(index)=<out of range>" }
        let tube = board[index]
        let layers = tube.colors.map { String(describing: $0) }.joined(separator: ",")
        let hiddenMask = index < hidden.count ? hidden[index] : 0
        var flags: [String] = []
        if frozenTubes.contains(index) { flags.append("ice") }
        if board.receiveOnlyIndices(moveRules).contains(index) { flags.append("receiveOnly") }
        if level.heroIndices.contains(index) { flags.append("hero") }
        if index == board.vesselIndex { flags.append("vessel") }
        if tube.isComplete { flags.append("complete") }
        let suffix = flags.isEmpty ? "" : " " + flags.joined(separator: "+")
        return "B\(index)=[\(layers)] \(tube.count)/\(tube.capacity) top=\(tube.top.map { String(describing: $0) } ?? "-") run=\(tube.topRunLength) free=\(tube.freeSpace) hidden=\(hiddenMask)\(suffix)"
    }

    /// Debug-only: why a pour is refused, checked in exactly the order
    /// `Board.pourAmount` checks it, so the log names the rule that actually
    /// stopped the move instead of a guess.
    func pourRejectionReason(from source: Int, to destination: Int) -> String {
        guard board.tubes.indices.contains(source),
              board.tubes.indices.contains(destination) else { return "index out of range" }
        if source == destination { return "same bottle" }
        let rules = moveRules
        if rules.frozen.contains(source) { return "source is frozen" }
        if rules.frozen.contains(destination) { return "destination is frozen" }
        if board.receiveOnlyIndices(rules).contains(source) {
            return "source is receive-only (hero/vessel)"
        }
        let src = board[source]
        let dst = board[destination]
        guard let movingColor = src.top else { return "source is empty" }
        if dst.isFull { return "destination is full (\(dst.count)/\(dst.capacity))" }
        if !rules.allowAnyColor, let destinationTop = dst.top, destinationTop != movingColor {
            return "color mismatch: moving \(movingColor) onto \(destinationTop)"
        }
        let amount = min(src.topRunLength, dst.freeSpace)
        return "legal, would move \(amount)"
    }

    /// Debug-only evidence for a deadlock report. Logger itself is a no-op in
    /// Release, so this never creates user logs or files in the App Store app.
    func deadlockDiagnostic(event: String) -> String {
        let rules = moveRules
        let bottles = board.tubes.enumerated().map { index, tube in
            let layers = tube.colors.map { String(describing: $0) }.joined(separator: ",")
            let hiddenMask = index < hidden.count ? hidden[index] : 0
            let ice = frozenTubes.contains(index) ? " ice" : ""
            return "B\(index)=[\(layers)]/\(tube.capacity) hidden=\(hiddenMask)\(ice)"
        }.joined(separator: " | ")
        let moves = board.legalMoves(rules: rules)
            .map { "\($0.from)>\($0.to)" }
            .joined(separator: ",")
        return "\(event) level=\(level.number) moves=\(moveCount) frozen=\(frozenTubes.sorted()) legal=[\(moves)] board={\(bottles)}"
    }

    // MARK: - Playing

    /// Performs a pour. Returns `nil` when the move is not legal.
    func pour(from source: Int, to destination: Int) -> PourOutcome? {
        guard canPour(from: source, to: destination) else { return nil }
        cancelActiveSolvabilityCheck()

        history.append(Snapshot(board: board, fizz: fizz, hidden: hidden,
                                frozenTubes: frozenTubes,
                                moveCount: moveCount, penalty: penaltyMoves,
                                usedExtraBottle: usedExtraBottle,
                                isKeyRetrieved: isKeyRetrieved))

        let result = board.apply(Move(from: source, to: destination), rules: moveRules)
        updateRevealed()
        // A completely sorted Mystery board may still have marks buried in a
        // finished bottle, where no further legal pour can expose them. Reveal
        // those final layers before returning a winning outcome so the player
        // never sees the win card over an unresolved `?`.
        if board.isSolved && hasUnrevealedHiddenLayers {
            hidden = Array(repeating: 0, count: hidden.count)
        }
        moveCount += 1
        lastMove = Move(from: source, to: destination)
        hasRescuedCurrentState = false

        // Track only exact, visible board repeats. `BoardKey` intentionally
        // collapses interchangeable bottles for the solver; using it here
        // made a useful pour into an empty bottle look like a loop.
        let visitedCount = history.suffix(6).filter { $0.board == board }.count
        if visitedCount > 0 {
            recentCycleCount += 1
        } else {
            recentCycleCount = 0
        }

        // User request: Whenever ANY bottle is completed, unfreeze one frozen bottle!
        var unfrozenIdx: Int? = nil
        if result.completedDestination && !frozenTubes.isEmpty {
            if let target = frozenTubes.sorted().first {
                frozenTubes.remove(target)
                unfrozenIdx = target
            }
        }

        // Check if the submerged golden key was freed and reached!
        var keyFreedNow = false
        if let keyBottle = level.keyBottleIndex, let keyDepth = level.keyDepth {
            if source == keyBottle && board[keyBottle].count <= keyDepth && !isKeyRetrieved {
                isKeyRetrieved = true
                keyFreedNow = true
            }
        }

        let didOverflow = fizz[destination] >= Self.maxFizz
        if didOverflow { penaltyMoves += Self.overflowPenalty }

        // Everything settles, then the destination gets stirred up.
        for index in fizz.indices { fizz[index] = max(0, fizz[index] - 1) }
        fizz[destination] = min(Self.maxFizz, fizz[destination] + 2)

        // Finished bottles are capped. A foaming finished bottle reads as a bug.
        if board[destination].isComplete && (level.targetPattern == nil) && !level.isKeyLevel { fizz[destination] = 0 }

        return PourOutcome(result: result,
                           destinationFizz: fizz[destination],
                           didOverflow: didOverflow,
                           solvedLevel: isSolved,
                           unfrozenBottle: unfrozenIdx,
                           keyFreed: keyFreedNow)
    }

    @discardableResult
    func undo() -> Bool {
        guard let snapshot = history.popLast() else { return false }
        cancelActiveSolvabilityCheck()
        board = snapshot.board
        fizz = snapshot.fizz
        hidden = snapshot.hidden
        frozenTubes = snapshot.frozenTubes
        moveCount = snapshot.moveCount
        penaltyMoves = snapshot.penalty
        usedExtraBottle = snapshot.usedExtraBottle
        isKeyRetrieved = snapshot.isKeyRetrieved
        lastMove = nil
        hasRescuedCurrentState = false
        if !recentRescuePairs.isEmpty { recentRescuePairs.removeLast() }
        if recentCycleCount > 0 { recentCycleCount -= 1 }
        return true
    }

    func restart() {
        cancelActiveSolvabilityCheck()
        board = level.board
        fizz = Array(repeating: 0, count: level.board.tubeCount)
        hidden = Self.initialHidden(for: level)
        frozenTubes = level.frozenIndices
        moveCount = 0
        penaltyMoves = 0
        usedExtraBottle = false
        isKeyRetrieved = false
        elapsedTime = 0
        lastMove = nil
        recentCycleCount = 0
        hasRescuedCurrentState = false
        recentRescuePairs.removeAll()
        history.removeAll()
    }

    /// Adds one spare bottle, once per level. Returns false if already used.
    @discardableResult
    func addExtraBottle() -> Bool {
        guard !usedExtraBottle else { return false }
        cancelActiveSolvabilityCheck()
        history.append(Snapshot(board: board, fizz: fizz, hidden: hidden,
                                frozenTubes: frozenTubes,
                                moveCount: moveCount, penalty: penaltyMoves,
                                usedExtraBottle: usedExtraBottle))
        usedExtraBottle = true
        board = Board(tubes: board.tubes + [Tube(capacity: board.capacity)])
        fizz.append(0)
        hidden.append(0)
        return true
    }

    /// A free safety valve used only when automatic recovery could not produce
    /// a playable board. Unlike the shop purchase this never charges coins and
    /// can be used even if the player already bought their one optional bottle.
    /// An empty tube always gives the player a legal next move instead of a
    /// dead-end dialog.
    func addEmergencyRescueBottle() {
        cancelActiveSolvabilityCheck()
        board = Board(tubes: board.tubes + [Tube(capacity: board.capacity)])
        fizz.append(0)
        hidden.append(0)
        recentCycleCount = 0
        hasRescuedCurrentState = true
    }

    // MARK: - Mystery layers

    /// Which slots start hidden.
    ///
    /// The level asks for a number of question marks and they are scattered
    /// over the board a slot at a time, so a bottle can read blue, "?", green,
    /// "?", "?" — the mark behaves like one more colour in the stack rather
    /// than like a lid drawn over the bottom half of the bottle.
    ///
    /// The current top of a bottle is never hidden: a slot you can see is a
    /// slot the player has read, and a bottle with nothing readable at all is
    /// a guess rather than a puzzle.
    private static func initialHidden(for level: Level) -> [UInt8] {
        var hidden = [UInt8](repeating: 0, count: level.board.tubeCount)
        guard level.hasHiddenLayers else { return hidden }

        // Every slot that may be hidden, as (bottle, slot).
        var candidates: [(tube: Int, slot: Int)] = []
        for (tube, contents) in level.board.tubes.enumerated() {
            guard contents.count > 1 else { continue }
            for slot in 0..<(contents.count - 1) {
                candidates.append((tube, slot))
            }
        }
        guard !candidates.isEmpty else { return hidden }

        if level.isDeepMystery {
            // In Deep Mystery, every buried layer starts hidden behind '?'!
            for candidate in candidates {
                hidden[candidate.tube] |= UInt8(1) << UInt8(candidate.slot)
            }
            return hidden
        }

        // Deterministic per level, so the same level always hides the same
        // slots however many times it is replayed.
        var rng = SeededRandom(seed: UInt64(level.number) &* 0x2545_F491_4F6C_DD1D &+ 0x9E37_79B9)
        candidates.shuffle(using: &rng)

        for candidate in candidates.prefix(level.hiddenSlots) {
            hidden[candidate.tube] |= UInt8(1) << UInt8(candidate.slot)
        }
        return hidden
    }

    /// A slot becomes permanently visible once it reaches the top of its
    /// bottle, and anything poured in on top of it is known by definition.
    private func updateRevealed() {
        guard level.hasHiddenLayers else { return }
        for index in board.tubes.indices where index < hidden.count {
            let visibleFrom = max(0, board[index].count - 1)
            // Clear every bit from the current top upwards.
            hidden[index] &= UInt8((1 << visibleFrom) - 1)
        }
    }

    // MARK: - Hints

    /// The next move on a winning path from where the player is now.
    /// Strictly anti-loop: never returns a move that reverses the last move,
    /// and never substitutes a plausible-looking move for a proven route.
    func hint() -> Move? {
        guard !isSolved else { return nil }
        let isUsable = { [weak self] (m: Move) -> Bool in
            guard let self else { return false }
            // A hint may only point at a pour that the live game accepts.
            // This check is intentionally made against the session rather
            // than trusting a solver candidate from an earlier board state.
            guard self.canPour(from: m.from, to: m.to) else { return false }
            // Must not use frozen bottles
            if self.frozenTubes.contains(m.from) || self.frozenTubes.contains(m.to) { return false }
            // Must NEVER suggest reversing the immediate last move (anti-loop ping-pong guarantee!)
            if let last = self.lastMove, last.from == m.to && last.to == m.from { return false }
            return true
        }

        // A frozen board has an extra state transition: completing a bottle
        // thaws another one. The plain board solver cannot see that rule, so
        // ask a thaw-aware search before considering ordinary sorting moves.
        if !frozenTubes.isEmpty {
            return frozenAwareHint(isUsable: isUsable)
        }

        // 1. Prefer the true shortest route whenever its next pour is safe.
        let rules = moveRules
        if let optimal = Solver.shortestSolution(for: board, rules: rules, nodeLimit: 180_000)?.first,
           isUsable(optimal) {
            return optimal
        }

        // 2. Fast depth-first search for any proven winning route:
        if let anyPath = Solver.anySolution(for: board, rules: rules, nodeLimit: 80_000)?.first,
           isUsable(anyPath) {
            return anyPath
        }

        // 3. Check forward moves for a proven continuation:
        for move in board.usefulMoves(rules: rules).filter(isUsable).prefix(10) {
            let next = board.applying(move, rules: rules)
            if Solver.anySolution(for: next, rules: rules, nodeLimit: 30_000) != nil {
                return move
            }
        }

        // 4. If no complete solution is within budget, suggest the highest-scoring legal move:
        let legal = board.usefulMoves(rules: rules).filter(isUsable)
        if let best = legal.max(by: { Solver.moveScore(of: board, move: $0, rules: rules) < Solver.moveScore(of: board, move: $1, rules: rules) }) {
            return best
        }

        return nil
    }

    /// Finds the first move of a route that can thaw every frozen bottle.
    /// The search state includes the ice set, because the board alone cannot
    /// express the completion-triggered thaw rule.
    private func frozenAwareHint(isUsable: (Move) -> Bool) -> Move? {
        struct State: Hashable {
            let board: Board
            let frozen: Set<Int>
            let firstMove: Move
            let depth: Int
        }
        struct StateKey: Hashable {
            let board: Board
            let frozen: Set<Int>
        }

        var queue: [State] = []
        var visited: Set<StateKey> = []
        // The ice moves as the search goes, so rules are rebuilt per state; the
        // parts that never change (hero bottles, blueprint pouring) come from
        // the session and are folded in below.
        let baseRules = moveRules
        func rules(frozen: Set<Int>) -> MoveRules {
            MoveRules(receiveOnly: baseRules.receiveOnly,
                      frozen: frozen,
                      allowAnyColor: baseRules.allowAnyColor)
        }
        let openingMoves = board.usefulMoves(rules: baseRules).filter(isUsable)

        for move in openingMoves {
            let nextBoard = board.applying(move, rules: baseRules)
            var nextFrozen = frozenTubes
            if nextBoard[move.to].isComplete, let thawed = nextFrozen.sorted().first {
                nextFrozen.remove(thawed)
            }
            let state = State(board: nextBoard, frozen: nextFrozen, firstMove: move, depth: 1)
            if visited.insert(StateKey(board: nextBoard, frozen: nextFrozen)).inserted {
                queue.append(state)
            }
        }

        var cursor = 0
        let nodeLimit = 30_000
        while cursor < queue.count, cursor < nodeLimit {
            let current = queue[cursor]
            cursor += 1

            // Once all ice has thawed, verify the remaining board has a real
            // solution before returning the opening move.
            if current.frozen.isEmpty {
                if current.board.isSolved
                    || Solver.anySolution(for: current.board,
                                          rules: rules(frozen: []),
                                          nodeLimit: 120_000) != nil {
                    return current.firstMove
                }
                continue
            }

            // A thaw must be reachable quickly; deeper searches make a hint
            // feel sluggish and are not needed for generated frozen boards.
            guard current.depth < 14 else { continue }
            let currentRules = rules(frozen: current.frozen)
            for move in current.board.usefulMoves(rules: currentRules) {
                let nextBoard = current.board.applying(move, rules: currentRules)
                var nextFrozen = current.frozen
                if nextBoard[move.to].isComplete, let thawed = nextFrozen.sorted().first {
                    nextFrozen.remove(thawed)
                }
                let next = State(board: nextBoard, frozen: nextFrozen,
                                 firstMove: current.firstMove, depth: current.depth + 1)
                if visited.insert(StateKey(board: nextBoard, frozen: nextFrozen)).inserted {
                    queue.append(next)
                }
            }
        }
        return nil
    }

    /// No legal move left and the level is not won. Undo or restart from here.
    var isStuck: Bool {
        guard !isSolved else { return false }
        if level.targetPattern != nil {
            return !board.tubes.contains(where: { $0.freeSpace > 0 })
        }
        if !level.isKeyLevel && board.isSolved { return false }
        // This is a UI/gameplay decision, not a solver optimisation. A move
        // that the solver can safely collapse as a symmetric relabelling is
        // still a real move in the player's board, so it must keep the game
        // from declaring a false hard deadlock.
        return board.legalMoves(rules: moveRules).isEmpty
    }

    /// Reports whether the current board is *provably* a dead end, on the main
    /// queue. Two passes, A* then depth-first, and the answer is `true` only
    /// when one of them exhausted the reachable space without finding a win.
    ///
    /// A budget overrun answers `false`. So does any level whose rules the
    /// solver does not model — see `solverUnderstandsLevel`. Between them those
    /// two guards are the whole reason a board with a free bottle is no longer
    /// declared dead: the search now sees the moves that bottle affords, and
    /// when it cannot finish thinking it keeps quiet instead of guessing.
    func checkSolvability(completion: @escaping (_ isDeadlock: Bool) -> Void) {
        guard solverUnderstandsLevel else {
            completion(false)
            return
        }
        let snapshot = board
        guard !snapshot.isSolved else {
            completion(false)
            return
        }
        let rules = moveRules
        let frozenSnapshot = frozenTubes
        let baseRules = MoveRules(receiveOnly: rules.receiveOnly,
                                  frozen: [],
                                  allowAnyColor: rules.allowAnyColor)
        activeSolvabilityCancellation?.cancel()
        let cancellation = SolvabilityCancellation()
        activeSolvabilityCancellation = cancellation
        let nodeLimit = Self.backgroundNodeLimit

        Self.backgroundSolverQueue.async {
            guard !cancellation.isCancelled else { return }
            Logger.shared.d("Deadlock", "solver-start nodes=\(nodeLimit) frozen=\(frozenSnapshot.sorted())")
            if !frozenSnapshot.isEmpty {
                let dead = Self.isFrozenStateProvablyDead(snapshot,
                                                           frozen: frozenSnapshot,
                                                           baseRules: baseRules,
                                                           nodeLimit: nodeLimit,
                                                           shouldContinue: { !cancellation.isCancelled })
                DispatchQueue.main.async {
                    guard !cancellation.isCancelled else { return }
                    Logger.shared.d("Deadlock", "solver-frozen-finished dead=\(dead)")
                    completion(dead)
                }
                return
            }
            // A* settles most boards quickly, either way.
            switch Solver.search(snapshot, rules: rules, nodeLimit: nodeLimit,
                                 shouldContinue: { !cancellation.isCancelled }) {
            case .solved:
                DispatchQueue.main.async {
                    guard !cancellation.isCancelled else { return }
                    Logger.shared.d("Deadlock", "solver-found-winning-route")
                    completion(false)
                }
                return
            case .unsolvable:
                DispatchQueue.main.async {
                    guard !cancellation.isCancelled else { return }
                    Logger.shared.w("Deadlock", "solver-exhausted-no-winning-route")
                    completion(true)
                }
                return
            case .gaveUp:
                Logger.shared.d("Deadlock", "solver-budget-reached; starting-proof-pass")
                break   // Try the depth-first pass before deciding.
            }

            // Depth-first covers the boards A* times out on. It is only allowed
            // to condemn a board when it walked the space to the end.
            let dead = Solver.isProvablyDead(snapshot, rules: rules,
                                              nodeLimit: nodeLimit,
                                              shouldContinue: { !cancellation.isCancelled })
            DispatchQueue.main.async {
                guard !cancellation.isCancelled else { return }
                Logger.shared.d("Deadlock", "solver-proof-pass-finished dead=\(dead)")
                completion(dead)
            }
        }
    }

    /// Exhaustive, bounded proof for the real frozen-bottle rules. Running
    /// out of budget returns false (unknown), never a false deadlock.
    private static func isFrozenStateProvablyDead(_ initialBoard: Board,
                                                  frozen initialFrozen: Set<Int>,
                                                  baseRules: MoveRules,
                                                  nodeLimit: Int,
                                                  shouldContinue: @escaping @Sendable () -> Bool) -> Bool {
        struct StateKey: Hashable {
            let board: Board
            let frozen: Set<Int>
        }

        var queue = [StateKey(board: initialBoard, frozen: initialFrozen)]
        var visited: Set<StateKey> = [queue[0]]
        var cursor = 0

        while cursor < queue.count {
            guard shouldContinue(), cursor < nodeLimit else { return false }
            let state = queue[cursor]
            cursor += 1

            if state.board.isSolved { return false }
            if state.frozen.isEmpty {
                switch Solver.search(state.board, rules: baseRules,
                                     nodeLimit: max(1, nodeLimit - cursor),
                                     shouldContinue: shouldContinue) {
                case .solved:
                    return false
                case .gaveUp:
                    return false
                case .unsolvable:
                    continue
                }
            }

            let rules = MoveRules(receiveOnly: baseRules.receiveOnly,
                                  frozen: state.frozen,
                                  allowAnyColor: baseRules.allowAnyColor)
            // A dead-end proof must examine every move the player can make.
            // `usefulMoves` is excellent for hints and fast solution finding,
            // but it intentionally suppresses symmetrical/reversible moves;
            // suppressing one here could turn a harmless two- or three-step
            // loop into a false "no route" verdict.
            for move in state.board.legalMoves(rules: rules) {
                guard shouldContinue() else { return false }
                var nextBoard = state.board
                let result = nextBoard.apply(move, rules: rules)
                var nextFrozen = state.frozen
                if result.completedDestination, let thawed = nextFrozen.sorted().first {
                    nextFrozen.remove(thawed)
                }
                let next = StateKey(board: nextBoard, frozen: nextFrozen)
                if visited.insert(next).inserted {
                    queue.append(next)
                }
            }
        }
        return true
    }

    /// Finds a complete route under the same progressive-thaw rule. Used only
    /// while evaluating a rare rescue candidate; failure to finish in budget
    /// means "do not alter the board".
    private static func frozenStateHasSolution(_ initialBoard: Board,
                                               frozen initialFrozen: Set<Int>,
                                               baseRules: MoveRules,
                                               nodeLimit: Int) -> Bool {
        struct StateKey: Hashable {
            let board: Board
            let frozen: Set<Int>
        }
        var queue = [StateKey(board: initialBoard, frozen: initialFrozen)]
        var visited: Set<StateKey> = [queue[0]]
        var cursor = 0

        while cursor < queue.count, cursor < nodeLimit {
            let state = queue[cursor]
            cursor += 1
            if state.board.isSolved { return true }
            if state.frozen.isEmpty {
                if let path = Solver.anySolution(for: state.board, rules: baseRules,
                                                 nodeLimit: max(1, nodeLimit - cursor)),
                   replaysToWin(state.board, moves: path, rules: baseRules) {
                    return true
                }
                continue
            }
            let rules = MoveRules(receiveOnly: baseRules.receiveOnly,
                                  frozen: state.frozen,
                                  allowAnyColor: baseRules.allowAnyColor)
            // Match the proof above: candidate validation may not discard a
            // player-legal continuation merely because it looks repetitive.
            for move in state.board.legalMoves(rules: rules) {
                var nextBoard = state.board
                let result = nextBoard.apply(move, rules: rules)
                var nextFrozen = state.frozen
                if result.completedDestination, let thawed = nextFrozen.sorted().first {
                    nextFrozen.remove(thawed)
                }
                let next = StateKey(board: nextBoard, frozen: nextFrozen)
                if visited.insert(next).inserted { queue.append(next) }
            }
        }
        return false
    }

    /// A solver result is trusted only after its returned sequence has been
    /// replayed to the real win condition. This prevents a partial route or a
    /// repeated-state loop from being used as a rescue justification.
    private static func replaysToWin(_ initialBoard: Board,
                                     moves: [Move],
                                     rules: MoveRules) -> Bool {
        var board = initialBoard
        for move in moves {
            guard board.canPour(from: move.from, to: move.to, rules: rules) else { return false }
            _ = board.apply(move, rules: rules)
        }
        return board.isSolved
    }

    /// Finds and applies the smallest verified rescue off the render thread.
    /// The scene locks input before calling this method, so the board cannot be
    /// changed by a player while the planner is comparing candidates. Every
    /// candidate still has to produce a real winning route before it is kept.
    func rescueInBackground(completion: @escaping ([Int]?) -> Void) {
        cancelActiveSolvabilityCheck()
        Self.backgroundSolverQueue.async { [weak self] in
            guard let self else { return }
            let touched = self.rescueSwapLeastCost()
            DispatchQueue.main.async {
                completion(touched)
            }
        }
    }

    /// Finds the least-cost, least-noticeable single-unit swap between two bottles
    /// that unlocks the deadlock or breaks the loop while guaranteeing 100% solvability
    /// and preventing any repetitive swap ping-pong between two bottles.
    @discardableResult
    func rescueSwapLeastCost() -> [Int]? {
        guard !hasRescuedCurrentState else { return nil }

        // Recovery is rare and happens off the render thread, so it may use a
        // deeper proof than normal gameplay without slowing ordinary phones.
        let rescueNodeLimit = 600_000

        let rules = moveRules
        let untouchable = rules.frozen.union(board.receiveOnlyIndices(rules))
        let activeIndices = board.tubes.indices.filter {
            !untouchable.contains($0) && !board[$0].isEmpty && !board[$0].isComplete
        }

        struct SwapCandidate {
            let score: Int
            let tubeA: Int
            let tubeB: Int
            let board: Board
        }

        var candidates: [SwapCandidate] = []
        let recentHistoryKeys = Set(history.suffix(12).map { BoardKey($0.board, rules: rules) })

        let isMovePlayable = { [weak self] (m: Move) -> Bool in
            guard let self else { return true }
            if !self.frozenTubes.isEmpty && (self.frozenTubes.contains(m.from) || self.frozenTubes.contains(m.to)) {
                return false
            }
            if let last = self.lastMove, last.from == m.to && last.to == m.from {
                return false
            }
            return true
        }

        func hasFullWinningRoute(_ candidate: Board) -> Bool {
            if frozenTubes.isEmpty {
                guard let path = Solver.anySolution(for: candidate, rules: rules, nodeLimit: rescueNodeLimit) else { return false }
                return Self.replaysToWin(candidate, moves: path, rules: rules)
            }
            let unfrozenRules = MoveRules(receiveOnly: rules.receiveOnly,
                                          frozen: [],
                                          allowAnyColor: rules.allowAnyColor)
            return Self.frozenStateHasSolution(candidate, frozen: frozenTubes,
                                               baseRules: unfrozenRules, nodeLimit: rescueNodeLimit)
        }

        // 1. Try top-unit swaps first (cost 0: least invasive, directly creates matching tops)
        for a in activeIndices {
            for b in activeIndices where b > a {
                // Anti-swap-ping-pong: NEVER swap the same pair that was recently swapped!
                let pair = Set([a, b])
                if recentRescuePairs.contains(pair) { continue }

                guard board[a].top != board[b].top else { continue }
                var testBoard = board
                testBoard.swapTopUnits(a, b)

                guard !testBoard.isSolved else { continue }

                // Anti-history-loop: Never cycle back to a board state seen in recent history
                if recentHistoryKeys.contains(BoardKey(testBoard, rules: rules)) { continue }

                // Ensure the testBoard has at least one valid, playable move
                let playableMoves = testBoard.usefulMoves(rules: rules).filter(isMovePlayable)
                guard !playableMoves.isEmpty else { continue }

                // Score candidate: reward swaps that create immediate productive merges
                let mergeMoves = playableMoves.filter { $0.from == a || $0.from == b || $0.to == a || $0.to == b }
                var score = mergeMoves.count * 10
                if testBoard[a].isUniform || testBoard[b].isUniform { score += 20 }

                guard hasFullWinningRoute(testBoard) else { continue }
                candidates.append(SwapCandidate(score: score, tubeA: a, tubeB: b, board: testBoard))
            }
        }

        // 2. If top-only swaps cannot open the board, inspect unit swaps involving buried layers.
        // This preserves all colour counts and is mathematically guaranteed to find single-unit exchanges.
        if candidates.isEmpty {
            for a in activeIndices {
                for b in activeIndices where b > a {
                    let pair = Set([a, b])
                    if recentRescuePairs.contains(pair) { continue }

                    let countA = board[a].count
                    let countB = board[b].count

                    for slotA in (0..<countA).reversed() {
                        for slotB in (0..<countB).reversed() {
                            // Skip if both are top units (already checked in phase 1)
                            if slotA == countA - 1 && slotB == countB - 1 { continue }
                            guard board[a][slotA] != board[b][slotB] else { continue }

                            var testBoard = board
                            guard testBoard.swapUnits(in: a, at: slotA, with: b, at: slotB) else { continue }
                            guard !testBoard.isSolved else { continue }
                            if recentHistoryKeys.contains(BoardKey(testBoard, rules: rules)) { continue }

                            let playableMoves = testBoard.usefulMoves(rules: rules).filter(isMovePlayable)
                            guard !playableMoves.isEmpty else { continue }

                            let mergeMoves = playableMoves.filter { $0.from == a || $0.from == b || $0.to == a || $0.to == b }
                            let touchesTop = (slotA == countA - 1) || (slotB == countB - 1)
                            var score = mergeMoves.count * 10 + (touchesTop ? 50 : 0)
                            if testBoard[a].isUniform || testBoard[b].isUniform { score += 20 }

                            guard hasFullWinningRoute(testBoard) else { continue }
                            candidates.append(SwapCandidate(score: score, tubeA: a, tubeB: b, board: testBoard))
                        }
                    }
                }
            }
        }

        // Pick highest scored candidate
        candidates.sort { $0.score > $1.score }

        if let best = candidates.first {
            history.append(Snapshot(board: board, fizz: fizz, hidden: hidden,
                                    frozenTubes: frozenTubes,
                                    moveCount: moveCount, penalty: penaltyMoves,
                                    usedExtraBottle: usedExtraBottle,
                                    isKeyRetrieved: isKeyRetrieved))
            board = best.board
            recentCycleCount = 0
            hasRescuedCurrentState = true
            recentRescuePairs.append(Set([best.tubeA, best.tubeB]))
            if recentRescuePairs.count > 4 {
                recentRescuePairs.removeFirst()
            }
            updateRevealed()
            return [best.tubeA, best.tubeB]
        }

        // Fallback: try the same fully verified one-unit correction.
        if let fallback = rescueSwap() {
            recentCycleCount = 0
            hasRescuedCurrentState = true
            return fallback
        }

        // Ultimate fallback: verified magic reshuffle
        if magicReshuffle() {
            recentCycleCount = 0
            hasRescuedCurrentState = true
            return activeIndices
        }

        // Never reshuffle or recolour speculatively.
        return nil
    }

    /// Reopens a stuck board with the smallest change that works: one unit
    /// traded between two bottles with anti-ping-pong protection. Returns the bottles it touched.
    func rescueSwap() -> [Int]? {
        guard !hasRescuedCurrentState else { return nil }

        let rules = moveRules
        let untouchable = rules.frozen.union(board.receiveOnlyIndices(rules))
        let indices = board.tubes.indices.filter {
            !untouchable.contains($0) && !board[$0].isEmpty && !board[$0].isComplete
        }

        let recentHistoryKeys = Set(history.suffix(12).map { BoardKey($0.board, rules: rules) })

        let isMovePlayable = { [weak self] (m: Move) -> Bool in
            guard let self else { return true }
            if !self.frozenTubes.isEmpty && (self.frozenTubes.contains(m.from) || self.frozenTubes.contains(m.to)) {
                return false
            }
            if let last = self.lastMove, last.from == m.to && last.to == m.from {
                return false
            }
            return true
        }

        for a in indices {
            for b in indices where b > a {
                let pair = Set([a, b])
                if recentRescuePairs.contains(pair) { continue }

                guard board[a].top != board[b].top else { continue }
                var candidate = board
                candidate.swapTopUnits(a, b)

                guard !candidate.isSolved else { continue }
                if recentHistoryKeys.contains(BoardKey(candidate, rules: rules)) { continue }

                let playableMoves = candidate.usefulMoves(rules: rules).filter(isMovePlayable)
                guard !playableMoves.isEmpty else { continue }
                guard Solver.isSolvable(candidate, rules: rules, nodeLimit: 150_000) else { continue }

                history.append(Snapshot(board: board, fizz: fizz, hidden: hidden,
                                        frozenTubes: frozenTubes,
                                        moveCount: moveCount, penalty: penaltyMoves,
                                        usedExtraBottle: usedExtraBottle,
                                        isKeyRetrieved: isKeyRetrieved))
                board = candidate
                recentCycleCount = 0
                hasRescuedCurrentState = true
                recentRescuePairs.append(pair)
                if recentRescuePairs.count > 4 {
                    recentRescuePairs.removeFirst()
                }
                updateRevealed()
                return [a, b]
            }
        }
        return nil
    }

    @discardableResult
    func magicReshuffle() -> Bool {
        history.append(Snapshot(board: board, fizz: fizz, hidden: hidden,
                                frozenTubes: frozenTubes,
                                moveCount: moveCount, penalty: penaltyMoves,
                                usedExtraBottle: usedExtraBottle))
        let result = board.magicReshuffle(rules: moveRules)
        if result {
            // Recalculate revealed layers if mystery level
            updateRevealed()
        } else {
            _ = history.popLast()
        }
        return result
    }
}
