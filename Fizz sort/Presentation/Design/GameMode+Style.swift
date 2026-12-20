//
//  GameMode+Style.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit

extension GameMode {

    /// Accent colour shown on the chapter card and the level grid header.
    var accentColor: SKColor {
        switch self {
        case .classic:  return Theme.cyan
        case .pitcher:  return Theme.lime
        case .goblet:   return Theme.coral
        case .flask:    return Theme.aqua
        case .beaker:   return Theme.star
        case .testTube: return SKColor(red: 0.72, green: 0.45, blue: 1.00, alpha: 1)
        case .jug:      return SKColor(red: 1.00, green: 0.62, blue: 0.20, alpha: 1)
        case .decanter: return SKColor(red: 1.00, green: 0.36, blue: 0.62, alpha: 1)
        }
    }

    /// The silhouette used for ordinary (non-hero-vessel) bottles in this mode.
    var silhouette: Silhouette {
        switch self {
        // Chapter 1 uses the compact, round-shouldered apothecary bottle.
        // Its open lip and double glass wall are drawn independently by
        // BottleArt, so it reads as a real vessel rather than a wine glass.
        case .classic:  return .bottle
        case .pitcher:  return .pitcher
        case .goblet:   return .goblet
        case .flask:    return .flask
        case .beaker:   return .beaker
        case .testTube: return .testTube
        case .jug:      return .jug
        case .decanter: return .decanter
        }
    }
}
