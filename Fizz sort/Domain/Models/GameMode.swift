//
//  GameMode.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import Foundation

/// One chapter of the game. Each has its own glassware, its own colour ramp,
/// and — from `beaker` on — deeper bottles, which changes how a board plays
/// rather than just how it looks.
nonisolated enum GameMode: Int, CaseIterable {

    case classic  = 0  // standard soda bottle
    case pitcher  = 1  // wide carafe / pitcher
    case goblet   = 2  // stemmed wine goblet
    case flask    = 3  // Erlenmeyer lab flask
    case beaker   = 4  // straight-sided lab beaker, five units deep
    case testTube = 5  // narrow tube, five units deep
    case jug      = 6  // round jug, five units deep
    case decanter = 7  // long-necked decanter, six units deep (hardest)

    // MARK: - Display

    var displayName: String {
        switch self {
        case .classic:  return "Classic"
        case .pitcher:  return "Pitcher"
        case .goblet:   return "Goblet"
        case .flask:    return "Flask"
        case .beaker:   return "Tumbler"
        case .testTube: return "Test Tube"
        case .jug:      return "Jug"
        case .decanter: return "Decanter"
        }
    }

    var icon: String {
        switch self {
        case .classic:  return "🍾"
        case .pitcher:  return "🫗"
        case .goblet:   return "🏺"
        case .flask:    return "⚗️"
        case .beaker:   return "🥤"
        case .testTube: return "🌡️"
        case .jug:      return "🏆"
        case .decanter: return "🍶"
        }
    }

    var subtitle: String {
        switch self {
        case .classic:  return "Sort classic soda bottles"
        case .pitcher:  return "Carafes add flow complexity"
        case .goblet:   return "Elegant goblets, trickier pours"
        case .flask:    return "Lab flasks — narrow necks"
        case .beaker:   return "Flared tumblers, five layers"
        case .testTube: return "Slim tubes, long runs to unpick"
        case .jug:      return "Heavy jugs, crowded benches"
        case .decanter: return "Six layers deep — the real test"
        }
    }

    // MARK: - Difficulty

    /// How many colours the first level of each mode begins with.
    var startingColorCount: Int {
        switch self {
        case .classic:  return 2
        case .pitcher:  return 3
        case .goblet:   return 4
        case .flask:    return 5
        case .beaker:   return 3
        case .testTube: return 4
        case .jug:      return 5
        case .decanter: return 5
        }
    }

    /// Units a bottle holds in this chapter. The later chapters are deeper,
    /// which is a different puzzle rather than just more of the same one: a
    /// five-layer bottle takes more unpicking than a four-layer one.
    ///
    /// Capped by `Tube.maxCapacity`, since a hero level asks for a vessel two
    /// units deeper again.
    var bottleCapacity: Int {
        switch self {
        case .classic:                            return 5
        case .pitcher, .goblet, .flask:           return 4
        case .beaker, .testTube, .jug:            return 5
        case .decanter:                           return min(6, Tube.maxCapacity)
        }
    }

    /// How tall a piece of this chapter's glassware is against its width.
    /// A beaker that gets a soda bottle's proportions just reads as a box, and
    /// a test tube needs to be visibly slimmer than everything else.
    var bottleAspect: CGFloat {
        switch self {
        case .classic:  return 2.62
        case .pitcher:  return 2.05
        case .goblet:   return 2.45
        case .flask:    return 2.20
        case .beaker:   return 2.10
        case .testTube: return 3.20
        case .jug:      return 1.85
        case .decanter: return 2.70
        }
    }

    // MARK: - UserDefaults Keys

    var currentLevelKey:    String { "fizz.mode.\(rawValue).currentLevel" }
    var lastPlayedLevelKey: String { "fizz.mode.\(rawValue).lastPlayedLevel" }
    var starsKey:           String { "fizz.mode.\(rawValue).stars" }
}
