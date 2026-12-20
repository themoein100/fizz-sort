//
//  Theme.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit

enum Theme {

    // MARK: - Typography

    /// The hand-drawn lettering gives the interface the same friendly fantasy
    /// character as the illustrated world, while remaining available on iOS
    /// without shipping a font file.
    enum Font {
        static let display = "ChalkboardSE-Bold"
        static let body = "ChalkboardSE-Regular"
        static let detail = "ChalkboardSE-Bold"
        static let bold = "ChalkboardSE-Bold"
    }

    // MARK: - Palette

    /// Shown for the instant before the first level paints its own backdrop.
    static let backgroundTop = SKColor(red: 0.03, green: 0.16, blue: 0.21, alpha: 1)

    // Home uses a deliberately small, warm aquatic palette that keeps every
    // screen part of the same game world.
    static let ink = SKColor(red: 0.025, green: 0.12, blue: 0.16, alpha: 1)
    static let surface = SKColor(red: 0.045, green: 0.27, blue: 0.34, alpha: 1)
    static let surfaceRaised = SKColor(red: 0.055, green: 0.37, blue: 0.44, alpha: 1)
    static let outline = SKColor(red: 0.47, green: 0.92, blue: 0.86, alpha: 0.70)
    static let aqua = SKColor(red: 0.05, green: 0.91, blue: 0.82, alpha: 1)
    static let cyan = SKColor(red: 0.06, green: 0.62, blue: 1.00, alpha: 1)
    static let lime = SKColor(red: 0.46, green: 0.96, blue: 0.20, alpha: 1)
    static let coral = SKColor(red: 1.00, green: 0.31, blue: 0.22, alpha: 1)
    // The bar belongs to the same deep-water palette as everything else. It
    // used to be a saturated red carrying five saturated badge colours, which
    // fought both the artwork above it and the badges on it.
    static let tabBar = SKColor(red: 0.035, green: 0.155, blue: 0.215, alpha: 1)
    /// Lighter than the bar, so the selected card reads as raised out of it.
    static let tabBarSelected = SKColor(red: 0.07, green: 0.33, blue: 0.41, alpha: 1)
    static let tabBarThread = SKColor(red: 0.36, green: 0.95, blue: 0.88, alpha: 1)
    /// Fill behind an unselected badge: present, but never competing with the
    /// selected tab or with the screen above.
    static let tabBadgeIdle = SKColor(red: 0.10, green: 0.28, blue: 0.35, alpha: 1)

    /// A deep midnight blue starry backdrop matching the screenshot.
    static func backdrop(forLevel level: Int) -> (top: SKColor, bottom: SKColor) {
        return (SKColor(red: 0.024, green: 0.038, blue: 0.170, alpha: 1),
                SKColor(red: 0.045, green: 0.075, blue: 0.270, alpha: 1))
    }

    /// Stable chapter backdrop: a chapter owns one atmosphere regardless of
    /// which individual level the player last opened.
    static func homeBackdrop(for mode: GameMode) -> (top: SKColor, bottom: SKColor) {
        return (SKColor(red: 0.024, green: 0.038, blue: 0.170, alpha: 1),
                SKColor(red: 0.045, green: 0.075, blue: 0.270, alpha: 1))
    }

    static let glassEdge = SKColor(red: 0.32, green: 0.68, blue: 1.0, alpha: 0.88)
    static let glassShine = SKColor(white: 1.0, alpha: 0.55)

    static let text = SKColor(white: 1.0, alpha: 0.96)
    static let textDim = SKColor(white: 1.0, alpha: 0.60)
    static let buttonFill = SKColor(white: 1.0, alpha: 0.14)
    static let buttonFillPressed = SKColor(white: 1.0, alpha: 0.30)
    static let star = SKColor(red: 1.0, green: 0.82, blue: 0.25, alpha: 1)
    static let gold = SKColor(red: 1.00, green: 0.78, blue: 0.15, alpha: 1)
    static let purpleAction = SKColor(red: 0.44, green: 0.16, blue: 0.86, alpha: 1)
    static let purpleBorder = SKColor(red: 0.68, green: 0.38, blue: 0.98, alpha: 1)
    static let warning = coral
    static let hint = SKColor(red: 0.55, green: 0.95, blue: 1.0, alpha: 1)
    /// Fill for a mystery layer the player has not uncovered yet.
    static let mystery = SKColor(red: 0.12, green: 0.14, blue: 0.18, alpha: 0.95)
    static let locked = SKColor(white: 1.0, alpha: 0.22)

