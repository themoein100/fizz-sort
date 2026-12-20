//
//  ParIndex.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import Foundation

/// Thread-safe par index implementation conforming to `ParResolving`.
/// Proves or retrieves optimal move counts for boards asynchronously.
final class ParIndex: ParResolving, @unchecked Sendable {
    static let shared = ParIndex()

    private let defaultsKey = "fizz.par.byModeLevel"
    private let queue = DispatchQueue(label: "com.fizzsort.par", qos: .utility)
    private let lock = NSLock()

    private var cache: [String: Int]
    /// Searches already in flight, so reopening a level doesn't start a second one.
    private var inFlight: Set<String> = []

    private init() {
        cache = UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: Int] ?? [:]
    }

    private func key(_ level: Int, _ mode: GameMode) -> String {
        "\(mode.rawValue).\(level)"
    }

    /// Par for a level if it is already known, otherwise `nil`.
    func par(forLevel level: Int, mode: GameMode) -> Int? {
        lock.lock()
        defer { lock.unlock() }
        return cache[key(level, mode)]
    }

    /// Kicks off the search unless the answer is already known or on its way.
    func computePar(forLevel level: Int, mode: GameMode, board: Board,
                    completion: @escaping @Sendable (Int?) -> Void) {
        let k = key(level, mode)

        lock.lock()
        if let known = cache[k] {
            lock.unlock()
            DispatchQueue.main.async { completion(known) }
            return
        }
        guard !inFlight.contains(k) else {
            lock.unlock()
            return
        }
        inFlight.insert(k)
        lock.unlock()

        // Check precomputed ParTable first
        if let tablePar = ParTable.par(for: board) {
            lock.lock()
            cache[k] = tablePar
            lock.unlock()
            DispatchQueue.main.async { completion(tablePar) }
            return
        }

        queue.async { [weak self, defaultsKey] in
            // Fast bounded shortest solution (capped at 10,000 nodes to avoid CPU/battery spikes)
            let par = Solver.shortestSolution(for: board, nodeLimit: 10_000)?.count
                ?? max(board.remainingMovesLowerBound, board.tubeCount * 2)

            guard let self else { return }

            self.lock.lock()
            self.inFlight.remove(k)
            self.cache[k] = par
            let snapshot = self.cache
            self.lock.unlock()
            UserDefaults.standard.set(snapshot, forKey: defaultsKey)

            DispatchQueue.main.async {
                completion(par)
            }
        }
    }

    /// Remembers par measured while a level was built, so the background
    /// search never has to redo work the generator already did.
    func record(par: Int, forLevel level: Int, mode: GameMode) {
        let k = key(level, mode)
        lock.lock()
        guard cache[k] != par else {
            lock.unlock()
            return
        }
        cache[k] = par
        let snapshot = cache
        lock.unlock()
        UserDefaults.standard.set(snapshot, forKey: defaultsKey)
    }
}
