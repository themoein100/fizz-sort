//
//  SodaColor.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import CoreGraphics
import SpriteKit

/// A single soda flavour / fantasy potion. The raw value is what the board and solver store.
nonisolated enum SodaColor: UInt8, CaseIterable {
    case cola
    case cherry
    case orange
    case lemon
    case lime
    case mint
    case blueRaspberry
    case blueberry
    case grape
    case bubblegum
    case cream
    case charcoal

    var skColor: SKColor {
        SKColor(red: tint.r, green: tint.g, blue: tint.b, alpha: 1.0)
    }

    /// Body of the liquid.
    ///
    /// Twelve confectioner's colours rather than twelve neon ones. The palette
    /// used to run every hue to the edge of the gamut — pure #FFE600 yellow,
    /// #00E6FF cyan, #0059FF blue — which glowed on a dark board but flattened
    /// each colour into a single screaming note, and left nothing to tell two
    /// of them apart but hue. These keep the saturation a step back from that
    /// edge and separate on lightness as well: a golden yellow against an amber
    /// orange, a deep royal blue against a pale periwinkle, an apple green
    /// against a teal.
    ///
    /// Distinctness is measured, not assumed. The closest pair in CIE Lab is
    /// ΔE 31 (blueberry against grape), which is a little further apart than
    /// the palette this replaces managed, so no pair got harder to tell apart
    /// in the trade.
    var tint: (r: CGFloat, g: CGFloat, b: CGFloat) {
        switch self {
        case .cherry:        return (0.85, 0.18, 0.19)   // 1.  Crimson (#D92E30)
        case .orange:        return (0.94, 0.52, 0.13)   // 2.  Amber (#F08521) — the only orange
        case .lemon:         return (0.97, 0.77, 0.11)   // 3.  Golden yellow (#F7C41C)
        case .mint:          return (0.49, 0.73, 0.17)   // 4.  Apple green (#7DBA2B) — the only green
        case .blueRaspberry: return (0.14, 0.73, 0.82)   // 5.  Teal (#24BAD1)
        case .blueberry:     return (0.10, 0.24, 0.80)   // 6.  Royal blue (#1A3DCC) — the only deep blue
        case .grape:         return (0.62, 0.20, 0.78)   // 7.  Violet (#9E33C7)
        case .bubblegum:     return (0.96, 0.36, 0.71)   // 8.  Candy pink (#F55CB5)
        case .cola:          return (0.55, 0.29, 0.21)   // 9.  Warm brown (#8C4A36)
        case .lime:          return (0.58, 0.61, 0.85)   // 10. Periwinkle (#949CD9)
        case .charcoal:      return (0.43, 0.14, 0.32)   // 11. Plum (#6E2452)
        case .cream:         return (0.96, 0.95, 0.89)   // 12. Cream (#F5F2E3)
        }
    }

    /// Foam sits on top of the liquid and is a soft, effervescent froth of the tint.
    var foamTint: (r: CGFloat, g: CGFloat, b: CGFloat) {
        let c = tint
        return (min(1.0, c.r + (1 - c.r) * 0.62),
                min(1.0, c.g + (1 - c.g) * 0.62),
                min(1.0, c.b + (1 - c.b) * 0.62))
    }

    /// Ink that stays legible on top of this flavour.
    var emblemIsDark: Bool {
        let c = tint
        let luminance = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
        return luminance > 0.65
    }

    /// Emblem drawn on the liquid so the game never depends on hue alone.
    var glyph: String {
        switch self {
        case .cola:          return "●"
        case .cherry:        return "★"
        case .orange:        return "▲"
        case .lemon:         return "✚"
        case .lime:          return "■"
        case .mint:          return "◗"
        case .blueRaspberry: return "▼"
        case .blueberry:     return "☾"
        case .grape:         return "◆"
        case .bubblegum:     return "♥"
        case .cream:         return "◍"
        case .charcoal:      return "⬢"
        }
    }
}
