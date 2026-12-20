//
//  GlassMouth.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import CoreGraphics
import Foundation

/// The head of a piece of glassware: the rim, the ring of thick glass under
/// it, and the opening through the middle.
///
/// The outline of a bottle and the mouth painted on top of that outline used
/// to be authored apart from each other, and the mouth's size and height were
/// written down as constants. They fitted the classic bottle and nothing else:
/// on a flask the collar overhung the neck it was supposed to sit on, and on a
/// hero vessel — whose neck ends wherever the body happens to stop — it
/// floated in the air above the glass. Both are measured from this now.
nonisolated struct MouthSpec {
    let centreX: CGFloat
    /// Height of the rim ellipse's centre, i.e. the front of the opening.
    let rimY: CGFloat
    /// Outer half-width of the rim.
    let collarHalf: CGFloat
    /// Half-width of the opening through it.
    let boreHalf: CGFloat
    /// Half-width of the straight glass directly under the mouth. The lip is
    /// drawn as an overhang on top of this, and the seam under it is drawn
    /// across it, so both need to know how wide the neck they sit on is.
    let neckHalf: CGFloat
    /// Whether a thick blown-glass collar rings the opening, or the glass
    /// simply ends in a wall the thickness of its side.
    let isCollared: Bool
    /// Classic vial only. Its neck is finished in two separate pieces of
    /// glass — the rolled lip, and a second ring under the groove below it —
    /// and the glass is left clear rather than tinted, which is what the eye
    /// actually reads in the reference photograph.
    var isTwoPiece: Bool = false

    /// Every rim is drawn as if seen from the same height, or two bottles side
    /// by side look like they are standing on different shelves. The value is
    /// the ellipse an eye a little above the shelf actually sees.
    static let flatten: CGFloat = 0.30

    var collarHeight: CGFloat { collarHalf * 2 * Self.flatten }
    var boreHeight: CGFloat { boreHalf * 2 * Self.flatten }
    /// The far lip, and so the very top of the glass.
    var brimY: CGFloat { rimY + collarHeight / 2 }
    var collarBottomY: CGFloat { rimY - collarHeight / 2 }

    /// The same head one wall thickness in: the inside surface of the glass.
    /// Drawing it as well as the outside is what makes the mouth read as thick
    /// glass rather than as a line drawing of a mouth.
    func insetBy(_ wall: CGFloat) -> MouthSpec {
        MouthSpec(centreX: centreX,
                  rimY: rimY - wall * Self.flatten,
                  collarHalf: max(boreHalf + wall * 0.3, collarHalf - wall),
                  boreHalf: boreHalf,
                  neckHalf: max(boreHalf * 0.5, neckHalf - wall),
                  isCollared: isCollared,
                  isTwoPiece: isTwoPiece)
    }

    var rimRect: CGRect {
        CGRect(x: centreX - collarHalf, y: rimY - collarHeight / 2,
               width: collarHalf * 2, height: collarHeight)
    }

    var boreRect: CGRect {
        CGRect(x: centreX - boreHalf, y: rimY - boreHeight / 2,
               width: boreHalf * 2, height: boreHeight)
    }
}

