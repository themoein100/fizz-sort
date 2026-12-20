//
//  VesselShape.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import CoreGraphics
import Foundation

nonisolated struct VesselShape {
    let name: String
    /// Closed silhouette inside the unit square, origin bottom-left, y up.
    let makePath: () -> CGPath

    /// The shortest neck a body is allowed to leave room for.
    private static let minNeckShare: CGFloat = 0.155
    /// The longest one before the body is stretched to meet it instead.
    private static let maxNeckShare: CGFloat = 0.34
    /// How far a squat body may be pulled upright to keep its neck in range.
    private static let maxStretch: CGFloat = 1.35
    /// How far the neck's foot sinks into the body, so the two read as one piece.
    private static let footSinkShare: CGFloat = 0.055

    /// The outline fitted to the box, with a neck and mouth grown out of its
    /// top. The shapes are authored by hand and several of them spill outside
    /// the unit square — a cat's ears, a mushroom's cap — which used to be
    /// clipped off by the node's box. Measuring and fitting each one here is
    /// more reliable than trusting sixteen sets of hand-typed coordinates.
    ///
    /// None of them drew an opening either, so there was no clue where the
    /// liquid was meant to go in. Every vessel now gets the same mouth, and it
    /// always reaches the top of the box: the collar painted over it is drawn
    /// from the same measurements, and a body that stopped short used to leave
    /// that collar hanging in mid-air above the glass.
    func path(width: CGFloat, height: CGFloat) -> CGPath {
        guard let parts = parts(width: width, height: height) else {
            var transform = CGAffineTransform(scaleX: width, y: height)
            return makePath().copy(using: &transform) ?? makePath()
        }
        // Both halves are hand-authored, and several of them wind the opposite
        // way round from the neck. Unioning those directly punches a hole
        // through the overlap instead of welding it — the notch that used to
        // sit under the cat's ears and inside the frog's shoulders.
        return parts.body.normalized(using: .winding)
            .union(parts.neck.normalized(using: .winding), using: .winding)
    }

    private func parts(width w: CGFloat, height h: CGFloat) -> (body: CGPath, neck: CGPath)? {
        guard w > 0, h > 0 else { return nil }
        let raw = makePath()
        let box = raw.boundingBoxOfPath
        guard box.width > 0, box.height > 0, box.width.isFinite, box.height.isFinite else { return nil }

        // Uniform scale, so a shape keeps its proportions instead of being
        // stretched to whatever box it is handed. The body may climb as far as
        // the shortest neck allows.
        let scale = min(w / box.width, (h * (1 - Self.minNeckShare)) / box.height)
        let drawnWidth = box.width * scale
        var drawnHeight = box.height * scale

        // A squat shape — a cloud, a bear — fits so far below the rim that the
        // neck would have to span half the bottle to reach it. Pull the body up
        // a little instead; past that the neck simply grows long, which reads
        // as a potion flask rather than a mistake.
        let wanted = h * (1 - Self.maxNeckShare)
        let stretch = drawnHeight < wanted ? min(Self.maxStretch, wanted / drawnHeight) : 1
        drawnHeight *= stretch

        // Centred horizontally, standing on the base of the box.
        var fit = CGAffineTransform(translationX: (w - drawnWidth) / 2 - box.minX * scale,
                                    y: -box.minY * scale * stretch)
            .scaledBy(x: scale, y: scale * stretch)
        guard let body = raw.copy(using: &fit) else { return nil }

        let m = GlassMouth.collaredSpec(width: w, height: h, scale: GlassMouth.vesselScale)
        // Where the neck should be planted: the top of the body under the neck
        let crown = bodyTop(of: body, atX: m.centreX, ceiling: drawnHeight)
        let footY = max(0, min(crown - h * Self.footSinkShare, GlassMouth.bandBottomY(m) - h * 0.03))
        let neck = GlassMouth.neckPath(m,
                                       footY: footY,
                                       footHalf: w * GlassMouth.footHalfShare
                                                   * GlassMouth.vesselScale)
        return (body, neck)
    }

    /// How high the body reaches straight up the middle, found by sampling:
    /// the outlines are hand-authored curves, so there is nothing to read it
    /// off of.
    private func bodyTop(of body: CGPath, atX x: CGFloat, ceiling: CGFloat) -> CGFloat {
        let steps = 96
        for step in 0...steps {
            let y = ceiling * (1 - CGFloat(step) / CGFloat(steps))
            if body.contains(CGPoint(x: x, y: y), using: .winding) { return y }
        }
        return ceiling
    }
}

