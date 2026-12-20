//
//  ParResolving.swift
//  Fizz sort
//
//  Created by Moein on 27/08/2026.
//

import Foundation

/// Protocol abstraction for retrieving and asynchronously computing optimal par moves.
/// Keeps the Domain layer independent of specific persistence and background services.
nonisolated protocol ParResolving: AnyObject, Sendable {
    /// Returns the cached par move count for a given level and mode if known.
    func par(forLevel level: Int, mode: GameMode) -> Int?

    /// Asynchronously computes or proves par moves for the given board if not already cached.
    func computePar(forLevel level: Int, mode: GameMode, board: Board,
                    completion: @escaping @Sendable (Int?) -> Void)

    /// Records a proven par move count into the cache.
    func record(par: Int, forLevel level: Int, mode: GameMode)
}