nonisolated enum GlassMouth {

    // MARK: - The standard blown-glass mouth

    /// Shares of a bottle's width. Every narrow-necked piece of glassware on
    /// the board — the Classic vial, the flask, the decanter and the hero
    /// vessels — wears this one mouth. It is the piece of the art the player
    /// looks at on every move, so a chapter changes the body under it and
    /// nothing else.
    ///
    /// The two proportions that make it read as real glassware are the
    /// overhang — the rolled lip is a seventh wider than the neck it is rolled
    /// onto — and the thin wall: the bore takes most of the rim, so the eye
    /// sees a hole with glass around it rather than a ring with a hole in it.
    static let collarHalfShare: CGFloat = 0.300
    static let boreHalfShare: CGFloat = 0.180
    static let neckHalfShare: CGFloat = 0.215
    /// How far the neck's foot spreads where it meets the body. A straight
    /// tube dropped onto a body unions into a step, as if a pipe had been
    /// stuck to it.
    static let footHalfShare: CGFloat = 0.270

    /// The hero vessels wear the same mouth at three quarters the size. Their
    /// bodies are hand-drawn shapes barely wider than they are tall, and a
    /// full-sized head on one of those stops being a mouth and becomes the
    /// whole ornament.
    static let vesselScale: CGFloat = 0.76

    static func collaredSpec(width w: CGFloat, height h: CGFloat,
                             scale: CGFloat = 1) -> MouthSpec {
        let collarHalf = w * collarHalfShare * scale
        let collarHeight = collarHalf * 2 * MouthSpec.flatten
        return MouthSpec(centreX: w / 2,
                         rimY: h - collarHeight / 2 - max(3.0, w * 0.055),
                         collarHalf: collarHalf,
                         boreHalf: w * boreHalfShare * scale,
                         neckHalf: w * neckHalfShare * scale,
                         isCollared: true,
                         isTwoPiece: true)
    }

    /// The Classic chapter's mouth, and now every other narrow one: it is the
    /// same glass, taken from the small corked laboratory vial in the
    /// reference photograph.
    static func jarSpec(width w: CGFloat, height h: CGFloat) -> MouthSpec {
        collaredSpec(width: w, height: h)
    }

    /// A cup, tube or jug: no collar, just the thickness of the wall.
    static func openSpec(width w: CGFloat, height h: CGFloat,
                         rimHalf: CGFloat, wall: CGFloat) -> MouthSpec {
        let rimHeight = rimHalf * 2 * MouthSpec.flatten
        return MouthSpec(centreX: w / 2,
                         rimY: h - rimHeight / 2 - 6.0,
                         collarHalf: rimHalf,
                         boreHalf: max(rimHalf * 0.55, rimHalf - wall),
                         neckHalf: rimHalf,
                         isCollared: false)
    }

    // MARK: - Outline pieces

    /// The far side of the rim, which is all an outline sees of an opening:
    /// the walls stop at the widest point of the rim and the glass arcs over
    /// the top between them. A flat line there — which is what every
    /// silhouette here used to draw — reads as a tube sawn off square.
    /// `side` is the wall the arc starts from: -1 left, +1 right.
    static func addBackRim(_ path: CGMutablePath, _ m: MouthSpec, from side: CGFloat) {
        path.addQuadCurve(to: CGPoint(x: m.centreX - side * m.collarHalf, y: m.rimY),
                          control: CGPoint(x: m.centreX, y: m.rimY + m.collarHeight))
    }

    // MARK: - The rolled bead lip

    /// Height at which the bead leaves the neck. A rolled lip is a tube of
    /// glass folded back on itself, so it starts a little below its own widest
    /// point and leaves a shallow groove above the neck.
    static func beadFootY(_ m: MouthSpec) -> CGFloat {
        m.collarBottomY - m.collarHeight * 0.16
    }

    /// The outside of the bead, climbing from the neck out to the widest point
    /// of the rim. `side` is -1 on the left wall, +1 on the right. The curve
    /// leaves the neck almost horizontally and only then turns up, which is
    /// what makes the glass overhang instead of stepping out like a washer.
    static func addBeadUp(_ path: CGMutablePath, _ m: MouthSpec, side: CGFloat) {
        path.addCurve(to: CGPoint(x: m.centreX + side * m.collarHalf, y: m.rimY),
                      control1: CGPoint(x: m.centreX + side * m.collarHalf,
                                        y: beadFootY(m) + m.collarHeight * 0.04),
                      control2: CGPoint(x: m.centreX + side * m.collarHalf,
                                        y: m.rimY - m.collarHeight * 0.46))
    }

    /// The same bead walked the other way, for an outline coming back down.
    static func addBeadDown(_ path: CGMutablePath, _ m: MouthSpec, side: CGFloat) {
        path.addCurve(to: CGPoint(x: m.centreX + side * m.neckHalf, y: beadFootY(m)),
                      control1: CGPoint(x: m.centreX + side * m.collarHalf,
                                        y: m.rimY - m.collarHeight * 0.46),
                      control2: CGPoint(x: m.centreX + side * m.collarHalf,
                                        y: beadFootY(m) + m.collarHeight * 0.04))
    }

    // MARK: - The second ring under the lip

    /// The lower of the vial's two pieces of glass: a shallower ring, a little
    /// narrower than the lip, sitting under the groove. It is what stops the
    /// mouth reading as a single sawn-off tube — in the photograph the neck is
    /// plainly two stacked pieces with daylight in the groove between them.
    static func bandHalf(_ m: MouthSpec) -> CGFloat { m.collarHalf * 0.85 }
    static func bandHeight(_ m: MouthSpec) -> CGFloat { m.collarHeight * 0.78 }
    /// The groove has to be deep enough to be seen at the size a bottle is
    /// actually drawn on the board. A token gap of a point or two is what made
    /// the two pieces read as one lumpy tube.
    static func bandTopY(_ m: MouthSpec) -> CGFloat { beadFootY(m) - m.collarHeight * 0.52 }
    static func bandBottomY(_ m: MouthSpec) -> CGFloat { bandTopY(m) - bandHeight(m) }

    /// How far the ring's corners are rounded off. It is a short straight
    /// collar, not a bead: a curve all the way round turns the step off the
    /// neck into a spike at this scale.
    private static func bandCorner(_ m: MouthSpec) -> CGFloat {
        min(bandHeight(m) * 0.34, (bandHalf(m) - m.neckHalf) * 0.85)
    }

    /// The outside of the second ring, climbing from the neck to the groove.
    static func addBandUp(_ path: CGMutablePath, _ m: MouthSpec, side: CGFloat) {
        let x = { (half: CGFloat) in m.centreX + side * half }
        let half = bandHalf(m), c = bandCorner(m)
        let top = bandTopY(m), bottom = bandBottomY(m)
        path.addQuadCurve(to: CGPoint(x: x(half), y: bottom + c),
                          control: CGPoint(x: x(half), y: bottom))
        path.addLine(to: CGPoint(x: x(half), y: top - c))
        path.addQuadCurve(to: CGPoint(x: x(m.neckHalf), y: top),
                          control: CGPoint(x: x(half), y: top))
    }

    /// The same ring walked the other way, for an outline coming back down.
    static func addBandDown(_ path: CGMutablePath, _ m: MouthSpec, side: CGFloat) {
        let x = { (half: CGFloat) in m.centreX + side * half }
        let half = bandHalf(m), c = bandCorner(m)
        let top = bandTopY(m), bottom = bandBottomY(m)
        path.addQuadCurve(to: CGPoint(x: x(half), y: top - c),
                          control: CGPoint(x: x(half), y: top))
        path.addLine(to: CGPoint(x: x(half), y: bottom + c))
        path.addQuadCurve(to: CGPoint(x: x(m.neckHalf), y: bottom),
                          control: CGPoint(x: x(half), y: bottom))
    }

    /// The outline of the whole two-piece head, from the foot of the lower
    /// ring up over the lip and back down. Drawn on its own so the head can be
    /// outlined in clear glass while the body below keeps the board's blue
    /// edge — the tinted contour running over these two rings was hiding the
    /// step between them.
    static func headOutline(_ m: MouthSpec, downTo footY: CGFloat? = nil) -> CGPath {
        let p = CGMutablePath()
        if let footY {
            p.move(to: CGPoint(x: m.centreX + m.neckHalf, y: footY))
            p.addLine(to: CGPoint(x: m.centreX + m.neckHalf, y: bandBottomY(m)))
        } else {
            p.move(to: CGPoint(x: m.centreX + m.neckHalf, y: bandBottomY(m)))
        }
        addBandUp(p, m, side: 1)
        p.addLine(to: CGPoint(x: m.centreX + m.neckHalf, y: beadFootY(m)))
        addBeadUp(p, m, side: 1)
        addBackRim(p, m, from: 1)
        addBeadDown(p, m, side: -1)
        p.addLine(to: CGPoint(x: m.centreX - m.neckHalf, y: bandTopY(m)))
        addBandDown(p, m, side: -1)
        if let footY {
            p.addLine(to: CGPoint(x: m.centreX - m.neckHalf, y: footY))
        }
        return p
    }

    /// The whole two-piece head, walked from the neck on one side, over the
    /// rim and back down to the neck on the other. The current point must be
    /// on the neck at `bandBottomY`; `side` is the wall it starts from — -1
    /// left, +1 right — so a silhouette drawn either way round can use it.
    static func addHead(_ path: CGMutablePath, _ m: MouthSpec, from side: CGFloat) {
        addBandUp(path, m, side: side)
        path.addLine(to: CGPoint(x: m.centreX + side * m.neckHalf, y: beadFootY(m)))
        addBeadUp(path, m, side: side)
        addBackRim(path, m, from: side)
        addBeadDown(path, m, side: -side)
        path.addLine(to: CGPoint(x: m.centreX - side * m.neckHalf, y: bandTopY(m)))
        addBandDown(path, m, side: -side)
    }

    /// A whole neck, from a foot that flares out into the body up to the
    /// mouth. The foot matters more than it sounds: a straight-sided tube
    /// dropped onto a body unions into a step, as if a pipe had been stuck to
    /// it. Used by the hero vessels, whose bodies are hand-drawn shapes with
    /// no neck of their own.
    static func neckPath(_ m: MouthSpec, footY: CGFloat, footHalf: CGFloat) -> CGPath {
        let cx = m.centreX
        let shoulder = bandBottomY(m)
        let flare = max(10, shoulder - footY)

        let p = CGMutablePath()
        p.move(to: CGPoint(x: cx - footHalf, y: footY))
        p.addCurve(to: CGPoint(x: cx - m.neckHalf, y: shoulder),
                   control1: CGPoint(x: cx - footHalf, y: footY + flare * 0.46),
                   control2: CGPoint(x: cx - m.neckHalf, y: shoulder - flare * 0.42))
        addHead(p, m, from: -1)
        p.addCurve(to: CGPoint(x: cx + footHalf, y: footY),
                   control1: CGPoint(x: cx + m.neckHalf, y: shoulder - flare * 0.42),
                   control2: CGPoint(x: cx + footHalf, y: footY + flare * 0.46))
        p.closeSubpath()
        return p
    }
}