    static func color(for soda: SodaColor) -> SKColor {
        let c = soda.tint
        return SKColor(red: c.r, green: c.g, blue: c.b, alpha: 1)
    }

    static func foamColor(for soda: SodaColor) -> SKColor {
        let c = soda.foamTint
        return SKColor(red: c.r, green: c.g, blue: c.b, alpha: 1)
    }

    // MARK: - Bottle geometry
    // Fractions of the bottle's width or height, so it scales from SE to iPad.

    /// Where the straight-sided body ends and the shoulder starts.
    static let shoulderStart: CGFloat = 0.82
    /// How high liquid is allowed to climb.
    static let fillTop: CGFloat = 0.93
    /// Corner radius of the bottle's base (smooth rounded vial base).
    static let baseCorner: CGFloat = 0.30
    /// Gap between the glass wall and the liquid inside it (thick crystal glass).
    static let wallInset: CGFloat = 0.070

    /// Vertical span of the bottle that liquid is allowed to occupy.
    static func liquidRange(height: CGFloat, width: CGFloat) -> (bottom: CGFloat, top: CGFloat) {
        let inset = width * wallInset
        return (bottom: inset, top: height * shoulderStart)
    }

    // MARK: - Timing

    static let liftDuration: TimeInterval = 0.22
    static let travelDuration: TimeInterval = 0.34
    static let pourUnitDuration: TimeInterval = 0.30
    static let returnDuration: TimeInterval = 0.26

    // MARK: - Layout

    /// Bottles per row, dynamically shaped according to BoardStyle (Rows, Pyramid, Inverted Pyramid)
    /// Strictly prefers 2 spacious rows up to 14 bottles so glassware remains large and easy to tap on all phones.
    static func rowSplit(for count: Int, style: BoardStyle = .rows, isMaster: Bool = false) -> [Int] {
        if count <= 4 { return [count] }

        // In Master Mode with central Blueprint plaque, prefer 2 rows (top & bottom) up to 10 tubes
        if isMaster && count <= 10 {
            let top = (count + 1) / 2
            return [top, count - top]
        }

        switch style {
        case .pyramid:
            if count <= 7 {
                let top = max(2, count / 2)
                return [count - top, top]
            }
            let top = max(2, count / 4)
            let mid = max(3, (count - top) / 2)
            let bot = count - top - mid
            return [top, mid, bot].filter { $0 > 0 }

        case .invertedPyramid:
            if count <= 7 {
                let top = max(2, (count + 1) / 2)
                return [top, count - top]
            }
            let top = max(3, (count + 2) / 3)
            let remaining = count - top
            let mid = max(2, (remaining + 1) / 2)
            let bot = remaining - mid
            return [top, mid, bot].filter { $0 > 0 }

        case .rows, .flankedLab, .grandCenterpiece:
            if count <= 10 {
                let top = (count + 1) / 2
                return [top, count - top]
            }
            if count == 11 {
                return [6, 5]
            } else if count == 12 {
                return [4, 4, 4]
            } else if count == 13 {
                return [5, 4, 4]
            } else if count == 14 {
                return [5, 5, 4]
            } else if count == 15 {
                return [5, 5, 5]
            }
            let top = (count + 2) / 3
            let remaining = count - top
            let mid = (remaining + 1) / 2
            let bot = remaining - mid
            return [top, mid, bot].filter { $0 > 0 }
        }
    }
}

extension SKColor {
    static func blend(top: SKColor, bottom: SKColor, factor: CGFloat) -> SKColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        top.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        bottom.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let f = min(max(factor, 0), 1)
        return SKColor(red: r1 * f + r2 * (1 - f),
                       green: g1 * f + g2 * (1 - f),
                       blue: b1 * f + b2 * (1 - f),
                       alpha: a1 * f + a2 * (1 - f))
    }
}
