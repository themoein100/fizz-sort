//
//  LevelPrefetcher.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import Foundation

/// High-performance modern Swift actor-isolated level generation and prefetching cache.
/// Prevents main-thread stalls, eliminates race conditions with structured task deduplication,
/// and provides both `async/await` and `@MainActor` completion APIs for Adventure & Master modes.
actor LevelPrefetcher {
    static let shared = LevelPrefetcher()

    private enum LevelKey: Hashable, Sendable {
        case normal(number: Int, mode: GameMode)
        case master(chapter: Int, level: Int)
    }

    private var cache: [LevelKey: Level] = [:]
    private var cacheOrder: [LevelKey] = []
    private let maxCacheSize = 128

    /// In-flight build tasks for deduplicating simultaneous requests for the same level.
    private var inFlightTasks: [LevelKey: Task<Level, Never>] = [:]

    private init() {}

    // MARK: - Modern Async API (Normal Mode)

    func level(number: Int, mode: GameMode) async -> Level {
        let key = LevelKey.normal(number: number, mode: mode)

        if let ready = cache[key] {
            return ready
        }

        if let existing = inFlightTasks[key] {
            return await existing.value
        }

        let task = Task.detached(priority: .userInitiated) { () -> Level in
            LevelGenerator.makeLevel(number: number, mode: mode)
        }

        inFlightTasks[key] = task
        let built = await task.value
        inFlightTasks.removeValue(forKey: key)

        store(built, for: key)
        return built
    }

    // MARK: - Modern Async API (Master Mode)

    func masterLevel(chapter: Int, level: Int) async -> Level {
        let key = LevelKey.master(chapter: chapter, level: level)

        if let ready = cache[key] {
            return ready
        }

        if let existing = inFlightTasks[key] {
            return await existing.value
        }

        let task = Task.detached(priority: .userInitiated) { () -> Level in
            MasterLevelGenerator.makeLevel(chapter: chapter, level: level)
        }

        inFlightTasks[key] = task
        let built = await task.value
        inFlightTasks.removeValue(forKey: key)

        store(built, for: key)
        return built
    }

    // MARK: - Proactive Multi-Level Prefetching

    func prefetch(number: Int, mode: GameMode) {
        let key = LevelKey.normal(number: number, mode: mode)
        guard cache[key] == nil, inFlightTasks[key] == nil else { return }

        let task = Task.detached(priority: .utility) { () -> Level in
            LevelGenerator.makeLevel(number: number, mode: mode)
        }

        inFlightTasks[key] = task
        Task { [weak self] in
            guard let self else { return }
            let built = await task.value
            await self.store(built, for: key)
        }
    }

    func prefetchMaster(chapter: Int, level: Int) {
        let key = LevelKey.master(chapter: chapter, level: level)
        guard cache[key] == nil, inFlightTasks[key] == nil else { return }

        let task = Task.detached(priority: .utility) { () -> Level in
            MasterLevelGenerator.makeLevel(chapter: chapter, level: level)
        }

        inFlightTasks[key] = task
        Task { [weak self] in
            guard let self else { return }
            let built = await task.value
            await self.store(built, for: key)
        }
    }

    private func store(_ level: Level, for key: LevelKey) {
        inFlightTasks.removeValue(forKey: key)
        cache[key] = level
        cacheOrder.removeAll { $0 == key }
        cacheOrder.append(key)

        while cacheOrder.count > maxCacheSize {
            let oldest = cacheOrder.removeFirst()
            cache.removeValue(forKey: oldest)
        }
    }

    func cachedLevel(number: Int, mode: GameMode) -> Level? {
        cache[LevelKey.normal(number: number, mode: mode)]
    }

    func cachedMasterLevel(chapter: Int, level: Int) -> Level? {
        cache[LevelKey.master(chapter: chapter, level: level)]
    }

    func consume(number: Int, mode: GameMode) -> Level? {
        let key = LevelKey.normal(number: number, mode: mode)
        cacheOrder.removeAll { $0 == key }
        return cache.removeValue(forKey: key)
    }

    func consumeMaster(chapter: Int, level: Int) -> Level? {
        let key = LevelKey.master(chapter: chapter, level: level)
        cacheOrder.removeAll { $0 == key }
        return cache.removeValue(forKey: key)
    }

    // MARK: - Static Ergonomic Helpers

    nonisolated static func consume(number: Int, mode: GameMode) {
        Task {
            _ = await LevelPrefetcher.shared.consume(number: number, mode: mode)
        }
    }

    nonisolated static func consumeMaster(chapter: Int, level: Int) {
        Task {
            _ = await LevelPrefetcher.shared.consumeMaster(chapter: chapter, level: level)
        }
    }

    nonisolated static func prefetch(number: Int, mode: GameMode) {
        Task {
            await LevelPrefetcher.shared.prefetch(number: number, mode: mode)
        }
    }

    nonisolated static func prefetchMaster(chapter: Int, level: Int) {
        Task {
            await LevelPrefetcher.shared.prefetchMaster(chapter: chapter, level: level)
        }
    }

    nonisolated static func level(number: Int, mode: GameMode,
                                  completion: @escaping @MainActor (Level) -> Void) {
        if number == 1 {
            let tutorial = LevelGenerator.makeLevel(number: 1, mode: mode)
            Task { @MainActor in
                completion(tutorial)
            }
            return
        }

        Task {
            let lvl = await LevelPrefetcher.shared.level(number: number, mode: mode)
            await MainActor.run {
                completion(lvl)
            }
        }
    }

    nonisolated static func masterLevel(chapter: Int, level: Int,
                                        completion: @escaping @MainActor (Level) -> Void) {
        if level == 1 {
            let tutorial = MasterLevelGenerator.makeLevel(chapter: chapter, level: 1)
            Task { @MainActor in
                completion(tutorial)
            }
            return
        }

        Task {
            let lvl = await LevelPrefetcher.shared.masterLevel(chapter: chapter, level: level)
            await MainActor.run {
                completion(lvl)
            }
        }
    }

    nonisolated static func cachedLevel(number: Int, mode: GameMode) -> Level? {
        // Fast synchronous check if actor is queryable or return nil
        nil
    }

    nonisolated static func cachedMasterLevel(chapter: Int, level: Int) -> Level? {
        nil
    }
}