nonisolated enum VesselShapeCatalog {

    /// Hand-authored shapes. Always available, no network needed.
    static let builtIn: [VesselShape] = [
        VesselShape(name: "frog", makePath: frog),
        VesselShape(name: "rabbit", makePath: rabbit),
        VesselShape(name: "dolphin", makePath: dolphin),
        VesselShape(name: "cat", makePath: cat),
        VesselShape(name: "owl", makePath: owl),
        VesselShape(name: "penguin", makePath: penguin),
        VesselShape(name: "fox", makePath: fox),
        VesselShape(name: "whale", makePath: whale),
        VesselShape(name: "bear", makePath: bear),
        VesselShape(name: "turtle", makePath: turtle),
        VesselShape(name: "duck", makePath: duck),
        VesselShape(name: "butterfly", makePath: butterfly),
        VesselShape(name: "dragon", makePath: dragon),
        VesselShape(name: "fish", makePath: fish),
        VesselShape(name: "star", makePath: star),
        VesselShape(name: "potion", makePath: potion),
        VesselShape(name: "heart", makePath: heart),
        VesselShape(name: "barrel", makePath: barrel),
        VesselShape(name: "apple", makePath: apple),
        VesselShape(name: "mushroom", makePath: mushroom),
        VesselShape(name: "flower", makePath: flower),
        VesselShape(name: "diamond", makePath: diamond),
        VesselShape(name: "bell", makePath: bell),
        VesselShape(name: "jar", makePath: jar),
        VesselShape(name: "ghost", makePath: ghost),
        VesselShape(name: "cloud", makePath: cloud),
        VesselShape(name: "egg", makePath: egg)
    ]

    /// Shape for a hero level. Cycles through all 27 handcrafted built-in shapes across levels.
    static func shape(forLevel level: Int,
                      mode: GameMode = .classic,
                      extras: [VesselShape] = [],
                      ordinalOffset: Int = 0) -> VesselShape {
        let heroOrdinal = max(0, (level / LevelGenerator.heroLevelInterval) - 1)
        let idx = (heroOrdinal + ordinalOffset * 7 + mode.rawValue * 3) % builtIn.count
        return builtIn[idx]
    }

    // MARK: - Procedural Generators

    private static func proceduralPotionFlask(seed: UInt64) -> CGPath {
        let p = CGMutablePath()
        let bottomY: CGFloat = 0.04
        let bulbHeight: CGFloat = 0.65 + CGFloat((seed >> 4) % 15) * 0.01
        let bulbWidth: CGFloat = 0.44 + CGFloat((seed >> 8) % 10) * 0.01
        let neckWidth: CGFloat = 0.12 + CGFloat((seed >> 12) % 8) * 0.01
        let midX: CGFloat = 0.5

        p.move(to: CGPoint(x: midX - neckWidth, y: 0.98))
        p.addLine(to: CGPoint(x: midX + neckWidth, y: 0.98))
        p.addLine(to: CGPoint(x: midX + neckWidth * 0.75, y: bulbHeight))
        p.addCurve(to: CGPoint(x: midX + bulbWidth, y: bulbHeight * 0.5),
                   control1: CGPoint(x: midX + bulbWidth * 0.9, y: bulbHeight * 0.85),
                   control2: CGPoint(x: midX + bulbWidth, y: bulbHeight * 0.7))
        p.addCurve(to: CGPoint(x: midX, y: bottomY),
                   control1: CGPoint(x: midX + bulbWidth, y: bottomY * 2),
                   control2: CGPoint(x: midX + bulbWidth * 0.5, y: bottomY))
        p.addCurve(to: CGPoint(x: midX - bulbWidth, y: bulbHeight * 0.5),
                   control1: CGPoint(x: midX - bulbWidth * 0.5, y: bottomY),
                   control2: CGPoint(x: midX - bulbWidth, y: bottomY * 2))
        p.addCurve(to: CGPoint(x: midX - neckWidth * 0.75, y: bulbHeight),
                   control1: CGPoint(x: midX - bulbWidth, y: bulbHeight * 0.7),
                   control2: CGPoint(x: midX - bulbWidth * 0.9, y: bulbHeight * 0.85))
        p.closeSubpath()
        return p
    }

    private static func proceduralErlenmeyer(seed: UInt64) -> CGPath {
        let p = CGMutablePath()
        let baseCorner: CGFloat = 0.08
        let baseWidth: CGFloat = 0.44 + CGFloat((seed >> 3) % 8) * 0.01
        let neckWidth: CGFloat = 0.14
        let shoulderY: CGFloat = 0.72

        p.move(to: CGPoint(x: 0.5 - neckWidth, y: 0.98))
        p.addLine(to: CGPoint(x: 0.5 + neckWidth, y: 0.98))
        p.addLine(to: CGPoint(x: 0.5 + neckWidth, y: shoulderY))
        p.addLine(to: CGPoint(x: 0.5 + baseWidth, y: 0.12))
        p.addQuadCurve(to: CGPoint(x: 0.5 + baseWidth - baseCorner, y: 0.03),
                       control: CGPoint(x: 0.5 + baseWidth, y: 0.03))
        p.addLine(to: CGPoint(x: 0.5 - baseWidth + baseCorner, y: 0.03))
        p.addQuadCurve(to: CGPoint(x: 0.5 - baseWidth, y: 0.12),
                       control: CGPoint(x: 0.5 - baseWidth, y: 0.03))
        p.addLine(to: CGPoint(x: 0.5 - neckWidth, y: shoulderY))
        p.closeSubpath()
        return p
    }

    private static func proceduralDoubleBulb(seed: UInt64) -> CGPath {
        let p = CGMutablePath()
        let midX: CGFloat = 0.5
        let lowerBulbW: CGFloat = 0.44
        let upperBulbW: CGFloat = 0.32
        let waistW: CGFloat = 0.20

        p.move(to: CGPoint(x: midX - 0.14, y: 0.98))
        p.addLine(to: CGPoint(x: midX + 0.14, y: 0.98))
        p.addCurve(to: CGPoint(x: midX + upperBulbW, y: 0.75),
                   control1: CGPoint(x: midX + 0.14, y: 0.88),
                   control2: CGPoint(x: midX + upperBulbW, y: 0.84))
        p.addCurve(to: CGPoint(x: midX + waistW, y: 0.52),
                   control1: CGPoint(x: midX + upperBulbW, y: 0.64),
                   control2: CGPoint(x: midX + waistW, y: 0.60))
        p.addCurve(to: CGPoint(x: midX + lowerBulbW, y: 0.26),
                   control1: CGPoint(x: midX + lowerBulbW, y: 0.44),
                   control2: CGPoint(x: midX + lowerBulbW, y: 0.36))
        p.addCurve(to: CGPoint(x: midX, y: 0.04),
                   control1: CGPoint(x: midX + lowerBulbW, y: 0.10),
                   control2: CGPoint(x: midX + 0.2, y: 0.04))
        p.addCurve(to: CGPoint(x: midX - lowerBulbW, y: 0.26),
                   control1: CGPoint(x: midX - 0.2, y: 0.04),
                   control2: CGPoint(x: midX - lowerBulbW, y: 0.10))
        p.addCurve(to: CGPoint(x: midX - waistW, y: 0.52),
                   control1: CGPoint(x: midX - lowerBulbW, y: 0.36),
                   control2: CGPoint(x: midX - lowerBulbW, y: 0.44))
        p.addCurve(to: CGPoint(x: midX - upperBulbW, y: 0.75),
                   control1: CGPoint(x: midX - waistW, y: 0.60),
                   control2: CGPoint(x: midX - upperBulbW, y: 0.64))
        p.addCurve(to: CGPoint(x: midX - 0.14, y: 0.98),
                   control1: CGPoint(x: midX - upperBulbW, y: 0.84),
                   control2: CGPoint(x: midX - 0.14, y: 0.88))
        p.closeSubpath()
        return p
    }

    private static func proceduralCrystalJar(seed: UInt64) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.36, y: 0.96))
        p.addLine(to: CGPoint(x: 0.64, y: 0.96))
        p.addLine(to: CGPoint(x: 0.76, y: 0.80))
        p.addLine(to: CGPoint(x: 0.96, y: 0.55))
        p.addLine(to: CGPoint(x: 0.88, y: 0.20))
        p.addLine(to: CGPoint(x: 0.62, y: 0.04))
        p.addLine(to: CGPoint(x: 0.38, y: 0.04))
        p.addLine(to: CGPoint(x: 0.12, y: 0.20))
        p.addLine(to: CGPoint(x: 0.04, y: 0.55))
        p.addLine(to: CGPoint(x: 0.24, y: 0.80))
        p.closeSubpath()
        return p
    }

    private static func proceduralScallopedVase(seed: UInt64) -> CGPath {
        let p = CGMutablePath()
        let midX: CGFloat = 0.5
        p.move(to: CGPoint(x: midX - 0.16, y: 0.96))
        p.addLine(to: CGPoint(x: midX + 0.16, y: 0.96))
        p.addQuadCurve(to: CGPoint(x: midX + 0.44, y: 0.70), control: CGPoint(x: midX + 0.38, y: 0.90))
        p.addQuadCurve(to: CGPoint(x: midX + 0.22, y: 0.48), control: CGPoint(x: midX + 0.46, y: 0.58))
        p.addQuadCurve(to: CGPoint(x: midX + 0.46, y: 0.22), control: CGPoint(x: midX + 0.48, y: 0.36))
        p.addQuadCurve(to: CGPoint(x: midX, y: 0.04), control: CGPoint(x: midX + 0.42, y: 0.04))
        p.addQuadCurve(to: CGPoint(x: midX - 0.46, y: 0.22), control: CGPoint(x: midX - 0.42, y: 0.04))
        p.addQuadCurve(to: CGPoint(x: midX - 0.22, y: 0.48), control: CGPoint(x: midX - 0.48, y: 0.36))
        p.addQuadCurve(to: CGPoint(x: midX - 0.44, y: 0.70), control: CGPoint(x: midX - 0.46, y: 0.58))
        p.addQuadCurve(to: CGPoint(x: midX - 0.16, y: 0.96), control: CGPoint(x: midX - 0.38, y: 0.90))
        p.closeSubpath()
        return p
    }

    private static func proceduralHourglassFlask(seed: UInt64) -> CGPath {
        let p = CGMutablePath()
        let midX: CGFloat = 0.5
        p.move(to: CGPoint(x: midX - 0.18, y: 0.98))
        p.addLine(to: CGPoint(x: midX + 0.18, y: 0.98))
        p.addCurve(to: CGPoint(x: midX + 0.42, y: 0.78), control1: CGPoint(x: midX + 0.20, y: 0.90), control2: CGPoint(x: midX + 0.42, y: 0.86))
        p.addCurve(to: CGPoint(x: midX + 0.16, y: 0.50), control1: CGPoint(x: midX + 0.42, y: 0.65), control2: CGPoint(x: midX + 0.16, y: 0.58))
        p.addCurve(to: CGPoint(x: midX + 0.44, y: 0.20), control1: CGPoint(x: midX + 0.16, y: 0.42), control2: CGPoint(x: midX + 0.44, y: 0.35))
        p.addQuadCurve(to: CGPoint(x: midX, y: 0.04), control: CGPoint(x: midX + 0.44, y: 0.04))
        p.addQuadCurve(to: CGPoint(x: midX - 0.44, y: 0.20), control: CGPoint(x: midX - 0.44, y: 0.04))
        p.addCurve(to: CGPoint(x: midX - 0.16, y: 0.50), control1: CGPoint(x: midX - 0.44, y: 0.35), control2: CGPoint(x: midX - 0.16, y: 0.42))
        p.addCurve(to: CGPoint(x: midX - 0.42, y: 0.78), control1: CGPoint(x: midX - 0.16, y: 0.58), control2: CGPoint(x: midX - 0.42, y: 0.65))
        p.addCurve(to: CGPoint(x: midX - 0.18, y: 0.98), control1: CGPoint(x: midX - 0.42, y: 0.86), control2: CGPoint(x: midX - 0.20, y: 0.90))
        p.closeSubpath()
        return p
    }

    // MARK: - Shapes
    // Unit square, y up. Deliberately chunky: a vessel needs width at every
    // height or the liquid inside it doesn't read.

    private static func heart() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.5, y: 0.03))
        p.addCurve(to: CGPoint(x: 0.02, y: 0.68),
                   control1: CGPoint(x: 0.16, y: 0.28), control2: CGPoint(x: 0.02, y: 0.48))
        p.addCurve(to: CGPoint(x: 0.5, y: 0.80),
                   control1: CGPoint(x: 0.02, y: 0.92), control2: CGPoint(x: 0.32, y: 1.00))
        p.addCurve(to: CGPoint(x: 0.98, y: 0.68),
                   control1: CGPoint(x: 0.68, y: 1.00), control2: CGPoint(x: 0.98, y: 0.92))
        p.addCurve(to: CGPoint(x: 0.5, y: 0.03),
                   control1: CGPoint(x: 0.98, y: 0.48), control2: CGPoint(x: 0.84, y: 0.28))
        p.closeSubpath()
        return p
    }

    private static func barrel() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.20, y: 0.03))
        p.addLine(to: CGPoint(x: 0.80, y: 0.03))
        p.addCurve(to: CGPoint(x: 0.80, y: 0.97),
                   control1: CGPoint(x: 1.00, y: 0.32), control2: CGPoint(x: 1.00, y: 0.68))
        p.addLine(to: CGPoint(x: 0.20, y: 0.97))
        p.addCurve(to: CGPoint(x: 0.20, y: 0.03),
                   control1: CGPoint(x: 0.00, y: 0.68), control2: CGPoint(x: 0.00, y: 0.32))
        p.closeSubpath()
        return p
    }

    private static func cat() -> CGPath {
        let p = CGMutablePath()
        // Ears.
        p.move(to: CGPoint(x: 0.13, y: 0.72))
        p.addLine(to: CGPoint(x: 0.20, y: 0.99))
        p.addLine(to: CGPoint(x: 0.40, y: 0.85))
        p.addLine(to: CGPoint(x: 0.60, y: 0.85))
        p.addLine(to: CGPoint(x: 0.80, y: 0.99))
        p.addLine(to: CGPoint(x: 0.87, y: 0.72))
        // Cheeks and chin.
        p.addCurve(to: CGPoint(x: 0.50, y: 0.02),
                   control1: CGPoint(x: 1.02, y: 0.42), control2: CGPoint(x: 0.86, y: 0.02))
        p.addCurve(to: CGPoint(x: 0.13, y: 0.72),
                   control1: CGPoint(x: 0.14, y: 0.02), control2: CGPoint(x: -0.02, y: 0.42))
        p.closeSubpath()
        return p
    }

    private static func frog() -> CGPath {
        let p = CGMutablePath()
        // Wide body with cute webbed bottom and expressive eye bumps
        p.move(to: CGPoint(x: 0.12, y: 0.08))
        // Webbed feet on the left
        p.addQuadCurve(to: CGPoint(x: 0.04, y: 0.02), control: CGPoint(x: 0.08, y: -0.02))
        p.addQuadCurve(to: CGPoint(x: 0.22, y: 0.02), control: CGPoint(x: 0.12, y: 0.06))
        p.addQuadCurve(to: CGPoint(x: 0.38, y: 0.02), control: CGPoint(x: 0.30, y: 0.06))
        p.addQuadCurve(to: CGPoint(x: 0.50, y: 0.02), control: CGPoint(x: 0.44, y: 0.05))
        // Symmetrical webbed feet on the right
        p.addQuadCurve(to: CGPoint(x: 0.62, y: 0.02), control: CGPoint(x: 0.56, y: 0.05))
        p.addQuadCurve(to: CGPoint(x: 0.78, y: 0.02), control: CGPoint(x: 0.70, y: 0.06))
        p.addQuadCurve(to: CGPoint(x: 0.96, y: 0.02), control: CGPoint(x: 0.88, y: 0.06))
        p.addQuadCurve(to: CGPoint(x: 0.88, y: 0.08), control: CGPoint(x: 0.92, y: -0.02))

        // Torso curve up to shoulders
        p.addCurve(to: CGPoint(x: 0.88, y: 0.46),
                   control1: CGPoint(x: 0.96, y: 0.18), control2: CGPoint(x: 0.94, y: 0.32))
        // Neck indent below right eye
        p.addCurve(to: CGPoint(x: 0.82, y: 0.58),
                   control1: CGPoint(x: 0.84, y: 0.50), control2: CGPoint(x: 0.80, y: 0.54))
        // Right big cute bulbous eye
        p.addCurve(to: CGPoint(x: 0.62, y: 0.84),
                   control1: CGPoint(x: 0.94, y: 0.66), control2: CGPoint(x: 0.82, y: 0.86))
        // Center head curve between eyes to neck
        p.addCurve(to: CGPoint(x: 0.38, y: 0.84),
                   control1: CGPoint(x: 0.54, y: 0.76), control2: CGPoint(x: 0.46, y: 0.76))
        // Left big cute bulbous eye
        p.addCurve(to: CGPoint(x: 0.18, y: 0.58),
                   control1: CGPoint(x: 0.18, y: 0.86), control2: CGPoint(x: 0.06, y: 0.66))
        // Left neck indent & torso curve down
        p.addCurve(to: CGPoint(x: 0.12, y: 0.46),
                   control1: CGPoint(x: 0.20, y: 0.54), control2: CGPoint(x: 0.16, y: 0.50))
        p.addCurve(to: CGPoint(x: 0.12, y: 0.08),
                   control1: CGPoint(x: 0.06, y: 0.32), control2: CGPoint(x: 0.04, y: 0.18))
        p.closeSubpath()
        return p
    }

    private static func ghost() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.08, y: 0.10))
        p.addLine(to: CGPoint(x: 0.08, y: 0.62))
        p.addCurve(to: CGPoint(x: 0.92, y: 0.62),
                   control1: CGPoint(x: 0.08, y: 1.06), control2: CGPoint(x: 0.92, y: 1.06))
        p.addLine(to: CGPoint(x: 0.92, y: 0.10))
        // Wavy hem.
        p.addQuadCurve(to: CGPoint(x: 0.71, y: 0.10), control: CGPoint(x: 0.815, y: -0.06))
        p.addQuadCurve(to: CGPoint(x: 0.50, y: 0.10), control: CGPoint(x: 0.605, y: 0.24))
        p.addQuadCurve(to: CGPoint(x: 0.29, y: 0.10), control: CGPoint(x: 0.395, y: -0.06))
        p.addQuadCurve(to: CGPoint(x: 0.08, y: 0.10), control: CGPoint(x: 0.185, y: 0.24))
        p.closeSubpath()
        return p
    }

    private static func apple() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.50, y: 0.80))
        p.addCurve(to: CGPoint(x: 0.06, y: 0.55),
                   control1: CGPoint(x: 0.30, y: 0.92), control2: CGPoint(x: 0.06, y: 0.82))
        p.addCurve(to: CGPoint(x: 0.50, y: 0.02),
                   control1: CGPoint(x: 0.06, y: 0.22), control2: CGPoint(x: 0.26, y: 0.02))
        p.addCurve(to: CGPoint(x: 0.94, y: 0.55),
                   control1: CGPoint(x: 0.74, y: 0.02), control2: CGPoint(x: 0.94, y: 0.22))
        p.addCurve(to: CGPoint(x: 0.50, y: 0.80),
                   control1: CGPoint(x: 0.94, y: 0.82), control2: CGPoint(x: 0.70, y: 0.92))
        p.closeSubpath()
        return p
    }

    private static func cloud() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.16, y: 0.14))
        p.addLine(to: CGPoint(x: 0.84, y: 0.14))
        p.addCurve(to: CGPoint(x: 0.84, y: 0.52),
                   control1: CGPoint(x: 1.02, y: 0.14), control2: CGPoint(x: 1.02, y: 0.52))
        p.addCurve(to: CGPoint(x: 0.62, y: 0.76),
                   control1: CGPoint(x: 0.90, y: 0.70), control2: CGPoint(x: 0.78, y: 0.80))
        p.addCurve(to: CGPoint(x: 0.32, y: 0.74),
                   control1: CGPoint(x: 0.54, y: 0.94), control2: CGPoint(x: 0.36, y: 0.92))
        p.addCurve(to: CGPoint(x: 0.16, y: 0.52),
                   control1: CGPoint(x: 0.18, y: 0.76), control2: CGPoint(x: 0.10, y: 0.68))
        p.addCurve(to: CGPoint(x: 0.16, y: 0.14),
                   control1: CGPoint(x: -0.02, y: 0.52), control2: CGPoint(x: -0.02, y: 0.14))
        p.closeSubpath()
        return p
    }

    private static func fish() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.28, y: 0.03))
        p.addLine(to: CGPoint(x: 0.72, y: 0.03))
        // Right side and fin
        p.addCurve(to: CGPoint(x: 0.94, y: 0.40),
                   control1: CGPoint(x: 0.90, y: 0.03), control2: CGPoint(x: 0.98, y: 0.20))
        p.addQuadCurve(to: CGPoint(x: 0.76, y: 0.65), control: CGPoint(x: 0.90, y: 0.55))
        p.addCurve(to: CGPoint(x: 0.62, y: 0.88),
                   control1: CGPoint(x: 0.82, y: 0.76), control2: CGPoint(x: 0.74, y: 0.88))
        // Top neck opening
        p.addLine(to: CGPoint(x: 0.38, y: 0.88))
        // Left side and fin
        p.addCurve(to: CGPoint(x: 0.24, y: 0.65),
                   control1: CGPoint(x: 0.26, y: 0.88), control2: CGPoint(x: 0.18, y: 0.76))
        p.addQuadCurve(to: CGPoint(x: 0.06, y: 0.40), control: CGPoint(x: 0.10, y: 0.55))
        p.addCurve(to: CGPoint(x: 0.28, y: 0.03),
                   control1: CGPoint(x: 0.02, y: 0.20), control2: CGPoint(x: 0.10, y: 0.03))
        p.closeSubpath()
        return p
    }

    private static func egg() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.50, y: 0.01))
        p.addCurve(to: CGPoint(x: 0.10, y: 0.44),
                   control1: CGPoint(x: 0.22, y: 0.01), control2: CGPoint(x: 0.10, y: 0.24))
        p.addCurve(to: CGPoint(x: 0.50, y: 0.99),
                   control1: CGPoint(x: 0.10, y: 0.76), control2: CGPoint(x: 0.28, y: 0.99))
        p.addCurve(to: CGPoint(x: 0.90, y: 0.44),
                   control1: CGPoint(x: 0.72, y: 0.99), control2: CGPoint(x: 0.90, y: 0.76))
        p.addCurve(to: CGPoint(x: 0.50, y: 0.01),
                   control1: CGPoint(x: 0.90, y: 0.24), control2: CGPoint(x: 0.78, y: 0.01))
        p.closeSubpath()
        return p
    }

    private static func mushroom() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.32, y: 0.02))
        p.addLine(to: CGPoint(x: 0.68, y: 0.02))
        p.addCurve(to: CGPoint(x: 0.74, y: 0.46),
                   control1: CGPoint(x: 0.72, y: 0.22), control2: CGPoint(x: 0.74, y: 0.34))
        p.addLine(to: CGPoint(x: 0.96, y: 0.46))
        p.addCurve(to: CGPoint(x: 0.04, y: 0.46),
                   control1: CGPoint(x: 0.96, y: 1.06), control2: CGPoint(x: 0.04, y: 1.06))
        p.addLine(to: CGPoint(x: 0.26, y: 0.46))
        p.addCurve(to: CGPoint(x: 0.32, y: 0.02),
                   control1: CGPoint(x: 0.26, y: 0.34), control2: CGPoint(x: 0.28, y: 0.22))
        p.closeSubpath()
        return p
    }

    private static func flower() -> CGPath {
        let p = CGMutablePath()
        let centre = CGPoint(x: 0.5, y: 0.5)
        let petals = 7
        for petal in 0...(petals * 2) {
            let radius: CGFloat = petal.isMultiple(of: 2) ? 0.5 : 0.31
            let angle = CGFloat(petal) * .pi / CGFloat(petals) - .pi / 2
            let point = CGPoint(x: centre.x + cos(angle) * radius,
                                y: centre.y + sin(angle) * radius)
            if petal == 0 {
                p.move(to: point)
            } else {
                // Bulging arcs make the lobes read as petals, not as a gear.
                let previousAngle = CGFloat(petal - 1) * .pi / CGFloat(petals) - .pi / 2
                let midAngle = (angle + previousAngle) / 2
                let control = CGPoint(x: centre.x + cos(midAngle) * radius * 1.25,
                                      y: centre.y + sin(midAngle) * radius * 1.25)
                p.addQuadCurve(to: point, control: control)
            }
        }
        p.closeSubpath()
        return p
    }

    private static func duck() -> CGPath {
        let p = CGMutablePath()
        // Symmetrical, front-facing adorable duckling flask with wide base and open top neck:
        p.move(to: CGPoint(x: 0.28, y: 0.03))
        p.addLine(to: CGPoint(x: 0.72, y: 0.03))
        // Right wing and plump body
        p.addCurve(to: CGPoint(x: 0.94, y: 0.38),
                   control1: CGPoint(x: 0.92, y: 0.03), control2: CGPoint(x: 0.98, y: 0.20))
        p.addQuadCurve(to: CGPoint(x: 0.75, y: 0.58), control: CGPoint(x: 0.90, y: 0.52))
        // Right cute cheek/head
        p.addCurve(to: CGPoint(x: 0.62, y: 0.88),
                   control1: CGPoint(x: 0.82, y: 0.68), control2: CGPoint(x: 0.76, y: 0.85))
        // Top neck opening (centered smoothly around 0.50)
        p.addLine(to: CGPoint(x: 0.38, y: 0.88))
        // Left cute cheek/head
        p.addCurve(to: CGPoint(x: 0.25, y: 0.58),
                   control1: CGPoint(x: 0.24, y: 0.85), control2: CGPoint(x: 0.18, y: 0.68))
        // Left wing and plump body
        p.addQuadCurve(to: CGPoint(x: 0.06, y: 0.38), control: CGPoint(x: 0.10, y: 0.52))
        p.addCurve(to: CGPoint(x: 0.28, y: 0.03),
                   control1: CGPoint(x: 0.02, y: 0.20), control2: CGPoint(x: 0.08, y: 0.03))
        p.closeSubpath()
        return p
    }

    private static func bear() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.26, y: 0.03))
        p.addLine(to: CGPoint(x: 0.74, y: 0.03))
        // Right round flank
        p.addCurve(to: CGPoint(x: 0.92, y: 0.42),
                   control1: CGPoint(x: 0.90, y: 0.03), control2: CGPoint(x: 0.96, y: 0.22))
        p.addQuadCurve(to: CGPoint(x: 0.78, y: 0.66), control: CGPoint(x: 0.88, y: 0.56))
        // Right round ear
        p.addCurve(to: CGPoint(x: 0.62, y: 0.88),
                   control1: CGPoint(x: 0.92, y: 0.76), control2: CGPoint(x: 0.80, y: 0.96))
        // Top neck opening
        p.addLine(to: CGPoint(x: 0.38, y: 0.88))
        // Left round ear
        p.addCurve(to: CGPoint(x: 0.22, y: 0.66),
                   control1: CGPoint(x: 0.20, y: 0.96), control2: CGPoint(x: 0.08, y: 0.76))
        // Left round flank
        p.addQuadCurve(to: CGPoint(x: 0.08, y: 0.42), control: CGPoint(x: 0.12, y: 0.56))
        p.addCurve(to: CGPoint(x: 0.26, y: 0.03),
                   control1: CGPoint(x: 0.04, y: 0.22), control2: CGPoint(x: 0.10, y: 0.03))
        p.closeSubpath()
        return p
    }

    private static func bell() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.08, y: 0.04))
        p.addLine(to: CGPoint(x: 0.92, y: 0.04))
        p.addQuadCurve(to: CGPoint(x: 0.80, y: 0.34), control: CGPoint(x: 0.86, y: 0.16))
        p.addCurve(to: CGPoint(x: 0.50, y: 0.97),
                   control1: CGPoint(x: 0.80, y: 0.72), control2: CGPoint(x: 0.72, y: 0.97))
        p.addCurve(to: CGPoint(x: 0.20, y: 0.34),
                   control1: CGPoint(x: 0.28, y: 0.97), control2: CGPoint(x: 0.20, y: 0.72))
        p.addQuadCurve(to: CGPoint(x: 0.08, y: 0.04), control: CGPoint(x: 0.14, y: 0.16))
        p.closeSubpath()
        return p
    }

    private static func diamond() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.50, y: 0.00))
        p.addLine(to: CGPoint(x: 0.98, y: 0.62))
        p.addLine(to: CGPoint(x: 0.78, y: 0.98))
        p.addLine(to: CGPoint(x: 0.22, y: 0.98))
        p.addLine(to: CGPoint(x: 0.02, y: 0.62))
        p.closeSubpath()
        return p
    }

    private static func jar() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.14, y: 0.10))
        p.addQuadCurve(to: CGPoint(x: 0.24, y: 0.02), control: CGPoint(x: 0.14, y: 0.02))
        p.addLine(to: CGPoint(x: 0.76, y: 0.02))
        p.addQuadCurve(to: CGPoint(x: 0.86, y: 0.10), control: CGPoint(x: 0.86, y: 0.02))
        p.addLine(to: CGPoint(x: 0.86, y: 0.70))
        p.addQuadCurve(to: CGPoint(x: 0.68, y: 0.96), control: CGPoint(x: 0.86, y: 0.90))
        p.addLine(to: CGPoint(x: 0.32, y: 0.96))
        p.addQuadCurve(to: CGPoint(x: 0.14, y: 0.70), control: CGPoint(x: 0.14, y: 0.90))
        p.closeSubpath()
        return p
    }

    private static func rabbit() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.26, y: 0.03))
        p.addLine(to: CGPoint(x: 0.74, y: 0.03))
        p.addCurve(to: CGPoint(x: 0.82, y: 0.50),
                   control1: CGPoint(x: 0.96, y: 0.03), control2: CGPoint(x: 0.96, y: 0.32))
        p.addCurve(to: CGPoint(x: 0.76, y: 0.75),
                   control1: CGPoint(x: 0.76, y: 0.58), control2: CGPoint(x: 0.84, y: 0.66))
        p.addLine(to: CGPoint(x: 0.78, y: 0.99))
        p.addQuadCurve(to: CGPoint(x: 0.60, y: 0.99), control: CGPoint(x: 0.69, y: 1.05))
        p.addLine(to: CGPoint(x: 0.56, y: 0.78))
        p.addLine(to: CGPoint(x: 0.44, y: 0.78))
        p.addLine(to: CGPoint(x: 0.40, y: 0.99))
        p.addQuadCurve(to: CGPoint(x: 0.22, y: 0.99), control: CGPoint(x: 0.31, y: 1.05))
        p.addLine(to: CGPoint(x: 0.24, y: 0.75))
        p.addCurve(to: CGPoint(x: 0.18, y: 0.50),
                   control1: CGPoint(x: 0.16, y: 0.66), control2: CGPoint(x: 0.24, y: 0.58))
        p.addCurve(to: CGPoint(x: 0.26, y: 0.03),
                   control1: CGPoint(x: 0.04, y: 0.32), control2: CGPoint(x: 0.04, y: 0.03))
        p.closeSubpath()
        return p
    }

    private static func owl() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.25, y: 0.03))
        p.addLine(to: CGPoint(x: 0.75, y: 0.03))
        p.addCurve(to: CGPoint(x: 0.88, y: 0.46),
                   control1: CGPoint(x: 0.96, y: 0.03), control2: CGPoint(x: 0.96, y: 0.26))
        p.addCurve(to: CGPoint(x: 0.78, y: 0.74),
                   control1: CGPoint(x: 0.84, y: 0.58), control2: CGPoint(x: 0.86, y: 0.66))
        p.addLine(to: CGPoint(x: 0.84, y: 0.98))
        p.addLine(to: CGPoint(x: 0.60, y: 0.82))
        p.addQuadCurve(to: CGPoint(x: 0.40, y: 0.82), control: CGPoint(x: 0.50, y: 0.76))
        p.addLine(to: CGPoint(x: 0.16, y: 0.98))
        p.addLine(to: CGPoint(x: 0.22, y: 0.74))
        p.addCurve(to: CGPoint(x: 0.12, y: 0.46),
                   control1: CGPoint(x: 0.14, y: 0.66), control2: CGPoint(x: 0.16, y: 0.58))
        p.addCurve(to: CGPoint(x: 0.25, y: 0.03),
                   control1: CGPoint(x: 0.04, y: 0.26), control2: CGPoint(x: 0.04, y: 0.03))
        p.closeSubpath()
        return p
    }

    private static func penguin() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.24, y: 0.03))
        p.addLine(to: CGPoint(x: 0.76, y: 0.03))
        p.addCurve(to: CGPoint(x: 0.90, y: 0.35),
                   control1: CGPoint(x: 0.95, y: 0.03), control2: CGPoint(x: 0.95, y: 0.20))
        p.addQuadCurve(to: CGPoint(x: 0.80, y: 0.68), control: CGPoint(x: 0.96, y: 0.52))
        p.addCurve(to: CGPoint(x: 0.50, y: 0.95),
                   control1: CGPoint(x: 0.76, y: 0.85), control2: CGPoint(x: 0.64, y: 0.95))
        p.addCurve(to: CGPoint(x: 0.20, y: 0.68),
                   control1: CGPoint(x: 0.36, y: 0.95), control2: CGPoint(x: 0.24, y: 0.85))
        p.addQuadCurve(to: CGPoint(x: 0.10, y: 0.35), control: CGPoint(x: 0.04, y: 0.52))
        p.addCurve(to: CGPoint(x: 0.24, y: 0.03),
                   control1: CGPoint(x: 0.05, y: 0.20), control2: CGPoint(x: 0.05, y: 0.03))
        p.closeSubpath()
        return p
    }

    private static func fox() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.20, y: 0.03))
        p.addLine(to: CGPoint(x: 0.80, y: 0.03))
        p.addCurve(to: CGPoint(x: 0.88, y: 0.42),
                   control1: CGPoint(x: 0.98, y: 0.03), control2: CGPoint(x: 0.98, y: 0.25))
        p.addCurve(to: CGPoint(x: 0.78, y: 0.72),
                   control1: CGPoint(x: 0.80, y: 0.54), control2: CGPoint(x: 0.86, y: 0.64))
        p.addLine(to: CGPoint(x: 0.84, y: 0.99))
        p.addLine(to: CGPoint(x: 0.58, y: 0.82))
        p.addQuadCurve(to: CGPoint(x: 0.42, y: 0.82), control: CGPoint(x: 0.50, y: 0.76))
        p.addLine(to: CGPoint(x: 0.16, y: 0.99))
        p.addLine(to: CGPoint(x: 0.22, y: 0.72))
        p.addCurve(to: CGPoint(x: 0.12, y: 0.42),
                   control1: CGPoint(x: 0.14, y: 0.64), control2: CGPoint(x: 0.20, y: 0.54))
        p.addCurve(to: CGPoint(x: 0.20, y: 0.03),
                   control1: CGPoint(x: 0.02, y: 0.25), control2: CGPoint(x: 0.02, y: 0.03))
        p.closeSubpath()
        return p
    }

    private static func whale() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.20, y: 0.04))
        p.addLine(to: CGPoint(x: 0.80, y: 0.04))
        p.addCurve(to: CGPoint(x: 0.94, y: 0.55),
                   control1: CGPoint(x: 0.96, y: 0.12), control2: CGPoint(x: 0.98, y: 0.35))
        p.addCurve(to: CGPoint(x: 0.68, y: 0.88),
                   control1: CGPoint(x: 0.90, y: 0.75), control2: CGPoint(x: 0.80, y: 0.88))
        p.addLine(to: CGPoint(x: 0.32, y: 0.88))
        p.addCurve(to: CGPoint(x: 0.06, y: 0.55),
                   control1: CGPoint(x: 0.20, y: 0.88), control2: CGPoint(x: 0.10, y: 0.75))
        p.addCurve(to: CGPoint(x: 0.20, y: 0.04),
                   control1: CGPoint(x: 0.02, y: 0.35), control2: CGPoint(x: 0.04, y: 0.12))
        p.closeSubpath()
        return p
    }

    private static func turtle() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.24, y: 0.03))
        p.addLine(to: CGPoint(x: 0.76, y: 0.03))
        p.addQuadCurve(to: CGPoint(x: 0.92, y: 0.25), control: CGPoint(x: 0.92, y: 0.08))
        p.addCurve(to: CGPoint(x: 0.94, y: 0.65),
                   control1: CGPoint(x: 0.98, y: 0.38), control2: CGPoint(x: 0.98, y: 0.55))
        p.addCurve(to: CGPoint(x: 0.50, y: 0.92),
                   control1: CGPoint(x: 0.88, y: 0.82), control2: CGPoint(x: 0.70, y: 0.92))
        p.addCurve(to: CGPoint(x: 0.06, y: 0.65),
                   control1: CGPoint(x: 0.30, y: 0.92), control2: CGPoint(x: 0.12, y: 0.82))
        p.addCurve(to: CGPoint(x: 0.08, y: 0.25),
                   control1: CGPoint(x: 0.02, y: 0.55), control2: CGPoint(x: 0.02, y: 0.38))
        p.addQuadCurve(to: CGPoint(x: 0.24, y: 0.03), control: CGPoint(x: 0.08, y: 0.08))
        p.closeSubpath()
        return p
    }

    private static func butterfly() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.35, y: 0.03))
        p.addLine(to: CGPoint(x: 0.65, y: 0.03))
        p.addCurve(to: CGPoint(x: 0.94, y: 0.35),
                   control1: CGPoint(x: 0.85, y: 0.03), control2: CGPoint(x: 0.98, y: 0.18))
        p.addQuadCurve(to: CGPoint(x: 0.72, y: 0.54), control: CGPoint(x: 0.86, y: 0.48))
        p.addCurve(to: CGPoint(x: 0.92, y: 0.82),
                   control1: CGPoint(x: 0.92, y: 0.62), control2: CGPoint(x: 0.96, y: 0.74))
        p.addCurve(to: CGPoint(x: 0.50, y: 0.88),
                   control1: CGPoint(x: 0.86, y: 0.92), control2: CGPoint(x: 0.68, y: 0.88))
        p.addCurve(to: CGPoint(x: 0.08, y: 0.82),
                   control1: CGPoint(x: 0.32, y: 0.88), control2: CGPoint(x: 0.14, y: 0.92))
        p.addCurve(to: CGPoint(x: 0.28, y: 0.54),
                   control1: CGPoint(x: 0.04, y: 0.74), control2: CGPoint(x: 0.08, y: 0.62))
        p.addQuadCurve(to: CGPoint(x: 0.06, y: 0.35), control: CGPoint(x: 0.14, y: 0.48))
        p.addCurve(to: CGPoint(x: 0.35, y: 0.03),
                   control1: CGPoint(x: 0.02, y: 0.18), control2: CGPoint(x: 0.15, y: 0.03))
        p.closeSubpath()
        return p
    }

    private static func dragon() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.22, y: 0.03))
        p.addLine(to: CGPoint(x: 0.78, y: 0.03))
        p.addCurve(to: CGPoint(x: 0.90, y: 0.40),
                   control1: CGPoint(x: 0.98, y: 0.03), control2: CGPoint(x: 0.98, y: 0.24))
        p.addQuadCurve(to: CGPoint(x: 0.80, y: 0.68), control: CGPoint(x: 0.92, y: 0.56))
        p.addLine(to: CGPoint(x: 0.86, y: 0.98))
        p.addLine(to: CGPoint(x: 0.60, y: 0.80))
        p.addQuadCurve(to: CGPoint(x: 0.40, y: 0.80), control: CGPoint(x: 0.50, y: 0.75))
        p.addLine(to: CGPoint(x: 0.14, y: 0.98))
        p.addLine(to: CGPoint(x: 0.20, y: 0.68))
        p.addQuadCurve(to: CGPoint(x: 0.10, y: 0.40), control: CGPoint(x: 0.08, y: 0.56))
        p.addCurve(to: CGPoint(x: 0.22, y: 0.03),
                   control1: CGPoint(x: 0.02, y: 0.24), control2: CGPoint(x: 0.02, y: 0.03))
        p.closeSubpath()
        return p
    }

    private static func star() -> CGPath {
        let p = CGMutablePath()
        // Upright 5-point star potion flask: top point aligns cleanly with the bottle neck,
        // and bottom has a wide, stable shelf base allowing liquid to pool with rich, clear visibility.
        let topPoint = CGPoint(x: 0.50, y: 0.95)
        let upperRightNotch = CGPoint(x: 0.63, y: 0.68)
        let rightArm = CGPoint(x: 0.94, y: 0.63)
        let lowerRightNotch = CGPoint(x: 0.72, y: 0.38)
        let rightFoot = CGPoint(x: 0.78, y: 0.05)
        let leftFoot = CGPoint(x: 0.22, y: 0.05)
        let lowerLeftNotch = CGPoint(x: 0.28, y: 0.38)
        let leftArm = CGPoint(x: 0.06, y: 0.63)
        let upperLeftNotch = CGPoint(x: 0.37, y: 0.68)

        p.move(to: topPoint)
        p.addLine(to: upperRightNotch)
        p.addLine(to: rightArm)
        p.addLine(to: lowerRightNotch)
        p.addLine(to: rightFoot)
        p.addLine(to: leftFoot)
        p.addLine(to: lowerLeftNotch)
        p.addLine(to: leftArm)
        p.addLine(to: upperLeftNotch)
        p.closeSubpath()
        return p
    }

    private static func potion() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.26, y: 0.03))
        p.addLine(to: CGPoint(x: 0.74, y: 0.03))
        p.addCurve(to: CGPoint(x: 0.96, y: 0.46),
                   control1: CGPoint(x: 0.88, y: 0.03), control2: CGPoint(x: 0.96, y: 0.24))
        p.addCurve(to: CGPoint(x: 0.50, y: 0.92),
                   control1: CGPoint(x: 0.96, y: 0.72), control2: CGPoint(x: 0.76, y: 0.92))
        p.addCurve(to: CGPoint(x: 0.04, y: 0.46),
                   control1: CGPoint(x: 0.24, y: 0.92), control2: CGPoint(x: 0.04, y: 0.72))
        p.addCurve(to: CGPoint(x: 0.26, y: 0.03),
                   control1: CGPoint(x: 0.04, y: 0.24), control2: CGPoint(x: 0.12, y: 0.03))
        p.closeSubpath()
        return p
    }

    private static func dolphin() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.22, y: 0.03))
        p.addLine(to: CGPoint(x: 0.78, y: 0.03))
        p.addCurve(to: CGPoint(x: 0.94, y: 0.40),
                   control1: CGPoint(x: 0.96, y: 0.03), control2: CGPoint(x: 0.98, y: 0.22))
        p.addCurve(to: CGPoint(x: 0.74, y: 0.88),
                   control1: CGPoint(x: 0.90, y: 0.65), control2: CGPoint(x: 0.86, y: 0.88))
        p.addLine(to: CGPoint(x: 0.38, y: 0.88))
        p.addCurve(to: CGPoint(x: 0.06, y: 0.58),
                   control1: CGPoint(x: 0.24, y: 0.88), control2: CGPoint(x: 0.08, y: 0.76))
        p.addCurve(to: CGPoint(x: 0.22, y: 0.03),
                   control1: CGPoint(x: 0.04, y: 0.38), control2: CGPoint(x: 0.06, y: 0.03))
        p.closeSubpath()
        return p
    }
}
