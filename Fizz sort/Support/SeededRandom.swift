//
//  SeededRandom.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import Foundation

/// Deterministic RNG (SplitMix64) so a level number always produces the same
/// board. `SystemRandomNumberGenerator` would give a different puzzle every
/// launch, which breaks "level 12 is the one I'm stuck on".
nonisolated struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x4D59_5DF4_D0F3_3173 : seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
