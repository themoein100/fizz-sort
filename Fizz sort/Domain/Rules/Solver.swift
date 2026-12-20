//
//  Solver.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import Foundation

nonisolated enum Solver {

    // MARK: - Public API

    /// Why a search stopped without an answer.
    enum Outcome {
        case solved([Move])
        /// The whole reachable space was searched and there is no solution.
        case unsolvable
        /// The node budget ran out before either of the above.
        case gaveUp
    }

    /// What a search actually established. The old code collapsed the last two
    /// into `nil`, so "I ran out of time" and "there is provably no way out"
    /// read the same at the call site — which is how a perfectly playable board
    /// ended up being reshuffled behind the player's back.
    enum Verdict {
        /// A winning line was walked all the way to a solved board.
        case solvable([Move])
        /// The reachable space was exhausted. There is no winning line.
        case dead
        /// The budget ran out. Nothing was proved either way.
        case unknown
    }

    /// Shortest sequence of pours, or `nil` if none was found within the budget.
    static func shortestSolution(for board: Board,
                                 rules: MoveRules = .standard,
                                 nodeLimit: Int = 600_000) -> [Move]? {
        if case .solved(let moves) = search(board, rules: rules, nodeLimit: nodeLimit) { return moves }
        return nil
    }

    /// A* over the position graph. The heuristic is admissible, so the first
    /// solved board popped off the frontier is genuinely the shortest one.
    static func search(_ board: Board,
                       rules: MoveRules = .standard,
                       nodeLimit: Int = 600_000,
                       shouldContinue: @escaping @Sendable () -> Bool = { true }) -> Outcome {
        if board.isSolved { return .solved([]) }

        struct Node {
            let board: Board
            let cost: Int          // g: pours made so far
            let parent: Int        // index into `nodes`, -1 for the root
            let move: Move?
        }

        var nodes: [Node] = [Node(board: board, cost: 0, parent: -1, move: nil)]
        var frontier = MinHeap()
        frontier.push(priority: lowerBound(board), node: 0)

        var bestCost: [BoardKey: Int] = [BoardKey(board, rules: rules): 0]

        var expanded = 0
        while let (_, index) = frontier.pop() {
            expanded += 1
            // Checking every node costs measurable time on large boards. A
            // small stride still lets the UI cancel a stale background search
            // almost immediately when the player makes another move.
            if expanded.isMultiple(of: 256), !shouldContinue() { return .gaveUp }
            if nodes.count > nodeLimit { return .gaveUp }

            let node = nodes[index]
            if let known = bestCost[BoardKey(node.board, rules: rules)], known < node.cost { continue }

            if node.board.isSolved {
                var moves: [Move] = []
                var cursor = index
                while let move = nodes[cursor].move {
                    moves.append(move)
                    cursor = nodes[cursor].parent
                }
                return .solved(moves.reversed())
            }

            for move in node.board.usefulMoves(rules: rules) {
                let next = node.board.applying(move, rules: rules)
                let cost = node.cost + 1
                let key = BoardKey(next, rules: rules)
                if let known = bestCost[key], known <= cost { continue }
                bestCost[key] = cost

                nodes.append(Node(board: next, cost: cost, parent: index, move: move))
                frontier.push(priority: cost + lowerBound(next), node: nodes.count - 1)
            }
        }

        return .unsolvable
    }

    /// Depth-first search for any solution, not necessarily a short one, with
    /// an honest answer about what it managed to prove.
    static func explore(_ board: Board,
                        rules: MoveRules = .standard,
                        nodeLimit: Int = 500_000,
                        shouldContinue: @escaping @Sendable () -> Bool = { true }) -> Verdict {
        if board.isSolved { return .solvable([]) }

        struct Node {
            let board: Board
            let parent: Int
            let move: Move?
        }

        var nodes: [Node] = [Node(board: board, parent: -1, move: nil)]
        var visited: Set<BoardKey> = [BoardKey(board, rules: rules)]
        var stack: [Int] = [0]

        var expanded = 0
        while let index = stack.popLast() {
            expanded += 1
            if expanded.isMultiple(of: 256), !shouldContinue() { return .unknown }
            if nodes.count > nodeLimit { return .unknown }
            let current = nodes[index].board

            // Order moves: best moves pushed last (stack pops from the end).
            let moves = current.usefulMoves(rules: rules).sorted { lhs, rhs in
                moveScore(of: current, move: lhs, rules: rules) < moveScore(of: current, move: rhs, rules: rules)
            }

            for move in moves {
                let next = current.applying(move, rules: rules)
                let key = BoardKey(next, rules: rules)
                guard visited.insert(key).inserted else { continue }

                nodes.append(Node(board: next, parent: index, move: move))
                if next.isSolved {
                    var path: [Move] = []
                    var cursor = nodes.count - 1
                    while let step = nodes[cursor].move {
                        path.append(step)
                        cursor = nodes[cursor].parent
                    }
                    return .solvable(path.reversed())
                }
                stack.append(nodes.count - 1)
            }
        }

        // The stack emptied without the budget running out: every position
        // reachable from here has been seen, and none of them is solved.
        return .dead
    }

    /// Any winning route, or `nil` when none was found. `nil` still covers both
    /// "dead" and "gave up" — use `explore` when the difference matters.
    static func anySolution(for board: Board,
                            rules: MoveRules = .standard,
                            nodeLimit: Int = 500_000) -> [Move]? {
        if case .solvable(let moves) = explore(board, rules: rules, nodeLimit: nodeLimit) { return moves }
        return nil
    }

    /// Finds a complete route under progressive-thaw rules.
    static func isFrozenSolvable(_ initialBoard: Board,
                                 frozen initialFrozen: Set<Int>,
                                 baseRules: MoveRules,
                                 nodeLimit: Int = 500_000) -> Bool {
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

    /// Replays a move sequence to verify it actually achieves the win condition.
    static func replaysToWin(_ initialBoard: Board,
                             moves: [Move],
                             rules: MoveRules) -> Bool {
        var board = initialBoard
        for move in moves {
            guard board.canPour(from: move.from, to: move.to, rules: rules) else { return false }
            _ = board.apply(move, rules: rules)
        }
        return board.isSolved
    }

    /// True only when a winning line was actually walked. A budget overrun
    /// answers false, so this is safe to gate a board change on: it never
    /// claims a board is winnable without having won it.
    static func isSolvable(_ board: Board,
                           rules: MoveRules = .standard,
                           nodeLimit: Int = 500_000) -> Bool {
        if !rules.frozen.isEmpty {
            let baseRules = MoveRules(receiveOnly: rules.receiveOnly,
                                      frozen: [],
                                      allowAnyColor: rules.allowAnyColor)
            return isFrozenSolvable(board, frozen: rules.frozen, baseRules: baseRules, nodeLimit: nodeLimit)
        }
        if case .solvable = explore(board, rules: rules, nodeLimit: nodeLimit) { return true }
        return false
    }

    /// True only when the search space was exhausted and held no solution.
    /// A budget overrun answers false, so this never condemns a board it merely
    /// failed to understand in time.
    static func isProvablyDead(_ board: Board,
                               rules: MoveRules = .standard,
                               nodeLimit: Int = 500_000,
                               shouldContinue: @escaping @Sendable () -> Bool = { true }) -> Bool {
        if board.isSolved { return false }
        if case .dead = explore(board, rules: rules, nodeLimit: nodeLimit,
                                shouldContinue: shouldContinue) { return true }
        return false
    }

    // MARK: - Heuristic

    /// Admissible lower bound on the pours still to come. Two counts, the
    /// larger wins, and neither can ever exceed the true remaining cost:
    ///
    ///  1. **Per bottle.** A bottle holding `b` contiguous colour runs needs at
    ///     least `b - 1` pours out of it. Summed over the board this is
    ///     `runs - nonEmptyBottles`, and a single pour moves one run into at
    ///     most one other run, so it can shrink that figure by at most one.
    ///  2. **Per colour.** A colour spread over `k` runs needs `k - 1` merges,
    ///     and a pour only ever carries one colour.
    ///
    /// Colours already fully housed in finished bottles are skipped: they are
    /// done, and counting them inflates the bound for no reason.
    ///
    /// The previous version added a "capacity" term that subtracted the bottle
    /// count from a sum of `ceil(units / capacity)`. That term has no bound
    /// argument behind it and could overshoot the real distance, which makes A*
    /// return routes that are not the shortest — so `par`, and every star
    /// threshold derived from it, was quietly wrong on some boards.
    static func lowerBound(_ board: Board) -> Int {
        let settled = board.settledColors()
        var perBottle = 0
        var runsPerColor = [Int](repeating: 0, count: SodaColor.allCases.count)

        for tube in board.tubes where !tube.isEmpty {
            if tube.isComplete, let top = tube.top, settled.contains(top) { continue }

            var runs = 1
            runsPerColor[Int(tube[0].rawValue)] += 1
            var previous = tube[0]
            for i in 1..<tube.count where tube[i] != previous {
                runs += 1
                runsPerColor[Int(tube[i].rawValue)] += 1
                previous = tube[i]
            }
            perBottle += runs - 1
        }

        let perColor = runsPerColor.reduce(0) { $0 + max($1 - 1, 0) }
        return max(perBottle, perColor)
    }

    // MARK: - Move Scoring (DFS ordering)

    /// Higher is better. The stack pops from the end, so the best-scoring move
    /// is pushed last and explored first.
    static func moveScore(of board: Board, move: Move, rules: MoveRules = .standard) -> Int {
        let after = board.applying(move, rules: rules)
        var value = 0

        // Completing a bottle: best possible move.
        if after[move.to].isComplete { value += 12 }

        // Emptying the source: creates a free workspace bottle.
        if after[move.from].isEmpty { value += 7 }

        // Making source monochrome: easier to finish later.
        if after[move.from].isUniform && !after[move.from].isEmpty { value += 4 }

        // Pouring onto a non-empty matching bottle (no workspace consumed).
        if !board[move.to].isEmpty { value += 2 }

        // If we poured into an empty bottle, we used up a workspace slot.
        if board[move.to].isEmpty && !after[move.to].isComplete { value -= 3 }

        // More colour transitions in the source than before means we made it worse.
        let srcBlocksBefore = blockCount(board[move.from])
        let srcBlocksAfter  = blockCount(after[move.from])
        if srcBlocksAfter > srcBlocksBefore { value -= 2 }

        // Penalise moves that increase block-count in the destination.
        let dstBlocksBefore = blockCount(board[move.to])
        let dstBlocksAfter  = blockCount(after[move.to])
        if dstBlocksAfter > dstBlocksBefore { value -= 4 }

        return value
    }

    /// Number of contiguous colour runs (blocks) in a tube.
    private static func blockCount(_ tube: Tube) -> Int {
        guard !tube.isEmpty else { return 0 }
        var count = 1
        for i in 1..<tube.count where tube[i] != tube[i-1] { count += 1 }
        return count
    }
}

// MARK: - BoardKey

/// Hashable wrapper around a canonical position.
///
/// Only bottles that have the same capacity *and* the same rule role can be
/// exchanged without changing the game. The old key sorted liquid stacks alone,
/// so it treated a hero receiver like an ordinary bottle and an oversized
/// bottle like a regular one. That can prune a real winning branch and turn a
/// solver timeout/exhaustion into a false dead-end report.
nonisolated struct BoardKey: Hashable {
    private struct TubeState: Hashable, Comparable {
        let signature: UInt64
        let capacity: Int
        let role: UInt8

        static func < (lhs: TubeState, rhs: TubeState) -> Bool {
            if lhs.role != rhs.role { return lhs.role < rhs.role }
            if lhs.capacity != rhs.capacity { return lhs.capacity < rhs.capacity }
            return lhs.signature < rhs.signature
        }
    }

    private let states: [TubeState]

    init(_ board: Board, rules: MoveRules = .standard) {
        let receiveOnly = board.receiveOnlyIndices(rules)
        self.states = board.tubes.indices.map { index in
            let role: UInt8
            if rules.frozen.contains(index) {
                role = 2
            } else if receiveOnly.contains(index) {
                role = 1
            } else {
                role = 0
            }
            return TubeState(signature: board[index].signature,
                             capacity: board[index].capacity,
                             role: role)
        }.sorted()
    }
}

// MARK: - MinHeap

/// Binary heap of `(priority, node index)`. The standard library has no
/// priority queue and this is forty lines, so no dependency.
nonisolated private struct MinHeap {
    private var items: [(priority: Int, node: Int)] = []

    var isEmpty: Bool { items.isEmpty }

    mutating func push(priority: Int, node: Int) {
        items.append((priority, node))
        var child = items.count - 1
        while child > 0 {
            let parent = (child - 1) / 2
            guard items[child].priority < items[parent].priority else { break }
            items.swapAt(child, parent)
            child = parent
        }
    }

    mutating func pop() -> (priority: Int, node: Int)? {
        guard let first = items.first else { return nil }
        items.swapAt(0, items.count - 1)
        items.removeLast()

        var parent = 0
        while true {
            let left = parent * 2 + 1
            let right = left + 1
            var smallest = parent
            if left < items.count, items[left].priority < items[smallest].priority {
                smallest = left
            }
            if right < items.count, items[right].priority < items[smallest].priority {
                smallest = right
            }
            if smallest == parent { break }
            items.swapAt(parent, smallest)
            parent = smallest
        }

        return first
    }
}
