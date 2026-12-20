//
//  BottleArt.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

/// What shape a piece of glassware is.
enum Silhouette {
    case bottle
    case pitcher  // wide carafe shape
    case goblet   // stemmed wine goblet
    case flask    // Erlenmeyer lab flask
    case beaker   // straight-sided lab beaker with a pour spout
    case testTube // narrow tube with a rounded base
    case jug      // round jug, short wide neck
    case decanter // wide bulb, long narrow neck
    case longTube  // oversized cylinder, used slanted on tilted boards
    case spoutTube // the same, but filled through a funnel on its side
    case vessel(VesselShape)

    /// Distinguishes cache entries; two different hearts would collide without it.
    var cacheName: String {
        switch self {
        case .bottle:   return "bottle"
        case .pitcher:  return "pitcher"
        case .goblet:   return "goblet"
        case .flask:    return "flask"
        case .beaker:   return "beaker"
        case .testTube: return "testTube"
        case .jug:      return "jug"
        case .decanter: return "decanter"
        case .longTube: return "longTube"
        case .spoutTube: return "spoutTube"
        case .vessel(let shape): return "vessel:" + shape.name
        }
    }

    var isVessel: Bool {
        if case .vessel = self { return true }
        return false
    }
}

enum BottleArt {

    // MARK: - Paths

    static func path(_ silhouette: Silhouette, width w: CGFloat, height h: CGFloat) -> CGPath {
        switch silhouette {
        case .bottle:   return bottlePath(width: w, height: h)
        case .pitcher:  return pitcherPath(width: w, height: h)
        case .goblet:   return gobletPath(width: w, height: h)
        case .flask:    return flaskPath(width: w, height: h)
        case .beaker:   return beakerPath(width: w, height: h)
        case .testTube: return testTubePath(width: w, height: h)
        case .jug:      return jugPath(width: w, height: h)
        case .decanter: return decanterPath(width: w, height: h)
        case .longTube: return longTubePath(width: w, height: h)
        case .spoutTube: return spoutTubePath(width: w, height: h)
        case .vessel(let shape): return shape.path(width: w, height: h)
        }
    }

    /// A small clear apothecary bottle: cylindrical body, short straight neck,
    /// and the rolled bead of glass the reference vial is finished with.
    static func bottlePath(width w: CGFloat, height h: CGFloat) -> CGPath {
        let m = GlassMouth.jarSpec(width: w, height: h)
        let path = CGMutablePath()
        let corner = w * 0.12
        let bodyHalf = w * 0.415
        let neckHalf = m.neckHalf
        let shoulderBottom = h * 0.685
        let shoulderTop = bottleShoulderTop(width: w, height: h)

        path.move(to: CGPoint(x: w * 0.5 - bodyHalf + corner, y: 0))
        path.addLine(to: CGPoint(x: w * 0.5 + bodyHalf - corner, y: 0))
        path.addQuadCurve(to: CGPoint(x: w * 0.5 + bodyHalf, y: corner),
                          control: CGPoint(x: w * 0.5 + bodyHalf, y: 0))
        path.addLine(to: CGPoint(x: w * 0.5 + bodyHalf, y: shoulderBottom))

        // A round shoulder, carrying the body's full width most of the way up
        // before it turns over into the neck. The short bevel this used to
        // draw is why the mouth looked like it had been borrowed from another
        // bottle: the neck arrived out of nowhere instead of growing out of
        // the glass under it.
        path.addCurve(to: CGPoint(x: m.centreX + neckHalf, y: shoulderTop),
                      control1: CGPoint(x: m.centreX + bodyHalf, y: shoulderBottom + (shoulderTop - shoulderBottom) * 0.62),
                      control2: CGPoint(x: m.centreX + neckHalf, y: shoulderTop - (shoulderTop - shoulderBottom) * 0.42))
        path.addLine(to: CGPoint(x: m.centreX + neckHalf, y: GlassMouth.bandBottomY(m)))

        // The mouth is two separate pieces of glass, as it is in the reference
        // photograph: a rolled lip at the very top, a groove, and a second,
        // slightly narrower ring under it. One straight tube with a step on
        // top of it — which is what this drew before — is the thing that made
        // it look like a washer glued to a pipe.
        GlassMouth.addHead(path, m, from: 1)
        path.addLine(to: CGPoint(x: m.centreX - neckHalf, y: shoulderTop))
        path.addCurve(to: CGPoint(x: m.centreX - bodyHalf, y: shoulderBottom),
                      control1: CGPoint(x: m.centreX - neckHalf, y: shoulderTop - (shoulderTop - shoulderBottom) * 0.42),
                      control2: CGPoint(x: m.centreX - bodyHalf, y: shoulderBottom + (shoulderTop - shoulderBottom) * 0.62))
        path.addLine(to: CGPoint(x: m.centreX - bodyHalf, y: corner))
        path.addQuadCurve(to: CGPoint(x: m.centreX - bodyHalf + corner, y: 0),
                          control: CGPoint(x: m.centreX - bodyHalf, y: 0))
        path.closeSubpath()
        return path
    }

    /// Where the vial's neck leaves its shoulder. The head is measured from
    /// the rim downwards, so the shoulder gives way to it rather than sitting
    /// at a fixed height and colliding with it.
    static func bottleShoulderTop(width w: CGFloat, height h: CGFloat) -> CGFloat {
        min(h * 0.775, GlassMouth.bandBottomY(GlassMouth.jarSpec(width: w, height: h)) - w * 0.12)
    }

    static func flaskNeckFootY(height h: CGFloat) -> CGFloat { h * 0.58 }
    static func decanterNeckFootY(height h: CGFloat) -> CGFloat { h * 0.52 }

    /// Where a narrow neck stops being a neck. The clear glass of the head is
    /// faded into the board's blue over this distance, so every narrow mouth
    /// has to say where its own neck ends.
    static func neckFootY(_ silhouette: Silhouette,
                          width w: CGFloat, height h: CGFloat) -> CGFloat {
        switch silhouette {
        case .bottle: return bottleShoulderTop(width: w, height: h)
        case .flask:  return flaskNeckFootY(height: h)
        default:
            let m = mouthSpec(silhouette, width: w, height: h) ?? GlassMouth.jarSpec(width: w, height: h)
            return m.rimY - w * 0.14
        }
    }

    /// Where liquid should be poured in, in the bottle's own space: origin at
    /// the centre of its base, y up. Everything opens over the top except the
    /// spouted tube, whose funnel is part-way up its side.
    static func mouthOffset(_ silhouette: Silhouette, width w: CGFloat, height h: CGFloat) -> CGPoint {
        if case .spoutTube = silhouette { return CGPoint(x: w * 0.46, y: h * spoutCentreY) }
        // The near edge of the rim, which is the lip the stream leaves from.
        guard let m = mouthSpec(silhouette, width: w, height: h) else { return CGPoint(x: 0, y: h) }
        return CGPoint(x: 0, y: m.rimY)
    }

    /// Height up the tube at which the side funnel sits.
    static let spoutCentreY: CGFloat = 0.60

    /// The edge liquid runs over when the bottle is tipped, in its own space.
    ///
    /// `nil` lets the liquid maths take the top of the interior, which is right
    /// for anything that opens upwards. Only the spouted tube differs: it is
    /// sealed at both ends and filled through the funnel on its side.
    static func mouthRim(_ silhouette: Silhouette,
                         width w: CGFloat, height h: CGFloat) -> [CGPoint]? {
        // The spouted tube is sealed at both ends; its funnel is the opening.
        if case .spoutTube = silhouette {
            let neckY = h * spoutCentreY
            let bell = h * 0.075
            return [CGPoint(x: w * 0.985, y: neckY - bell),
                    CGPoint(x: w * 0.985, y: neckY + bell)]
        }

        // Everything else pours over the near edge of its own opening.
        guard let m = mouthSpec(silhouette, width: w, height: h) else { return nil }
        return [CGPoint(x: m.centreX - m.boreHalf, y: m.rimY),
                CGPoint(x: m.centreX + m.boreHalf, y: m.rimY)]
    }

    /// The head each silhouette wears: where its rim sits, how wide the glass
    /// is around the opening and how wide the opening itself is. Outlines,
    /// pour rims, cap widths and the mouth painted over the glass all measure
    /// from here, so none of them can drift away from the others.
    static func mouthSpec(_ silhouette: Silhouette,
                          width w: CGFloat, height h: CGFloat) -> MouthSpec? {
        switch silhouette {
        // One blown-glass mouth for the classic apothecary cylinder vial.
        case .bottle:
            return GlassMouth.jarSpec(width: w, height: h)
        // Authentic Erlenmeyer lab flask: exact blown-glass mouth modeled on Classic
        case .flask:
            return GlassMouth.collaredSpec(width: w, height: h, scale: 0.82)
        // Elegant potion decanter: exact blown-glass mouth modeled on Classic
        case .decanter:
            return GlassMouth.collaredSpec(width: w, height: h, scale: 0.78)
        // Custom hero vessels: exactly modeled on Classic bottle's blown-glass mouth
        case .vessel:
            return GlassMouth.collaredSpec(width: w, height: h,
                                           scale: GlassMouth.vesselScale)

        // Open glassware: no collar, just the thickness of its own wall.
        case .jug:
            return GlassMouth.openSpec(width: w, height: h, rimHalf: w * 0.300, wall: w * 0.055)
        case .pitcher:
            return GlassMouth.openSpec(width: w, height: h, rimHalf: w * 0.320, wall: w * 0.045)
        case .goblet:
            return GlassMouth.openSpec(width: w, height: h, rimHalf: w * 0.432, wall: w * 0.042)
        case .testTube:
            return GlassMouth.openSpec(width: w, height: h, rimHalf: w * 0.395, wall: w * 0.055)
        case .longTube:
            return GlassMouth.openSpec(width: w, height: h, rimHalf: w * 0.470, wall: w * 0.060)
        case .beaker:
            return GlassMouth.openSpec(width: w, height: h, rimHalf: w * 0.420, wall: w * 0.045)

        // Sealed at both ends: it is filled through the funnel on its side.
        case .spoutTube:
            return nil
        }
    }

    /// A long cylinder with a funnel opening out of one side. Liquid goes in
    /// through the funnel, not over the end, which makes the board read
    /// differently even though the rules are the same.
    static func spoutTubePath(width w: CGFloat, height h: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let midX = w / 2
        // The body only takes the middle of the box; the rest is the funnel's
        // to stick out into, or it reads as a nick in the wall rather than a
        // mouth you can pour through.
        let half = w * 0.21
        let capY = h - w * 0.21

        // The body: a sealed capsule, rounded at both ends.
        path.move(to: CGPoint(x: midX - half, y: half))
        path.addLine(to: CGPoint(x: midX - half, y: capY))
        path.addArc(center: CGPoint(x: midX, y: capY), radius: half,
                    startAngle: .pi, endAngle: 0, clockwise: true)
        path.addLine(to: CGPoint(x: midX + half, y: half))
        path.addArc(center: CGPoint(x: midX, y: half), radius: half,
                    startAngle: 0, endAngle: .pi, clockwise: true)
        path.closeSubpath()

        // The funnel, flaring out of the right-hand wall.
        let neckY = h * spoutCentreY
        let throat = h * 0.030
        let bell = h * 0.075
        let funnel = CGMutablePath()
        funnel.move(to: CGPoint(x: midX + half * 0.3, y: neckY - throat))
        funnel.addLine(to: CGPoint(x: midX + half * 0.3, y: neckY + throat))
        funnel.addLine(to: CGPoint(x: w * 0.985, y: neckY + bell))
        funnel.addLine(to: CGPoint(x: w * 0.985, y: neckY - bell))
        funnel.closeSubpath()

        return path.union(funnel)
    }

    /// A long cylinder with a rounded base and a lipped mouth. Used for the
    /// oversized slanted tube some boards are built around.
    static func longTubePath(width w: CGFloat, height h: CGFloat) -> CGPath {
        let m = mouthSpec(.longTube, width: w, height: h)!
        let path = CGMutablePath()
        let midX = w / 2
        let half = w * 0.42
        let flareY = m.rimY - h * 0.045

        path.move(to: CGPoint(x: midX - half, y: half))
        path.addLine(to: CGPoint(x: midX - half, y: flareY))
        path.addCurve(to: CGPoint(x: midX - m.collarHalf, y: m.rimY),
                      control1: CGPoint(x: midX - half, y: flareY + (m.rimY - flareY) * 0.55),
                      control2: CGPoint(x: midX - m.collarHalf, y: m.rimY - (m.rimY - flareY) * 0.30))
        GlassMouth.addBackRim(path, m, from: -1)
        path.addCurve(to: CGPoint(x: midX + half, y: flareY),
                      control1: CGPoint(x: midX + m.collarHalf, y: m.rimY - (m.rimY - flareY) * 0.30),
                      control2: CGPoint(x: midX + half, y: flareY + (m.rimY - flareY) * 0.55))
        path.addLine(to: CGPoint(x: midX + half, y: half))
        path.addArc(center: CGPoint(x: midX, y: half), radius: half,
                    startAngle: 0, endAngle: .pi, clockwise: true)
        path.closeSubpath()
        return path
    }

    /// Flared Highball Tumbler (لیوان شیپوری شربت‌خوری لوکس):
    /// Sleek minimalist glass with a stable narrow base that widens smoothly
    /// and gracefully upward to a wide, open crystal rim. 100% unique inverted profile.
    static func beakerPath(width w: CGFloat, height h: CGFloat) -> CGPath {
        let m = mouthSpec(.beaker, width: w, height: h)!
        let path = CGMutablePath()
        let midX = w / 2
        let baseH = w * 0.28   // stable narrow base
        let rimH  = m.collarHalf // wide open top rim (w * 0.42)
        let corner = w * 0.08

        // 1. Flat base with rounded corners
        path.move(to: CGPoint(x: midX - baseH + corner, y: 0))
        path.addLine(to: CGPoint(x: midX + baseH - corner, y: 0))
        path.addQuadCurve(to: CGPoint(x: midX + baseH, y: corner), control: CGPoint(x: midX + baseH, y: 0))

        // 2. Sleek straight diagonal wall flaring smoothly outward up to rim
        path.addLine(to: CGPoint(x: midX + rimH, y: m.rimY))

        // 3. Smooth back rim arc
        GlassMouth.addBackRim(path, m, from: 1)

        // 4. Sleek straight diagonal left wall down to base corner
        path.addLine(to: CGPoint(x: midX - baseH, y: corner))
        path.addQuadCurve(to: CGPoint(x: midX - baseH + corner, y: 0), control: CGPoint(x: midX - baseH, y: 0))
        path.closeSubpath()
        return path
    }


    /// Test tube: narrow parallel walls on a hemispherical base, open on top.
    static func testTubePath(width w: CGFloat, height h: CGFloat) -> CGPath {
        let m = mouthSpec(.testTube, width: w, height: h)!
        let path = CGMutablePath()
        let midX = w / 2
        let half = w * 0.34
        let bowlY = half          // the round base is a half-circle of that width
        let flareY = m.rimY - h * 0.055

        path.move(to: CGPoint(x: midX - half, y: bowlY))
        path.addLine(to: CGPoint(x: midX - half, y: flareY))
        path.addCurve(to: CGPoint(x: midX - m.collarHalf, y: m.rimY),
                      control1: CGPoint(x: midX - half, y: flareY + (m.rimY - flareY) * 0.55),
                      control2: CGPoint(x: midX - m.collarHalf, y: m.rimY - (m.rimY - flareY) * 0.30))
        GlassMouth.addBackRim(path, m, from: -1)
        path.addCurve(to: CGPoint(x: midX + half, y: flareY),
                      control1: CGPoint(x: midX + m.collarHalf, y: m.rimY - (m.rimY - flareY) * 0.30),
                      control2: CGPoint(x: midX + half, y: flareY + (m.rimY - flareY) * 0.55))
        path.addLine(to: CGPoint(x: midX + half, y: bowlY))
        path.addArc(center: CGPoint(x: midX, y: bowlY), radius: half,
                    startAngle: 0, endAngle: .pi, clockwise: true)
        path.closeSubpath()
        return path
    }

    /// Tavern Potion Jug:
    /// Stable narrow foot, bulging spherical pot belly, sharp shoulder curve, and short neck.
    static func jugPath(width w: CGFloat, height h: CGFloat) -> CGPath {
        let m = mouthSpec(.jug, width: w, height: h)!
        let path = CGMutablePath()
        let midX = w / 2
        let baseH = w * 0.30
        let bellyH = w * 0.48
        let neckH = w * 0.22
        let corner = w * 0.08
        let bellyY = h * 0.40
        let shoulderY = h * 0.70
        let neckY = h * 0.82

        // 1. Base bottom
        path.move(to: CGPoint(x: midX - baseH + corner, y: 0))
        path.addLine(to: CGPoint(x: midX + baseH - corner, y: 0))
        path.addQuadCurve(to: CGPoint(x: midX + baseH, y: corner), control: CGPoint(x: midX + baseH, y: 0))

        // 2. Swelling to spherical belly
        path.addCurve(to: CGPoint(x: midX + bellyH, y: bellyY),
                      control1: CGPoint(x: midX + baseH, y: corner + (bellyY - corner) * 0.40),
                      control2: CGPoint(x: midX + bellyH, y: bellyY - (bellyY - corner) * 0.35))

        // 3. Bulging belly curving inward to shoulder and neck
        path.addCurve(to: CGPoint(x: midX + neckH, y: neckY),
                      control1: CGPoint(x: midX + bellyH, y: shoulderY),
                      control2: CGPoint(x: midX + neckH * 1.3, y: shoulderY + (neckY - shoulderY) * 0.50))

        // 4. Short neck flare into rim
        path.addCurve(to: CGPoint(x: midX + m.collarHalf, y: m.rimY),
                      control1: CGPoint(x: midX + neckH, y: neckY + (m.rimY - neckY) * 0.40),
                      control2: CGPoint(x: midX + m.collarHalf, y: m.rimY - (m.rimY - neckY) * 0.20))

        GlassMouth.addBackRim(path, m, from: 1)

        path.addCurve(to: CGPoint(x: midX - neckH, y: neckY),
                      control1: CGPoint(x: midX - m.collarHalf, y: m.rimY - (m.rimY - neckY) * 0.20),
                      control2: CGPoint(x: midX - neckH, y: neckY + (m.rimY - neckY) * 0.40))

        path.addCurve(to: CGPoint(x: midX - bellyH, y: bellyY),
                      control1: CGPoint(x: midX - neckH * 1.3, y: shoulderY + (neckY - shoulderY) * 0.50),
                      control2: CGPoint(x: midX - bellyH, y: shoulderY))

        path.addCurve(to: CGPoint(x: midX - baseH, y: corner),
                      control1: CGPoint(x: midX - bellyH, y: bellyY - (bellyY - corner) * 0.35),
                      control2: CGPoint(x: midX - baseH, y: corner + (bellyY - corner) * 0.40))

        path.addQuadCurve(to: CGPoint(x: midX - baseH + corner, y: 0), control: CGPoint(x: midX - baseH, y: 0))
        path.closeSubpath()
        return path
    }

    /// Decanter: a broad shallow bulb drawn up into an elegant, crystal-clear neck.
    static func decanterPath(width w: CGFloat, height h: CGFloat) -> CGPath {
        let m = mouthSpec(.decanter, width: w, height: h)!
        let path = CGMutablePath()
        let midX = w / 2
        let bulb = w * 0.48
        let neck = m.neckHalf
        let bulbTopY = h * 0.44
        let neckBotY = decanterNeckFootY(height: h)
        let corner = w * 0.20
        let shoulder = GlassMouth.bandBottomY(m)

        path.move(to: CGPoint(x: midX - bulb, y: corner))
        path.addCurve(to: CGPoint(x: midX - neck, y: neckBotY),
                      control1: CGPoint(x: midX - bulb, y: bulbTopY * 0.88),
                      control2: CGPoint(x: midX - neck, y: bulbTopY))
        path.addLine(to: CGPoint(x: midX - neck, y: shoulder))

        GlassMouth.addHead(path, m, from: -1)

        path.addLine(to: CGPoint(x: midX + neck, y: neckBotY))
        path.addCurve(to: CGPoint(x: midX + bulb, y: corner),
                      control1: CGPoint(x: midX + neck, y: bulbTopY),
                      control2: CGPoint(x: midX + bulb, y: bulbTopY * 0.88))
        path.addQuadCurve(to: CGPoint(x: midX + bulb - corner, y: 0),
                          control: CGPoint(x: midX + bulb, y: 0))
        path.addLine(to: CGPoint(x: midX - bulb + corner, y: 0))
        path.addQuadCurve(to: CGPoint(x: midX - bulb, y: corner),
                          control: CGPoint(x: midX - bulb, y: 0))
        path.closeSubpath()
        return path
    }

    /// Classic European Bistro Carafe / Pitcher:
    /// Stable heavy glass base, graceful swelling teardrop belly, elegant slender waist/neck,
    /// and a softly flared trumpet mouth with smooth rounded rim (no cat ears or awkward sharp angles!).
    static func pitcherPath(width w: CGFloat, height h: CGFloat) -> CGPath {
        let m = mouthSpec(.pitcher, width: w, height: h)!
        let path = CGMutablePath()
        let midX = w / 2

        let baseH  = w * 0.38   // stable heavy glass base
        let bellyH = w * 0.46   // elegant swelling lower body
        let waistH = w * 0.24   // slender, graceful neck waist
        let mouthH = m.collarHalf // trumpet mouth matching rimHalf (w * 0.32)

        let corner = w * 0.08   // rounded base corner
        let bellyY = h * 0.28   // widest point of the lower belly
        let waistY = h * 0.70   // narrowest point of the neck

        // 1. Base bottom
        path.move(to: CGPoint(x: midX - baseH + corner, y: 0))
        path.addLine(to: CGPoint(x: midX + baseH - corner, y: 0))
        path.addQuadCurve(to: CGPoint(x: midX + baseH, y: corner), control: CGPoint(x: midX + baseH, y: 0))

        // 2. Right side: Base -> Swelling belly
        path.addCurve(to: CGPoint(x: midX + bellyH, y: bellyY),
                      control1: CGPoint(x: midX + baseH, y: corner + (bellyY - corner) * 0.42),
                      control2: CGPoint(x: midX + bellyH, y: bellyY - (bellyY - corner) * 0.35))

        // 3. Right side: Belly -> Slender waist (smooth S-curve inflection)
        path.addCurve(to: CGPoint(x: midX + waistH, y: waistY),
                      control1: CGPoint(x: midX + bellyH, y: bellyY + (waistY - bellyY) * 0.42),
                      control2: CGPoint(x: midX + waistH, y: waistY - (waistY - bellyY) * 0.40))

        // 4. Right side: Waist -> Flared trumpet mouth
        path.addCurve(to: CGPoint(x: midX + mouthH, y: m.rimY),
                      control1: CGPoint(x: midX + waistH, y: waistY + (m.rimY - waistY) * 0.45),
                      control2: CGPoint(x: midX + mouthH * 0.94, y: m.rimY - (m.rimY - waistY) * 0.15))

        // 5. Back rim arc (smooth elliptical opening)
        GlassMouth.addBackRim(path, m, from: 1)

        // 6. Left side: Flared mouth -> Slender waist
        path.addCurve(to: CGPoint(x: midX - waistH, y: waistY),
                      control1: CGPoint(x: midX - mouthH * 0.94, y: m.rimY - (m.rimY - waistY) * 0.15),
                      control2: CGPoint(x: midX - waistH, y: waistY + (m.rimY - waistY) * 0.45))

        // 7. Left side: Slender waist -> Belly
        path.addCurve(to: CGPoint(x: midX - bellyH, y: bellyY),
                      control1: CGPoint(x: midX - waistH, y: waistY - (waistY - bellyY) * 0.40),
                      control2: CGPoint(x: midX - bellyH, y: bellyY + (waistY - bellyY) * 0.42))

        // 8. Left side: Belly -> Base
        path.addCurve(to: CGPoint(x: midX - baseH, y: corner),
                      control1: CGPoint(x: midX - bellyH, y: bellyY - (bellyY - corner) * 0.35),
                      control2: CGPoint(x: midX - baseH, y: corner + (bellyY - corner) * 0.42))

        // 9. Bottom-left corner
        path.addQuadCurve(to: CGPoint(x: midX - baseH + corner, y: 0), control: CGPoint(x: midX - baseH, y: 0))
        path.closeSubpath()
        return path
    }

    /// Luxury Crystal Wine Goblet (جام بلورین پایه‌دار لوکس):
    /// Slender crystal stem rising from a thin, beveled circular foot plate,
    /// opening into an elegant tulip wine bowl. 100% authentic glass optics.
    static func gobletPath(width w: CGFloat, height h: CGFloat) -> CGPath {
        let m = mouthSpec(.goblet, width: w, height: h)!
        let path = CGMutablePath()
        let midX = w / 2
        let baseH: CGFloat = w * 0.43
        let plateH: CGFloat = max(2.5, h * 0.014)
        let stemH: CGFloat = max(3.0, w * 0.034)
        let bowlH: CGFloat = w * 0.47
        let stemBaseY: CGFloat = h * 0.052
        let stemTopY: CGFloat  = h * 0.285
        let bowlMidY: CGFloat  = h * 0.53

        // 1. Crystal foot plate bottom
        path.move(to: CGPoint(x: midX - baseH + 3, y: 0))
        path.addLine(to: CGPoint(x: midX + baseH - 3, y: 0))
        path.addQuadCurve(to: CGPoint(x: midX + baseH, y: plateH), control: CGPoint(x: midX + baseH, y: 0))

        // 2. Beveled slope from foot plate edge up to stem base
        path.addCurve(to: CGPoint(x: midX + stemH, y: stemBaseY),
                      control1: CGPoint(x: midX + baseH * 0.70, y: plateH * 1.2),
                      control2: CGPoint(x: midX + stemH * 2.2, y: stemBaseY * 0.85))

        // 3. Slender straight crystal stem
        path.addLine(to: CGPoint(x: midX + stemH, y: stemTopY))

        // 4. Broad round wine bowl, traced after the supplied reference.
        path.addCurve(to: CGPoint(x: midX + bowlH, y: bowlMidY),
                      control1: CGPoint(x: midX + stemH, y: stemTopY + (bowlMidY - stemTopY) * 0.18),
                      control2: CGPoint(x: midX + bowlH, y: stemTopY + (bowlMidY - stemTopY) * 0.62))

        // 5. Bowl wall up to rim
        path.addCurve(to: CGPoint(x: midX + m.collarHalf, y: m.rimY),
                      control1: CGPoint(x: midX + bowlH, y: bowlMidY + (m.rimY - bowlMidY) * 0.57),
                      control2: CGPoint(x: midX + m.collarHalf, y: m.rimY - (m.rimY - bowlMidY) * 0.08))

        GlassMouth.addBackRim(path, m, from: 1)

        // 6. Left bowl wall down
        path.addCurve(to: CGPoint(x: midX - bowlH, y: bowlMidY),
                      control1: CGPoint(x: midX - m.collarHalf, y: m.rimY - (m.rimY - bowlMidY) * 0.15),
                      control2: CGPoint(x: midX - bowlH, y: bowlMidY + (m.rimY - bowlMidY) * 0.55))
        path.addCurve(to: CGPoint(x: midX - stemH, y: stemTopY),
                      control1: CGPoint(x: midX - bowlH, y: stemTopY + (bowlMidY - stemTopY) * 0.70),
                      control2: CGPoint(x: midX - stemH, y: stemTopY + (bowlMidY - stemTopY) * 0.30))

        // 7. Left stem down to foot
        path.addLine(to: CGPoint(x: midX - stemH, y: stemBaseY))

        // 8. Left beveled slope down to foot plate
        path.addCurve(to: CGPoint(x: midX - baseH, y: plateH),
                      control1: CGPoint(x: midX - stemH * 2.2, y: stemBaseY * 0.85),
                      control2: CGPoint(x: midX - baseH * 0.70, y: plateH * 1.2))
        path.addQuadCurve(to: CGPoint(x: midX - baseH + 3, y: 0), control: CGPoint(x: midX - baseH, y: 0))
        path.closeSubpath()
        return path
    }

    /// Authentic Erlenmeyer Lab Flask:
    /// Broad flat base with sharp conical diagonal walls sloping inward directly
    /// to a slender vertical neck with a clean open crystal rim.
    static func flaskPath(width w: CGFloat, height h: CGFloat) -> CGPath {
        let m = mouthSpec(.flask, width: w, height: h)!
        let path = CGMutablePath()
        let midX = w / 2
        let bodyH = w * 0.47
        let neckH = m.neckHalf
        let corner = w * 0.08
        let neckBotY = flaskNeckFootY(height: h)
        let shoulder = GlassMouth.bandBottomY(m)

        // Flat base
        path.move(to: CGPoint(x: midX - bodyH + corner, y: 0))
        path.addLine(to: CGPoint(x: midX + bodyH - corner, y: 0))
        path.addQuadCurve(to: CGPoint(x: midX + bodyH, y: corner), control: CGPoint(x: midX + bodyH, y: 0))

        // Straight diagonal conical wall up to neck base
        path.addLine(to: CGPoint(x: midX + neckH, y: neckBotY))
        path.addLine(to: CGPoint(x: midX + neckH, y: shoulder))

        // Classic blown glass head!
        GlassMouth.addHead(path, m, from: 1)

        // Straight neck wall down
        path.addLine(to: CGPoint(x: midX - neckH, y: neckBotY))
        path.addLine(to: CGPoint(x: midX - bodyH, y: corner))
        path.addQuadCurve(to: CGPoint(x: midX - bodyH + corner, y: 0), control: CGPoint(x: midX - bodyH, y: 0))
        path.closeSubpath()
        return path
    }

    /// Goblet liquid interior: strictly the bowl above the stem, since the stem
    /// and the foot are solid glass.
    static func gobletBowlPath(width w: CGFloat, height h: CGFloat, inset: CGFloat) -> CGPath {
        let m = mouthSpec(.goblet, width: w, height: h)!
        let path = CGMutablePath()
        let midX = w / 2
        let bowlH = max(4.0, w * 0.44 - inset)
        let stemTopY = h * 0.30 + inset
        let bowlMidY = h * 0.58
        let rimHalf = max(4.0, m.collarHalf - inset)
        let rimY = m.rimY - inset

        path.move(to: CGPoint(x: midX, y: stemTopY))
        path.addCurve(to: CGPoint(x: midX + bowlH, y: bowlMidY),
                      control1: CGPoint(x: midX + (bowlH * 0.35), y: stemTopY + (bowlMidY - stemTopY) * 0.32),
                      control2: CGPoint(x: midX + bowlH, y: stemTopY + (bowlMidY - stemTopY) * 0.70))
        path.addCurve(to: CGPoint(x: midX + rimHalf, y: rimY),
                      control1: CGPoint(x: midX + bowlH, y: bowlMidY + (rimY - bowlMidY) * 0.55),
                      control2: CGPoint(x: midX + rimHalf, y: rimY - (rimY - bowlMidY) * 0.15))
        path.addLine(to: CGPoint(x: midX - rimHalf, y: rimY))
        path.addCurve(to: CGPoint(x: midX - bowlH, y: bowlMidY),
                      control1: CGPoint(x: midX - rimHalf, y: rimY - (rimY - bowlMidY) * 0.15),
                      control2: CGPoint(x: midX - bowlH, y: bowlMidY + (rimY - bowlMidY) * 0.55))
        path.addCurve(to: CGPoint(x: midX, y: stemTopY),
                      control1: CGPoint(x: midX - bowlH, y: stemTopY + (bowlMidY - stemTopY) * 0.70),
                      control2: CGPoint(x: midX - (bowlH * 0.35), y: stemTopY + (bowlMidY - stemTopY) * 0.32))
        path.closeSubpath()
        return path
    }

    /// Half-width of the mouth opening for any glassware silhouette.
    static func mouthHalfWidth(_ silhouette: Silhouette, width w: CGFloat) -> CGFloat {
        // Every spec's widths are shares of the width, so the height passed in
        // only moves the rim up and down and cannot change the answer.
        mouthSpec(silhouette, width: w, height: w * 2)?.boreHalf ?? w * 0.30
    }

    /// The vertical span liquid is allowed to occupy: from a small inset above
    /// the base up to the underside of the mouth, so a full bottle looks
    /// "بطری لب به لب پر" (filled to the brim) without swallowing its own rim.
    static func liquidRange(_ silhouette: Silhouette,
                            width w: CGFloat, height h: CGFloat) -> (bottom: CGFloat, top: CGFloat) {
        let inset = w * Theme.wallInset
        let bottom: CGFloat
        switch silhouette {
        case .goblet:
            // Stem and foot are solid glass: liquid stays inside the bowl.
            bottom = h * 0.28 + inset
        case .testTube, .longTube, .spoutTube, .vessel:
            bottom = inset * 0.5
        default:
            bottom = inset
        }

        guard let m = mouthSpec(silhouette, width: w, height: h) else {
            return (bottom: bottom, top: h * Theme.fillTop)
        }
        // Collared glass fills to just under its collar; open glass fills to
        // the near edge of the rim, where its surface is actually visible.
        // The vial stops lower still, under both pieces of its neck, so its
        // mouth stays clear glass instead of filling with colour.
        let top: CGFloat
        if m.isTwoPiece {
            top = GlassMouth.bandBottomY(m)
        } else {
            top = m.isCollared ? m.collarBottomY : m.rimY - inset * 0.5
        }
        return (bottom: bottom, top: min(top, h * Theme.fillTop))
    }

    /// The region liquid may fill: the silhouette pulled in by the wall
    /// thickness, and cut off at the correct fill-top for each shape.
    static func liquidMaskPath(_ silhouette: Silhouette,
                               width w: CGFloat, height h: CGFloat) -> CGPath {
        let inset = w * Theme.wallInset
        switch silhouette {
        case .goblet:
            return gobletBowlPath(width: w, height: h, inset: inset)
        default:
            let full = path(silhouette, width: w, height: h)
            var transform = CGAffineTransform(translationX: inset, y: inset)
                .scaledBy(x: (w - inset * 2) / w, y: (h - inset * 2) / h)
            return full.copy(using: &transform) ?? full
        }
    }

    // MARK: - Textures

    private struct Key: Hashable {
        let width: Int
        let height: Int
        let kind: Int
        let shape: String
    }

    private static var cache: [Key: SKTexture] = [:]
    private static var liquidMaterialCache: [String: SKTexture] = [:]

    enum Kind: Int {
        case mask = 0
        case glass = 1
        case overlay = 2
        case frost = 3
    }

    static func texture(_ kind: Kind, silhouette: Silhouette,
                        width: CGFloat, height: CGFloat) -> SKTexture {
        let key = Key(width: Int(width.rounded()), height: Int(height.rounded()),
                      kind: kind.rawValue, shape: silhouette.cacheName)
        if let cached = cache[key] { return cached }

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height))
        let image = renderer.image { context in
            let cg = context.cgContext
            cg.translateBy(x: 0, y: height)
            cg.scaleBy(x: 1, y: -1)

            switch kind {
            case .mask:
                cg.addPath(liquidMaskPath(silhouette, width: width, height: height))
                cg.setFillColor(UIColor.white.cgColor)
                cg.fillPath()
            case .glass:
                drawGlass(in: cg, silhouette: silhouette, width: width, height: height)
            case .overlay:
                drawOverlay(in: cg, silhouette: silhouette, width: width, height: height)
            case .frost:
                drawFrost(in: cg, silhouette: silhouette, width: width, height: height)
            }
        }

        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        cache[key] = texture
        return texture
    }

    /// Cylindrical potion material, rendered once and then cropped to the exact
    /// liquid polygon by BottleNode.  A flat fill makes every band look like a
    /// coloured rectangle; this gives it a dark far wall, luminous centre and
    /// near-edge shadow like the liquid in a rounded glass bottle.
    static func liquidMaterialTexture(_ soda: SodaColor, width w: CGFloat, height h: CGFloat) -> SKTexture {
        let key = "\(soda.rawValue)-\(Int(w.rounded()))-\(Int(h.rounded()))"
        if let cached = liquidMaterialCache[key] { return cached }

        let c = soda.tint
        func tone(_ multiplier: CGFloat, alpha: CGFloat = 1) -> UIColor {
            if soda == .cream {
                // Silky porcelain coconut milk: subtle warm shading, always dense and opaque white
                let baseTone = min(1.0, 0.94 * multiplier)
                return UIColor(red: baseTone, green: baseTone * 0.97, blue: baseTone * 0.95, alpha: alpha)
            }
            let average = (c.r + c.g + c.b) / 3
            let vividR = max(0, c.r + (c.r - average) * 0.30)
            let vividG = max(0, c.g + (c.g - average) * 0.30)
            let vividB = max(0, c.b + (c.b - average) * 0.30)
            return UIColor(red: min(1, max(0, vividR * multiplier)),
                           green: min(1, max(0, vividG * multiplier)),
                           blue: min(1, max(0, vividB * multiplier)), alpha: alpha)
        }
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h))
        let image = renderer.image { context in
            let cg = context.cgContext

            // Liquid in a bottle is a coloured cylinder shaded across its width:
            // a softened edge where the glass curves away, a highlight band a
            // third of the way in, body colour through the centre, and a gentle
            // shadow on the near side.
            //
            // The highlight used to run to 1.24 and the body to 1.04, which was
            // tuned against a palette of pure-gamut neons: those clipped and
            // stayed saturated however hard they were brightened. Colours with
            // room above them do not — they just go pale, and the whole board
            // washed out to pastel. The body now sits at the true tint and the
            // highlight only lifts it, so what the palette says is what the
            // bottle shows.
            //
            // The stops are also pulled in tight. Shading that ramps across the
            // whole width leaves no part of the band actually showing the
            // colour; the eye averages the ramp instead and reads every flavour
            // as a paler version of itself. Here the highlight is a narrow
            // strip and the body runs flat from a fifth to three quarters of
            // the way across, which is what makes a band read as its colour.
            let across = [tone(0.74).cgColor, tone(1.12).cgColor, tone(1.00).cgColor,
                          tone(0.97).cgColor, tone(0.72).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: across,
                                         locations: [0, 0.14, 0.22, 0.76, 1]) {
                cg.drawLinearGradient(gradient,
                                      start: CGPoint(x: 0, y: h * 0.5),
                                      end: CGPoint(x: w, y: h * 0.5),
                                      options: [.drawsBeforeStartLocation,
                                                .drawsAfterEndLocation])
            }

            // Depth on top of that: light enters top surface, subtle bottom depth without muddying.
            let down = [UIColor(white: 1, alpha: 0.06).cgColor,
                        UIColor(white: 1, alpha: 0.0).cgColor,
                        UIColor(white: 0, alpha: 0.10).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: down, locations: [0, 0.35, 1]) {
                cg.drawLinearGradient(gradient,
                                      start: CGPoint(x: w * 0.5, y: h),
                                      end: CGPoint(x: w * 0.5, y: 0),
                                      options: [])
            }
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        liquidMaterialCache[key] = texture
        return texture
    }

    /// Neutral dark obsidian / slate material texture for mystery layers.
    /// Eliminates all color bleeding from underlying soda layers, ensuring a sleek, uniform,
    /// high-contrast mystery block across all bottles and all chapters.
    static func mysteryMaterialTexture(width w: CGFloat, height h: CGFloat) -> SKTexture {
        let key = "mystery-\(Int(w.rounded()))-\(Int(h.rounded()))"
        if let cached = liquidMaterialCache[key] { return cached }

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h))
        let image = renderer.image { ctx in
            let cg = ctx.cgContext

            // Deep, rich obsidian slate base
            let baseColor = UIColor(red: 0.12, green: 0.15, blue: 0.20, alpha: 0.98)
            cg.setFillColor(baseColor.cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: w, height: h))

            // Subtle cylindrical lighting gradient (far wall depth + soft specular center)
            let colors = [
                UIColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 0.95).cgColor,
                UIColor(red: 0.16, green: 0.20, blue: 0.26, alpha: 0.98).cgColor,
                UIColor(red: 0.10, green: 0.12, blue: 0.16, alpha: 0.95).cgColor
            ] as CFArray

            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.45, 1.0]) {
                cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: w, y: 0), options: [])
            }

            // Delicate top rim highlight
            cg.setFillColor(UIColor(white: 1.0, alpha: 0.15).cgColor)
            cg.fill(CGRect(x: 0, y: h - 1.5, width: w, height: 1.5))
        }

        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        liquidMaterialCache[key] = texture
        return texture
    }

    private static func drawGlass(in cg: CGContext, silhouette: Silhouette,
                                  width w: CGFloat, height h: CGFloat) {
        let shape = path(silhouette, width: w, height: h)
        cg.saveGState()
        cg.addPath(shape)
        cg.clip()
        // Classic glass is neutral enough to keep the colour of the liquid
        // lively; it is not filled with a dark blue pane.
        let glassGradient: CFArray
        if case .goblet = silhouette {
            glassGradient = [UIColor(white: 1.0, alpha: 0.22).cgColor,
                             UIColor(white: 1.0, alpha: 0.035).cgColor,
                             UIColor(white: 0.78, alpha: 0.18).cgColor] as CFArray
        } else {
            glassGradient = [UIColor(red: 0.36, green: 0.76, blue: 1.0, alpha: 0.14).cgColor,
                             UIColor(white: 1.0, alpha: 0.035).cgColor,
                             UIColor(red: 0.24, green: 0.66, blue: 1.0, alpha: 0.16).cgColor] as CFArray
        }
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                              colors: glassGradient, locations: [0, 0.48, 1]) {
            cg.drawLinearGradient(g, start: CGPoint(x: 0, y: 0),
                                  end: CGPoint(x: w, y: 0), options: [])
        }

        // A transparent stem over a midnight scene exposes the background as a
        // distracting black vertical stripe.  Give the classic goblet a pale
        // crystal core so the stem remains visibly glass, not an empty hole.
        if case .goblet = silhouette {
            let stemWidth = max(1.4, w * 0.030)
            let stemRect = CGRect(x: w * 0.5 - stemWidth * 0.5,
                                  y: h * 0.045,
                                  width: stemWidth,
                                  height: h * 0.255)
            cg.addPath(UIBezierPath(roundedRect: stemRect,
                                    cornerRadius: stemWidth * 0.5).cgPath)
            cg.setFillColor(UIColor(red: 0.72, green: 0.93, blue: 1.0, alpha: 0.58).cgColor)
            cg.fillPath()
        }
        cg.restoreGState()
    }

    private static func drawOverlay(in cg: CGContext, silhouette: Silhouette,
                                    width w: CGFloat, height h: CGFloat) {
        let shape = path(silhouette, width: w, height: h)
        let mouth = mouthSpec(silhouette, width: w, height: h)

        let isCrystalGoblet: Bool = {
            if case .goblet = silhouette { return true }
            return false
        }()

        // A neutral white contour makes the Classic wine glass look like real
        // crystal rather than a blue game icon.
        // A decisive outer wall is vital at game scale.  The former hairline
        // vanished against the navy board and left the bottle looking like a
        // plastic silhouette.  This is blue glass, not a neon glow: a rich
        // cyan edge with a brighter inner wall below supplies thickness.
        cg.addPath(shape)
        cg.setStrokeColor((isCrystalGoblet ? UIColor(white: 1, alpha: 0.78) : UIColor(red: 0.04, green: 0.68, blue: 0.98, alpha: 0.98)).cgColor)
        cg.setLineWidth(max(1.25, w * 0.040))
        cg.strokePath()

        // 2. Inner wall: this second contour is the visible thickness of the
        // glass, not a glow effect.
        let innerShape = liquidMaskPath(silhouette, width: w, height: h)
        cg.addPath(innerShape)
        cg.setStrokeColor((isCrystalGoblet ? UIColor(white: 1, alpha: 0.40) : UIColor(red: 0.66, green: 0.91, blue: 1.0, alpha: 0.58)).cgColor)
        cg.setLineWidth(max(0.8, w * 0.018))
        cg.strokePath()

        // The vial's head is clear glass. Redrawing its outline in white over
        // the blue contour is what lets the eye pick out the lip, the groove
        // and the ring under it; in the board's cyan they merged into one
        // glowing blob.
        if let mouth, mouth.isTwoPiece {
            let foot = neckFootY(silhouette, width: w, height: h)

            // Clear glass at the lip, fading into the board's blue by the time
            // it reaches the shoulder. Stopping the white dead at the bottom
            // ring is what made the mouth look bolted onto a different bottle.
            cg.saveGState()
            cg.addPath(GlassMouth.headOutline(mouth, downTo: foot))
            cg.setLineWidth(max(1.25, w * 0.040))
            cg.setLineJoin(.round)
            cg.replacePathWithStrokedPath()
            cg.clip()
            let neckEdge = [UIColor(white: 1, alpha: 0.94).cgColor,
                            UIColor(white: 1, alpha: 0.88).cgColor,
                            UIColor(red: 0.04, green: 0.68, blue: 0.98, alpha: 0.98).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: neckEdge, locations: [0, 0.55, 1]) {
                cg.drawLinearGradient(gradient,
                                      start: CGPoint(x: 0, y: mouth.rimY),
                                      end: CGPoint(x: 0, y: foot), options: [])
            }
            cg.restoreGState()

            // And the inside surface of the same glass, a wall's thickness in.
            // Two lines with daylight between them is the whole reason a mouth
            // reads as thick; one line is a drawing of a mouth.
            cg.addPath(GlassMouth.headOutline(mouth.insetBy(w * Theme.wallInset),
                                              downTo: foot))
            cg.setStrokeColor(UIColor(white: 1, alpha: 0.42).cgColor)
            cg.setLineWidth(max(0.8, w * 0.018))
            cg.setLineJoin(.round)
            cg.strokePath()
            cg.setLineJoin(.miter)
        }

        // Clip 3D surface reflections strictly inside the glass volume
        cg.saveGState()
        cg.addPath(shape)
        cg.clip()

        // One external reflection supplies depth.  No reflection is painted
        // over individual liquid layers — that was the unwanted vertical mark.
        cg.saveGState()
        cg.setBlendMode(.screen)

        // Tall softbox reflection on the near-left face.
        let streakRect = CGRect(x: w * 0.16, y: h * 0.22,
                                width: max(1.4, w * 0.035), height: h * 0.44)
        let streakPath = UIBezierPath(roundedRect: streakRect, cornerRadius: streakRect.width / 2)
        cg.addPath(streakPath.cgPath)
        cg.setFillColor(UIColor(white: 1.0, alpha: 0.48).cgColor)
        cg.fillPath()

        // Pin glint alongside it, as on a real rounded bottle.
        let pinRect = CGRect(x: w * 0.25, y: h * 0.37,
                             width: max(0.8, w * 0.012), height: h * 0.24)
        cg.addPath(UIBezierPath(roundedRect: pinRect, cornerRadius: pinRect.width / 2).cgPath)
        cg.setFillColor(UIColor(white: 1.0, alpha: 0.76).cgColor)
        cg.fillPath()
        cg.restoreGState()

        // 5. Base reflection: foot plate disc for goblet, caustic pool for flat-bottomed bottles
        if case .goblet = silhouette {
            let midX = w / 2
            let baseH = w * 0.38
            let footRect = CGRect(x: midX - baseH * 0.95, y: 1.2, width: baseH * 1.90, height: max(3.5, h * 0.024))
            cg.addEllipse(in: footRect)
            cg.setStrokeColor(UIColor(white: 1.0, alpha: 0.42).cgColor)
            cg.setLineWidth(1.2)
            cg.strokePath()
        } else {
            let baseGlow = [UIColor(red: 0.12, green: 0.78, blue: 1.0, alpha: 0.52).cgColor,
                            UIColor(red: 0.42, green: 0.88, blue: 1.0, alpha: 0.20).cgColor,
                            UIColor(white: 1.0, alpha: 0.00).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                  colors: baseGlow, locations: [0, 0.5, 1]) {
                cg.drawLinearGradient(g, start: CGPoint(x: w / 2, y: 0),
                                      end: CGPoint(x: w / 2, y: h * 0.15), options: [])
            }
        }

        cg.restoreGState()

        // 6. Translucent Polished Crystal Glass Lip Rim
        if let mouth { drawMouth(in: cg, mouth, width: w) }
    }

    /// Frozen Bottle Frost Overlay: Translucent crystalline ice sheet, frost cracks,
    /// and ice crystal facets that preserve full visibility of the colored soda underneath.
    static func drawFrost(in cg: CGContext, silhouette: Silhouette,
                          width w: CGFloat, height h: CGFloat) {
        let shape = path(silhouette, width: w, height: h)
        cg.saveGState()
        cg.addPath(shape)
        cg.clip()

        // ── 1. Heavy opaque ice base gradient ──────────────────────────
        let iceColors = [
            UIColor(red: 0.85, green: 0.93, blue: 1.0, alpha: 0.72).cgColor,
            UIColor(red: 0.72, green: 0.88, blue: 0.98, alpha: 0.55).cgColor,
            UIColor(red: 0.82, green: 0.92, blue: 1.0, alpha: 0.68).cgColor,
            UIColor(red: 0.66, green: 0.82, blue: 0.94, alpha: 0.62).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                 colors: iceColors, locations: [0, 0.3, 0.65, 1]) {
            cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0),
                                  end: CGPoint(x: w * 0.3, y: h), options: [])
        }

        // Second gradient pass for depth
        let iceColors2 = [
            UIColor(red: 0.75, green: 0.90, blue: 1.0, alpha: 0.38).cgColor,
            UIColor(red: 0.90, green: 0.96, blue: 1.0, alpha: 0.52).cgColor,
            UIColor(red: 0.68, green: 0.85, blue: 0.96, alpha: 0.42).cgColor
        ] as CFArray
        if let grad2 = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                  colors: iceColors2, locations: [0, 0.5, 1]) {
            cg.drawLinearGradient(grad2, start: CGPoint(x: w, y: h * 0.2),
                                  end: CGPoint(x: 0, y: h * 0.8), options: [])
        }

        // ── 2. Dense frosted ice patches (irregular oval blobs) ────────
        let patchSeeds: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0.20, 0.15, 0.22, 0.14), (0.65, 0.12, 0.18, 0.10),
            (0.35, 0.28, 0.20, 0.16), (0.72, 0.25, 0.16, 0.12),
            (0.18, 0.40, 0.24, 0.15), (0.55, 0.38, 0.19, 0.13),
            (0.78, 0.42, 0.17, 0.14), (0.30, 0.52, 0.21, 0.12),
            (0.62, 0.55, 0.18, 0.16), (0.22, 0.65, 0.20, 0.13),
            (0.50, 0.68, 0.22, 0.15), (0.75, 0.62, 0.16, 0.11),
            (0.40, 0.78, 0.19, 0.14), (0.60, 0.82, 0.17, 0.12),
            (0.25, 0.85, 0.21, 0.13), (0.70, 0.75, 0.18, 0.15),
            (0.45, 0.20, 0.15, 0.11), (0.15, 0.55, 0.16, 0.10),
            (0.80, 0.35, 0.14, 0.09), (0.38, 0.45, 0.17, 0.12),
            (0.55, 0.92, 0.20, 0.11), (0.30, 0.08, 0.15, 0.10)
        ]
        for (px, py, pw, ph) in patchSeeds {
            let rect = CGRect(x: w * px - w * pw * 0.5,
                              y: h * py - h * ph * 0.5,
                              width: w * pw, height: h * ph)
            cg.addEllipse(in: rect)
        }
        cg.setFillColor(UIColor(red: 0.92, green: 0.97, blue: 1.0, alpha: 0.45).cgColor)
        cg.fillPath()

        // ── 3. Heavy frost crack network ───────────────────────────────
        cg.setLineCap(.round)
        cg.setLineJoin(.round)

        let crackPath = CGMutablePath()
        let midX = w * 0.5

        // Main vertical crack 1 (left side)
        crackPath.move(to: CGPoint(x: midX - w * 0.25, y: h * 0.08))
        crackPath.addLine(to: CGPoint(x: midX - w * 0.15, y: h * 0.18))
        crackPath.addLine(to: CGPoint(x: midX - w * 0.22, y: h * 0.30))
        crackPath.addLine(to: CGPoint(x: midX - w * 0.10, y: h * 0.42))
        crackPath.addLine(to: CGPoint(x: midX - w * 0.18, y: h * 0.56))
        crackPath.addLine(to: CGPoint(x: midX - w * 0.08, y: h * 0.68))
        crackPath.addLine(to: CGPoint(x: midX - w * 0.14, y: h * 0.82))

        // Main vertical crack 2 (right side)
        crackPath.move(to: CGPoint(x: midX + w * 0.20, y: h * 0.12))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.12, y: h * 0.24))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.18, y: h * 0.38))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.08, y: h * 0.50))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.15, y: h * 0.64))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.22, y: h * 0.76))

        // Center crack
        crackPath.move(to: CGPoint(x: midX - w * 0.05, y: h * 0.20))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.02, y: h * 0.35))
        crackPath.addLine(to: CGPoint(x: midX - w * 0.03, y: h * 0.52))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.05, y: h * 0.70))

        // Side splinters (left branches)
        crackPath.move(to: CGPoint(x: midX - w * 0.15, y: h * 0.18))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.05, y: h * 0.22))

        crackPath.move(to: CGPoint(x: midX - w * 0.10, y: h * 0.42))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.12, y: h * 0.46))

        crackPath.move(to: CGPoint(x: midX - w * 0.08, y: h * 0.68))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.10, y: h * 0.72))

        // Side splinters (right branches)
        crackPath.move(to: CGPoint(x: midX + w * 0.12, y: h * 0.24))
        crackPath.addLine(to: CGPoint(x: midX - w * 0.06, y: h * 0.28))

        crackPath.move(to: CGPoint(x: midX + w * 0.08, y: h * 0.50))
        crackPath.addLine(to: CGPoint(x: midX - w * 0.08, y: h * 0.54))

        crackPath.move(to: CGPoint(x: midX + w * 0.15, y: h * 0.64))
        crackPath.addLine(to: CGPoint(x: midX - w * 0.02, y: h * 0.60))

        // Horizontal stress fractures
        crackPath.move(to: CGPoint(x: midX - w * 0.30, y: h * 0.35))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.28, y: h * 0.33))

        crackPath.move(to: CGPoint(x: midX - w * 0.25, y: h * 0.60))
        crackPath.addLine(to: CGPoint(x: midX + w * 0.30, y: h * 0.58))

        // Draw glow behind cracks
        cg.addPath(crackPath)
        cg.setStrokeColor(UIColor(red: 0.80, green: 0.92, blue: 1.0, alpha: 0.50).cgColor)
        cg.setLineWidth(4.5)
        cg.strokePath()

        // Draw main cracks
        cg.addPath(crackPath)
        cg.setStrokeColor(UIColor(red: 0.95, green: 0.98, blue: 1.0, alpha: 0.92).cgColor)
        cg.setLineWidth(2.8)
        cg.strokePath()

        // ── 4. Dense frozen rim (thick icy border) ─────────────────────
        cg.addPath(shape)
        cg.setStrokeColor(UIColor(red: 0.82, green: 0.94, blue: 1.0, alpha: 0.80).cgColor)
        cg.setLineWidth(5.0)
        cg.strokePath()

        // Inner rim glow
        cg.addPath(shape)
        cg.setStrokeColor(UIColor(red: 0.92, green: 0.97, blue: 1.0, alpha: 0.45).cgColor)
        cg.setLineWidth(8.0)
        cg.strokePath()

        // ── 5. Ice crystal clusters (8-pointed star snowflakes) ────────
        func drawCrystal(at pt: CGPoint, size: CGFloat) {
            let cp = CGMutablePath()
            let arm = size * 0.5
            // 8 arms: 0°, 45°, 90°, 135°, 180°, 225°, 270°, 315°
            for i in 0..<8 {
                let angle = CGFloat(i) * .pi / 4.0
                let dx = cos(angle) * arm
                let dy = sin(angle) * arm
                cp.move(to: pt)
                cp.addLine(to: CGPoint(x: pt.x + dx, y: pt.y + dy))
                // Small side branches on each arm
                let branchLen = arm * 0.35
                let mid = CGPoint(x: pt.x + dx * 0.6, y: pt.y + dy * 0.6)
                let perpAngle = angle + .pi / 2
                cp.move(to: mid)
                cp.addLine(to: CGPoint(x: mid.x + cos(perpAngle) * branchLen,
                                       y: mid.y + sin(perpAngle) * branchLen))
                cp.move(to: mid)
                cp.addLine(to: CGPoint(x: mid.x - cos(perpAngle) * branchLen,
                                       y: mid.y - sin(perpAngle) * branchLen))
            }
            // Glow
            cg.addPath(cp)
            cg.setStrokeColor(UIColor(red: 0.85, green: 0.95, blue: 1.0, alpha: 0.55).cgColor)
            cg.setLineWidth(2.8)
            cg.strokePath()
            // Core
            cg.addPath(cp)
            cg.setStrokeColor(UIColor(white: 1.0, alpha: 0.95).cgColor)
            cg.setLineWidth(1.4)
            cg.strokePath()
            // Center dot
            cg.addEllipse(in: CGRect(x: pt.x - 1.5, y: pt.y - 1.5, width: 3, height: 3))
            cg.setFillColor(UIColor(white: 1.0, alpha: 0.95).cgColor)
            cg.fillPath()
        }

        drawCrystal(at: CGPoint(x: midX - w * 0.20, y: h * 0.22), size: 12.0)
        drawCrystal(at: CGPoint(x: midX + w * 0.16, y: h * 0.18), size: 9.0)
        drawCrystal(at: CGPoint(x: midX - w * 0.12, y: h * 0.48), size: 13.0)
        drawCrystal(at: CGPoint(x: midX + w * 0.18, y: h * 0.55), size: 10.0)
        drawCrystal(at: CGPoint(x: midX - w * 0.05, y: h * 0.72), size: 11.0)
        drawCrystal(at: CGPoint(x: midX + w * 0.10, y: h * 0.82), size: 8.0)
        drawCrystal(at: CGPoint(x: midX + w * 0.22, y: h * 0.40), size: 10.0)
        drawCrystal(at: CGPoint(x: midX - w * 0.22, y: h * 0.65), size: 9.0)

        // ── 6. Frost particle dots (frozen water droplets) ─────────────
        let dotSeeds: [(CGFloat, CGFloat, CGFloat)] = [
            (0.15, 0.10, 2.0), (0.70, 0.08, 1.8), (0.40, 0.16, 2.2),
            (0.82, 0.20, 1.6), (0.25, 0.32, 2.0), (0.58, 0.30, 1.5),
            (0.12, 0.46, 2.3), (0.78, 0.48, 1.7), (0.45, 0.42, 2.0),
            (0.33, 0.58, 1.8), (0.68, 0.60, 2.1), (0.20, 0.72, 1.6),
            (0.55, 0.75, 2.0), (0.80, 0.70, 1.9), (0.38, 0.85, 2.2),
            (0.62, 0.88, 1.7), (0.28, 0.92, 2.0), (0.72, 0.90, 1.5),
            (0.50, 0.06, 1.8), (0.10, 0.25, 2.0), (0.85, 0.55, 1.6),
            (0.42, 0.65, 2.1), (0.18, 0.80, 1.9), (0.75, 0.85, 2.0),
            (0.32, 0.12, 1.5), (0.65, 0.45, 2.2), (0.48, 0.95, 1.8),
            (0.22, 0.53, 2.0), (0.58, 0.15, 1.6), (0.82, 0.65, 2.1)
        ]
        for (dx, dy, sz) in dotSeeds {
            let r = sz * 0.5
            cg.addEllipse(in: CGRect(x: w * dx - r, y: h * dy - r,
                                     width: sz, height: sz))
        }
        cg.setFillColor(UIColor(white: 1.0, alpha: 0.88).cgColor)
        cg.fillPath()

        cg.restoreGState()
    }

    /// The Classic vial's mouth: clear glass in two pieces.
    ///
    /// Two rules decide everything here. Nothing pale is painted inside the
    /// opening — a wash of white in the bore reads as a milky plug rather than
    /// a hole, and it was the ugliest thing about the earlier mouth. And a
    /// ring of glass is only drawn where it faces the viewer: the back of a
    /// ring is behind the glass and behind the neck's own thickness, so
    /// showing it turns solid glassware into a wireframe.
    private static func drawVialMouth(in cg: CGContext, _ m: MouthSpec, width w: CGFloat) {
        let rim = m.rimRect
        let bore = m.boreRect
        let hair = max(0.9, w * 0.014)

        // 1. Depth in the opening, made of shadow rather than light: the far
        //    wall of the neck darkens under the lip and clears towards the
        //    viewer, which is what an eye sees looking into a small bottle.
        cg.saveGState()
        cg.addEllipse(in: bore)
        cg.clip()
        let shade = [UIColor(red: 0.02, green: 0.04, blue: 0.11, alpha: 0.62).cgColor,
                     UIColor(red: 0.02, green: 0.04, blue: 0.11, alpha: 0.10).cgColor] as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: shade, locations: [0, 1]) {
            cg.drawLinearGradient(gradient,
                                  start: CGPoint(x: bore.midX, y: bore.maxY),
                                  end: CGPoint(x: bore.midX, y: bore.minY), options: [])
        }
        cg.restoreGState()

        // 2. The top face of the rolled lip: the ring between rim and bore,
        //    lit across its curve so it reads as polished glass.
        cg.saveGState()
        let ring = CGMutablePath()
        ring.addEllipse(in: rim)
        ring.addEllipse(in: bore)
        cg.addPath(ring)
        cg.clip(using: .evenOdd)
        let ringColors = [
            UIColor(white: 1.0, alpha: 0.80).cgColor,
            UIColor(white: 1.0, alpha: 0.20).cgColor,
            UIColor(white: 1.0, alpha: 0.86).cgColor
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: ringColors, locations: [0, 0.52, 1]) {
            cg.drawLinearGradient(gradient,
                                  start: CGPoint(x: rim.minX, y: rim.maxY),
                                  end: CGPoint(x: rim.maxX, y: rim.minY), options: [])
        }
        cg.restoreGState()

        // Both edges of that face. These two are whole ellipses because both
        // are genuinely in view: they are the top of the glass, not the back
        // of a ring seen through it.
        cg.addEllipse(in: rim)
        cg.setStrokeColor(UIColor(white: 1, alpha: 0.88).cgColor)
        cg.setLineWidth(max(1.0, w * 0.020))
        cg.strokePath()

        cg.addEllipse(in: bore)
        cg.setStrokeColor(UIColor(white: 1, alpha: 0.46).cgColor)
        cg.setLineWidth(hair)
        cg.strokePath()

        // 3. The two pieces, each ended by the arc that faces the viewer and
        //    lifted off what is under it by its own shadow. Light edge over
        //    dark shadow is the whole of the three-dimensional read.
        stepEdge(in: cg, m, y: GlassMouth.beadFootY(m),
                 half: m.collarHalf * 0.98, light: 0.58, shadow: 0.30, hair: hair)
        stepEdge(in: cg, m, y: GlassMouth.bandTopY(m),
                 half: GlassMouth.bandHalf(m), light: 0.30, shadow: 0.16, hair: hair)
        stepEdge(in: cg, m, y: GlassMouth.bandBottomY(m),
                 half: GlassMouth.bandHalf(m), light: 0.62, shadow: 0.34, hair: hair)
    }

    /// The bottom edge of one piece of a stepped neck: a bright arc across the
    /// front of the glass with a soft shadow tucked under it.
    private static func stepEdge(in cg: CGContext, _ m: MouthSpec, y: CGFloat,
                                 half: CGFloat, light: CGFloat, shadow: CGFloat,
                                 hair: CGFloat) {
        let dip = half * MouthSpec.flatten
        func arc(at atY: CGFloat, tone: CGFloat, alpha: CGFloat, width: CGFloat) {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: m.centreX - half, y: atY))
            p.addQuadCurve(to: CGPoint(x: m.centreX + half, y: atY),
                           control: CGPoint(x: m.centreX, y: atY - dip * 2))
            cg.addPath(p)
            cg.setLineCap(.round)
            cg.setStrokeColor(UIColor(white: tone, alpha: alpha).cgColor)
            cg.setLineWidth(width)
            cg.strokePath()
            cg.setLineCap(.butt)
        }
        arc(at: y - hair * 1.5, tone: 0, alpha: shadow, width: hair * 2.0)
        arc(at: y, tone: 1, alpha: light, width: hair)
    }

    /// Draws the mouth as its own piece of glass on top of the silhouette.
    /// Keeping it independent of the contour lets the opening have the
    /// recessed centre and layered refractions of real glass; taking every
    /// measurement from the spec keeps it seated on the neck it belongs to
    /// instead of hovering at a height that only ever suited one bottle.
    private static func drawMouth(in cg: CGContext, _ m: MouthSpec, width w: CGFloat) {
        let rim = m.rimRect
        let bore = m.boreRect

        if m.isTwoPiece {
            drawVialMouth(in: cg, m, width: w)
        } else {
            // An open vessel is looked into rather than down: what the eye
            // gets is the ring of glass its wall makes at the top, the shadow
            // the far wall throws inside it, and the light along the near lip.
            // Two hairlines — all this used to draw — make a cup out of wire.
            let hair = max(0.9, w * 0.014)

            // The top face of the wall, lit across its curve.
            cg.saveGState()
            let ring = CGMutablePath()
            ring.addEllipse(in: rim)
            ring.addEllipse(in: bore)
            cg.addPath(ring)
            cg.clip(using: .evenOdd)
            let ringColors = [
                UIColor(white: 1.0, alpha: 0.78).cgColor,
                UIColor(white: 1.0, alpha: 0.18).cgColor,
                UIColor(white: 1.0, alpha: 0.84).cgColor
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: ringColors, locations: [0, 0.52, 1]) {
                cg.drawLinearGradient(gradient,
                                      start: CGPoint(x: rim.minX, y: rim.maxY),
                                      end: CGPoint(x: rim.maxX, y: rim.minY), options: [])
            }
            cg.restoreGState()

            // Inside it, the shadow the far wall casts — and nothing pale,
            // which would read as a skin stretched over the opening.
            cg.saveGState()
            cg.addEllipse(in: bore)
            cg.clip()
            let inside = [UIColor(white: 0, alpha: 0.26).cgColor,
                          UIColor(white: 0, alpha: 0.0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: inside, locations: [0, 1]) {
                cg.drawLinearGradient(gradient,
                                      start: CGPoint(x: bore.midX, y: bore.maxY),
                                      end: CGPoint(x: bore.midX, y: bore.minY), options: [])
            }
            cg.restoreGState()

            // Both edges of the wall.
            cg.addEllipse(in: rim)
            cg.setStrokeColor(UIColor(white: 1, alpha: 0.86).cgColor)
            cg.setLineWidth(max(1.0, w * 0.020))
            cg.strokePath()

            cg.addEllipse(in: bore)
            cg.setStrokeColor(UIColor(white: 1, alpha: 0.44).cgColor)
            cg.setLineWidth(hair)
            cg.strokePath()

            // And where that wall ends against the side of the vessel: a lit
            // front edge over its own shadow, the same way the steps on a
            // narrow neck are drawn. It is what gives the glass a thickness
            // you can see rather than one you have to take on trust.
            stepEdge(in: cg, m, y: m.collarBottomY, half: m.collarHalf * 0.99,
                     light: 0.42, shadow: 0.22, hair: hair)
        }

        // The light comes from the upper left, so it runs along that side of the
        // rim as a crescent. A filled blob there reads as a painted-on dot.
        let band = rim.insetBy(dx: rim.width * 0.13, dy: rim.height * 0.13)
        guard band.width > 0, band.height > 0 else { return }
        let onBand = CGAffineTransform(translationX: band.midX, y: band.midY)
            .scaledBy(x: band.width / 2, y: band.height / 2)
        let crescent = CGMutablePath()
        crescent.addArc(center: .zero, radius: 1,
                        startAngle: .pi * 0.68, endAngle: .pi * 1.24,
                        clockwise: false, transform: onBand)
        cg.addPath(crescent)
        cg.setLineCap(.round)
        cg.setLineWidth(max(1.35, rim.height * (m.isCollared ? 0.26 : 0.18)))
        cg.setStrokeColor(UIColor(white: 1, alpha: m.isCollared ? 0.62 : 0.45).cgColor)
        cg.strokePath()
        cg.setLineCap(.butt)

        // Front lip 3D specular highlight arc (overhead studio light hitting the nearest lip)
        let frontLip = CGMutablePath()
        frontLip.addArc(center: CGPoint(x: rim.midX, y: rim.midY),
                        radius: rim.width / 2,
                        startAngle: 0, endAngle: .pi, clockwise: false)
        cg.saveGState()
        var lipTransform = CGAffineTransform(scaleX: 1.0, y: rim.height / rim.width)
        if let transformedLip = frontLip.copy(using: &lipTransform) {
            cg.translateBy(x: 0, y: rim.midY * (1.0 - rim.height / rim.width))
            cg.addPath(transformedLip)
            cg.setStrokeColor(UIColor(white: 1.0, alpha: 0.72).cgColor)
            cg.setLineWidth(max(1.2, rim.height * 0.16))
            cg.setLineCap(.round)
            cg.strokePath()
        }
        cg.restoreGState()
    }

    // MARK: - Premium Bottle Caps

    /// Clean, modern, tactile bottle cap per silhouette.
    /// Eliminates visual clutter; provides rich metallic luster, glassy specular sheen,
    /// and a perfect snug seating over the bottle rim.
    static func capTexture(_ silhouette: Silhouette = .bottle,
                           width w: CGFloat, color: SKColor) -> SKTexture {
        switch silhouette {
        case .pitcher, .jug, .goblet:
            return vintageCeramicSealCapTexture(width: w, color: color)
        case .testTube, .beaker:
            return champagneCorkCapTexture(width: w, color: color)
        // Everything with a narrow neck is closed the same way, because they
        // are now the same neck: the vial, the flask, the decanter and the
        // hero vessels all take the cork.
        case .bottle, .flask, .decanter, .vessel:
            return corkStopperTexture(width: w)
        default:
            return sodaCrownCapTexture(width: w, color: color)
        }
    }

    /// The Classic vial's stopper: a natural cork driven into the neck.
    ///
    /// The colour of the liquid is deliberately not used. A cork is cork —
    /// tinting it to match what is in the bottle is the thing that made the
    /// old crown cap read as a game token rather than as a real bottle being
    /// closed. What sells it instead is the force: the head is wider than the
    /// hole it went into, the buried shank is squeezed narrower and tapers,
    /// and the glass bites a shadowed line across it at the lip.
    ///
    /// The texture is authored with the glass rim at `corkRimFraction` of its
    /// height from the bottom, so BottleNode can cut it there and let the
    /// shank sit behind the glass while the head stands in front of it.
    static let corkRimFraction: CGFloat = 0.34

    static func corkStopperTexture(width w: CGFloat) -> SKTexture {
        let h = w * corkAspect
        let key = "cork-\(Int(w.rounded()))"
        if let cached = liquidMaterialCache[key] { return cached }

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h))
        let image = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.translateBy(x: 0, y: h)
            cg.scaleBy(x: 1, y: -1)

            let cx = w / 2
            let rimY = h * corkRimFraction          // where the glass lip cuts it
            let topY = h * 0.84                     // centre of the top face
            let headHalf = w * 0.360                // at the shoulder, where it is widest
            let headTopHalf = w * 0.325             // a cork tapers; a dowel does not
            let shankTop = w * 0.310                // wider than the bore: it was forced in
            let shankBot = w * 0.250
            let bottomY = h * 0.06
            let faceRise = headTopHalf * MouthSpec.flatten

            // Cork is pitted, and without the pits it is a wooden dowel. The
            // pattern comes from a fixed seed so a bottle does not re-speckle
            // itself every time its texture is rebuilt.
            var seed: UInt64 = 0x0C09B5EE
            func random() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) % 10_000) / 10_000
            }

            // The body: head, the shoulder that stopped against the glass, and
            // the squeezed shank below it.
            let body = CGMutablePath()
            body.move(to: CGPoint(x: cx - shankBot, y: bottomY + shankBot * 0.35))
            body.addLine(to: CGPoint(x: cx - shankTop, y: rimY))
            // The shoulder: the cork mushrooms out again the moment it is clear
            // of the glass, the way a driven cork does.
            body.addCurve(to: CGPoint(x: cx - headHalf, y: rimY + h * 0.10),
                          control1: CGPoint(x: cx - shankTop, y: rimY + h * 0.02),
                          control2: CGPoint(x: cx - headHalf, y: rimY + h * 0.045))
            body.addLine(to: CGPoint(x: cx - headTopHalf, y: topY))
            body.addQuadCurve(to: CGPoint(x: cx + headTopHalf, y: topY),
                              control: CGPoint(x: cx, y: topY + faceRise * 2))
            body.addLine(to: CGPoint(x: cx + headHalf, y: rimY + h * 0.10))
            body.addCurve(to: CGPoint(x: cx + shankTop, y: rimY),
                          control1: CGPoint(x: cx + headHalf, y: rimY + h * 0.045),
                          control2: CGPoint(x: cx + shankTop, y: rimY + h * 0.02))
            body.addLine(to: CGPoint(x: cx + shankBot, y: bottomY + shankBot * 0.35))
            body.addQuadCurve(to: CGPoint(x: cx - shankBot, y: bottomY + shankBot * 0.35),
                              control: CGPoint(x: cx, y: bottomY - shankBot * 0.55))
            body.closeSubpath()

            cg.saveGState()
            cg.addPath(body)
            cg.clip()

            // Cork is a cylinder: light down the left third, the right side
            // rolling away into shadow.
            let barrel = [corkTone(0.86).cgColor, corkTone(1.10).cgColor,
                          corkTone(0.98).cgColor, corkTone(0.62).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                  colors: barrel, locations: [0, 0.26, 0.58, 1]) {
                cg.drawLinearGradient(g, start: CGPoint(x: cx - headHalf, y: 0),
                                      end: CGPoint(x: cx + headHalf, y: 0), options: [])
            }

            // The grain.
            for _ in 0..<44 {
                let px = cx + (random() - 0.5) * headHalf * 2
                let py = bottomY + random() * (topY - bottomY)
                let size = w * (0.012 + random() * 0.022)
                let dark = random() > 0.32
                cg.addEllipse(in: CGRect(x: px, y: py,
                                         width: size * (1 + random()), height: size))
                cg.setFillColor(dark
                                ? corkTone(0.62, alpha: 0.55).cgColor
                                : corkTone(1.16, alpha: 0.45).cgColor)
                cg.fillPath()
            }

            // Where the glass grips it: a shadowed line across the cork at the
            // lip, and the compression it leaves just under the shoulder.
            let grip = CGRect(x: cx - headHalf, y: rimY - h * 0.06,
                              width: headHalf * 2, height: h * 0.16)
            let gripShade = [corkTone(0.34, alpha: 0.0).cgColor,
                             corkTone(0.34, alpha: 0.55).cgColor,
                             corkTone(0.34, alpha: 0.0).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                  colors: gripShade, locations: [0, 0.42, 1]) {
                cg.drawLinearGradient(g, start: CGPoint(x: 0, y: grip.maxY),
                                      end: CGPoint(x: 0, y: grip.minY), options: [])
            }

            // Below the glass the cork is seen through the bottle: darker, and
            // darker still towards the bottom of the neck.
            let buried = [corkTone(0.30, alpha: 0.10).cgColor,
                          corkTone(0.24, alpha: 0.52).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                  colors: buried, locations: [0, 1]) {
                cg.saveGState()
                cg.clip(to: CGRect(x: 0, y: 0, width: w, height: rimY))
                cg.drawLinearGradient(g, start: CGPoint(x: 0, y: rimY),
                                      end: CGPoint(x: 0, y: bottomY), options: [])
                cg.restoreGState()
            }
            cg.restoreGState()

            // The top face, seen at the same angle as every rim on the board.
            let face = CGRect(x: cx - headTopHalf, y: topY - faceRise,
                              width: headTopHalf * 2, height: faceRise * 2)
            cg.addEllipse(in: face)
            cg.setFillColor(corkTone(1.14).cgColor)
            cg.fillPath()
            cg.saveGState()
            cg.addEllipse(in: face)
            cg.clip()
            for _ in 0..<10 {
                let px = face.minX + random() * face.width
                let py = face.minY + random() * face.height
                cg.addEllipse(in: CGRect(x: px, y: py, width: w * 0.02, height: w * 0.014))
                cg.setFillColor(corkTone(0.72, alpha: 0.40).cgColor)
                cg.fillPath()
            }
            cg.restoreGState()
            cg.addEllipse(in: face)
            cg.setStrokeColor(corkTone(0.58, alpha: 0.75).cgColor)
            cg.setLineWidth(max(0.8, w * 0.012))
            cg.strokePath()

            // A narrow bevel under the face, so the top is a solid disc rather
            // than a sticker on a tube.
            let bevel = CGMutablePath()
            bevel.move(to: CGPoint(x: cx - headTopHalf, y: topY))
            bevel.addQuadCurve(to: CGPoint(x: cx + headTopHalf, y: topY),
                               control: CGPoint(x: cx, y: topY - faceRise * 2))
            cg.addPath(bevel)
            cg.setStrokeColor(corkTone(0.52, alpha: 0.45).cgColor)
            cg.setLineWidth(max(1.0, w * 0.020))
            cg.strokePath()

            // Outline, and the light running down the left of the barrel.
            cg.addPath(body)
            cg.setStrokeColor(corkTone(0.46, alpha: 0.90).cgColor)
            cg.setLineWidth(max(1.0, w * 0.018))
            cg.strokePath()

            cg.saveGState()
            cg.addPath(body)
            cg.clip()
            let sheen = CGRect(x: cx - headHalf * 0.66, y: rimY + h * 0.055,
                               width: max(1.4, w * 0.055), height: (topY - rimY) * 0.62)
            cg.addPath(UIBezierPath(roundedRect: sheen,
                                    cornerRadius: sheen.width / 2).cgPath)
            cg.setFillColor(corkTone(1.30, alpha: 0.42).cgColor)
            cg.fillPath()
            cg.restoreGState()
        }

        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        liquidMaterialCache[key] = texture
        return texture
    }

    /// How tall a cork is drawn relative to the mouth it plugs.
    static let corkAspect: CGFloat = 0.86

    /// Cork is one material lit from the upper left; every tone in it is the
    /// same brown taken lighter or darker.
    private static func corkTone(_ multiplier: CGFloat, alpha: CGFloat = 1) -> UIColor {
        UIColor(red: min(1, 0.80 * multiplier),
                green: min(1, 0.62 * multiplier),
                blue: min(1, 0.40 * multiplier), alpha: alpha)
    }

    /// Luxury Soda Crown Cap: Polished fluted gold/chrome skirt that wraps around the glass lip,
    /// vibrant enamel dome matching the beverage liquid, glossy specular glass glare, and a golden fizz emblem.
    private static func sodaCrownCapTexture(width w: CGFloat, color: SKColor) -> SKTexture {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        let key = "crown-\(Int(w.rounded()))-\(Int(r * 255))-\(Int(g * 255))-\(Int(b * 255))"
        if let cached = liquidMaterialCache[key] { return cached }

        let h = w * 0.52
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h))
        let image = renderer.image { ctx in
            let cg = ctx.cgContext

            let cx = w / 2

            // 1. Soft Contact Shadow (grounds the cap onto the rim)
            let shadowRect = CGRect(x: w * 0.08, y: h * 0.68, width: w * 0.84, height: h * 0.28)
            cg.addEllipse(in: shadowRect)
            cg.setFillColor(UIColor(white: 0, alpha: 0.32).cgColor)
            cg.fillPath()

            // 2. Fluted Metallic Skirt (crimped teeth clamping around the rim)
            let skirtRect = CGRect(x: w * 0.04, y: h * 0.30, width: w * 0.92, height: h * 0.64)
            let skirtPath = UIBezierPath()
            skirtPath.move(to: CGPoint(x: skirtRect.minX + w * 0.04, y: skirtRect.minY))
            skirtPath.addLine(to: CGPoint(x: skirtRect.maxX - w * 0.04, y: skirtRect.minY))
            skirtPath.addLine(to: CGPoint(x: skirtRect.maxX, y: skirtRect.maxY - h * 0.12))

            let teethCount = 7
            let toothStep = skirtRect.width / CGFloat(teethCount)
            for i in stride(from: teethCount, through: 0, by: -1) {
                let tx = skirtRect.minX + CGFloat(i) * toothStep
                let ty = skirtRect.maxY - (i % 2 == 0 ? 0 : h * 0.12)
                skirtPath.addLine(to: CGPoint(x: tx, y: ty))
            }
            skirtPath.close()

            let goldColors = [
                UIColor(red: 1.00, green: 0.94, blue: 0.68, alpha: 1.0).cgColor,
                UIColor(red: 0.95, green: 0.78, blue: 0.24, alpha: 1.0).cgColor,
                UIColor(red: 0.72, green: 0.48, blue: 0.10, alpha: 1.0).cgColor,
                UIColor(red: 0.42, green: 0.24, blue: 0.04, alpha: 1.0).cgColor
            ] as CFArray

            if let goldGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: goldColors, locations: [0.0, 0.30, 0.72, 1.0]) {
                cg.saveGState()
                cg.addPath(skirtPath.cgPath)
                cg.clip()
                cg.drawLinearGradient(goldGrad, start: CGPoint(x: skirtRect.minX, y: skirtRect.minY),
                                      end: CGPoint(x: skirtRect.maxX, y: skirtRect.maxY), options: [])
                // Subtle fluting keylines
                cg.setStrokeColor(UIColor(red: 0.35, green: 0.20, blue: 0.02, alpha: 0.40).cgColor)
                cg.setLineWidth(1.0)
                for i in 1..<teethCount {
                    let lx = skirtRect.minX + CGFloat(i) * toothStep
                    cg.move(to: CGPoint(x: lx, y: skirtRect.minY + h * 0.06))
                    cg.addLine(to: CGPoint(x: lx, y: skirtRect.maxY - h * 0.04))
                    cg.strokePath()
                }
                cg.restoreGState()

                cg.addPath(skirtPath.cgPath)
                cg.setStrokeColor(UIColor(red: 0.38, green: 0.22, blue: 0.02, alpha: 0.90).cgColor)
                cg.setLineWidth(1.2)
                cg.strokePath()
            }

            // 3. Lustrous Domed Enamel Cap
            let domeRect = CGRect(x: w * 0.08, y: h * 0.06, width: w * 0.84, height: h * 0.54)
            let domePath = UIBezierPath(ovalIn: domeRect).cgPath

            let enamelColors = [
                UIColor(red: min(1, r * 1.35 + 0.12), green: min(1, g * 1.35 + 0.12), blue: min(1, b * 1.35 + 0.12), alpha: 1.0).cgColor,
                UIColor(red: r, green: g, blue: b, alpha: 1.0).cgColor,
                UIColor(red: r * 0.55, green: g * 0.55, blue: b * 0.55, alpha: 1.0).cgColor
            ] as CFArray

            if let enamelGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: enamelColors, locations: [0.0, 0.48, 1.0]) {
                cg.saveGState()
                cg.addPath(domePath)
                cg.clip()
                cg.drawRadialGradient(enamelGrad, startCenter: CGPoint(x: cx, y: domeRect.minY + domeRect.height * 0.35),
                                      startRadius: 0,
                                      endCenter: CGPoint(x: cx, y: domeRect.midY),
                                      endRadius: domeRect.width * 0.55, options: [])

                // Specular gloss glare across the dome
                let glareRect = CGRect(x: domeRect.minX + domeRect.width * 0.12, y: domeRect.minY + domeRect.height * 0.10,
                                       width: domeRect.width * 0.42, height: domeRect.height * 0.32)
                cg.addEllipse(in: glareRect)
                cg.setFillColor(UIColor(white: 1.0, alpha: 0.65).cgColor)
                cg.fillPath()

                cg.restoreGState()

                // Gold outer lip ring around the dome
                cg.addPath(domePath)
                cg.setStrokeColor(UIColor(red: 0.95, green: 0.78, blue: 0.20, alpha: 0.95).cgColor)
                cg.setLineWidth(1.4)
                cg.strokePath()
            }

            // 4. Stamped Golden Star / Crown Emblem in the Center
            let starR = max(3.5, w * 0.08)
            let starCenter = CGPoint(x: cx, y: domeRect.midY + h * 0.02)
            let starPath = UIBezierPath()
            for k in 0..<10 {
                let angle = CGFloat(k) * .pi / 5.0 - .pi / 2.0
                let radius = (k % 2 == 0) ? starR : starR * 0.48
                let pt = CGPoint(x: starCenter.x + cos(angle) * radius, y: starCenter.y + sin(angle) * radius)
                if k == 0 { starPath.move(to: pt) } else { starPath.addLine(to: pt) }
            }
            starPath.close()
            cg.addPath(starPath.cgPath)
            cg.setFillColor(UIColor(red: 1.0, green: 0.90, blue: 0.40, alpha: 0.95).cgColor)
            cg.fillPath()
            cg.addPath(starPath.cgPath)
            cg.setStrokeColor(UIColor(red: 0.50, green: 0.30, blue: 0.05, alpha: 0.90).cgColor)
            cg.setLineWidth(0.8)
            cg.strokePath()
        }
        let t = SKTexture(image: image)
        t.filteringMode = .linear
        liquidMaterialCache[key] = t
        return t
    }

    /// Premium Champagne Cork Stopper: Smooth velvet oak dome, polished gold collar ring, and colored wax seal.
    private static func champagneCorkCapTexture(width w: CGFloat, color: SKColor) -> SKTexture {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        let key = "champagne-\(Int(w.rounded()))-\(Int(r * 255))-\(Int(g * 255))-\(Int(b * 255))"
        if let cached = liquidMaterialCache[key] { return cached }

        let h = w * 0.56
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h))
        let image = renderer.image { ctx in
            let cg = ctx.cgContext

            let cx = w / 2

            // 1. Contact shadow
            cg.addEllipse(in: CGRect(x: w * 0.12, y: h * 0.72, width: w * 0.76, height: h * 0.24))
            cg.setFillColor(UIColor(white: 0, alpha: 0.32).cgColor)
            cg.fillPath()

            // 2. Gold Neck Collar Band
            let bandRect = CGRect(x: w * 0.14, y: h * 0.50, width: w * 0.72, height: h * 0.38)
            let bandPath = UIBezierPath(roundedRect: bandRect, cornerRadius: bandRect.height * 0.25).cgPath
            let goldColors = [
                UIColor(red: 1.00, green: 0.92, blue: 0.60, alpha: 1.0).cgColor,
                UIColor(red: 0.92, green: 0.72, blue: 0.20, alpha: 1.0).cgColor,
                UIColor(red: 0.65, green: 0.42, blue: 0.08, alpha: 1.0).cgColor
            ] as CFArray
            if let gGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: goldColors, locations: [0.0, 0.4, 1.0]) {
                cg.saveGState()
                cg.addPath(bandPath)
                cg.clip()
                cg.drawLinearGradient(gGrad, start: CGPoint(x: bandRect.minX, y: bandRect.minY),
                                      end: CGPoint(x: bandRect.maxX, y: bandRect.maxY), options: [])
                cg.restoreGState()
            }

            // 3. Smooth Velvet Oak Cork Dome
            let corkRect = CGRect(x: w * 0.10, y: h * 0.06, width: w * 0.80, height: h * 0.58)
            let corkPath = UIBezierPath(roundedRect: corkRect, cornerRadius: corkRect.height * 0.36).cgPath

            let corkColors = [
                UIColor(red: 0.90, green: 0.76, blue: 0.58, alpha: 1.0).cgColor,
                UIColor(red: 0.78, green: 0.60, blue: 0.40, alpha: 1.0).cgColor,
                UIColor(red: 0.60, green: 0.42, blue: 0.24, alpha: 1.0).cgColor
            ] as CFArray
            if let cGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: corkColors, locations: [0.0, 0.38, 1.0]) {
                cg.saveGState()
                cg.addPath(corkPath)
                cg.clip()
                cg.drawRadialGradient(cGrad, startCenter: CGPoint(x: cx, y: corkRect.minY + corkRect.height * 0.25),
                                      startRadius: 0,
                                      endCenter: CGPoint(x: cx, y: corkRect.midY),
                                      endRadius: corkRect.width * 0.55, options: [])
                cg.restoreGState()

                cg.addPath(corkPath)
                cg.setStrokeColor(UIColor(red: 0.48, green: 0.32, blue: 0.18, alpha: 0.85).cgColor)
                cg.setLineWidth(1.0)
                cg.strokePath()
            }

            // 4. Stamped Wax Seal on Top
            let sealRect = CGRect(x: cx - w * 0.20, y: corkRect.minY + h * 0.08, width: w * 0.40, height: h * 0.24)
            let sealPath = UIBezierPath(ovalIn: sealRect).cgPath
            cg.addPath(sealPath)
            cg.setFillColor(UIColor(red: r, green: g, blue: b, alpha: 0.92).cgColor)
            cg.fillPath()
            cg.addPath(sealPath)
            cg.setStrokeColor(UIColor(red: 0.95, green: 0.85, blue: 0.50, alpha: 0.90).cgColor)
            cg.setLineWidth(1.0)
            cg.strokePath()
        }
        let t = SKTexture(image: image)
        t.filteringMode = .linear
        liquidMaterialCache[key] = t
        return t
    }

    /// Glazed Ceramic / Porcelain Lid with Polished Gold Knob for pitchers and jugs.
    private static func vintageCeramicSealCapTexture(width w: CGFloat, color: SKColor) -> SKTexture {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        let key = "ceramic-\(Int(w.rounded()))-\(Int(r * 255))-\(Int(g * 255))-\(Int(b * 255))"
        if let cached = liquidMaterialCache[key] { return cached }

        let h = w * 0.48
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h))
        let image = renderer.image { ctx in
            let cg = ctx.cgContext

            let cx = w / 2

            // 1. Contact shadow
            cg.addEllipse(in: CGRect(x: w * 0.08, y: h * 0.70, width: w * 0.84, height: h * 0.28))
            cg.setFillColor(UIColor(white: 0, alpha: 0.32).cgColor)
            cg.fillPath()

            // 2. Porcelain Domed Lid
            let lidRect = CGRect(x: w * 0.06, y: h * 0.20, width: w * 0.88, height: h * 0.65)
            let lidPath = UIBezierPath(ovalIn: lidRect).cgPath

            let porcelainColors = [
                UIColor(red: min(1, r * 1.25 + 0.15), green: min(1, g * 1.25 + 0.15), blue: min(1, b * 1.25 + 0.15), alpha: 1.0).cgColor,
                UIColor(red: r, green: g, blue: b, alpha: 1.0).cgColor,
                UIColor(red: r * 0.60, green: g * 0.60, blue: b * 0.60, alpha: 1.0).cgColor
            ] as CFArray

            if let pGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: porcelainColors, locations: [0.0, 0.45, 1.0]) {
                cg.saveGState()
                cg.addPath(lidPath)
                cg.clip()
                cg.drawRadialGradient(pGrad, startCenter: CGPoint(x: cx, y: lidRect.minY + lidRect.height * 0.3),
                                      startRadius: 0,
                                      endCenter: CGPoint(x: cx, y: lidRect.midY),
                                      endRadius: lidRect.width * 0.5, options: [])

                // Specular Glint
                let glintRect = CGRect(x: lidRect.minX + lidRect.width * 0.15, y: lidRect.minY + lidRect.height * 0.12,
                                       width: lidRect.width * 0.45, height: lidRect.height * 0.32)
                cg.addEllipse(in: glintRect)
                cg.setFillColor(UIColor(white: 1.0, alpha: 0.70).cgColor)
                cg.fillPath()

                cg.restoreGState()

                // Golden Edge Rim
                cg.addPath(lidPath)
                cg.setStrokeColor(UIColor(red: 0.95, green: 0.78, blue: 0.25, alpha: 0.90).cgColor)
                cg.setLineWidth(1.2)
                cg.strokePath()
            }

            // 3. Polished Golden Sphere Knob
            let knobR = max(3.5, w * 0.09)
            let knobRect = CGRect(x: cx - knobR, y: h * 0.05, width: knobR * 2, height: knobR * 2)
            cg.addEllipse(in: knobRect)
            cg.setFillColor(UIColor(red: 1.0, green: 0.88, blue: 0.40, alpha: 1.0).cgColor)
            cg.fillPath()
            cg.addEllipse(in: knobRect)
            cg.setStrokeColor(UIColor(red: 0.50, green: 0.30, blue: 0.05, alpha: 0.85).cgColor)
            cg.setLineWidth(0.8)
            cg.strokePath()
            // Knob glint
            cg.addEllipse(in: CGRect(x: knobRect.minX + knobR * 0.3, y: knobRect.minY + knobR * 0.3, width: knobR * 0.6, height: knobR * 0.6))
            cg.setFillColor(UIColor.white.cgColor)
            cg.fillPath()
        }
        let t = SKTexture(image: image)
        t.filteringMode = .linear
        liquidMaterialCache[key] = t
        return t
    }

    /// Backward compatibility aliases
    private static func royalCrownCorkCapTexture(width w: CGFloat, color: SKColor) -> SKTexture {
        sodaCrownCapTexture(width: w, color: color)
    }

    private static func medievalWaxSealCapTexture(width w: CGFloat, color: SKColor) -> SKTexture {
        champagneCorkCapTexture(width: w, color: color)
    }

    /// Legacy alias kept so older call-sites compile without changes.
    @available(*, deprecated, renamed: "capTexture(_:width:color:)")
    static func capTexture(width w: CGFloat, color: SKColor) -> SKTexture {
        sodaCrownCapTexture(width: w, color: color)
    }

    /// Small round particle used for bubbles, sprays and confetti.
    static func bubbleTexture() -> SKTexture {
        if let cached = bubbleCache { return cached }
        let side: CGFloat = 32
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let image = renderer.image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor.white.withAlphaComponent(0.9).cgColor)
            cg.fillEllipse(in: CGRect(x: 2, y: 2, width: side - 4, height: side - 4))
            cg.setBlendMode(.clear)
            cg.fillEllipse(in: CGRect(x: 7, y: 7, width: side - 14, height: side - 14))
        }
        let texture = SKTexture(image: image)
        bubbleCache = texture
        return texture
    }

    /// Solid disc, used where a filled particle reads better than a ring.
    static func discTexture() -> SKTexture {
        if let cached = discCache { return cached }
        let side: CGFloat = 24
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let image = renderer.image { context in
            context.cgContext.setFillColor(UIColor.white.cgColor)
            context.cgContext.fillEllipse(in: CGRect(x: 1, y: 1, width: side - 2, height: side - 2))
        }
        let texture = SKTexture(image: image)
        discCache = texture
        return texture
    }

    // MARK: - Antique Golden Relic Key

    private static var goldenKeyTextureCache: [String: SKTexture] = [:]

    /// Renders a high-resolution, antique 24K gold & burnished brass skeleton key texture
    /// with ornate Gothic/Victorian trefoil bow, turned baluster spindle stem, precision cut wards,
    /// metallic cylindrical shading, and specular optical flares.
    static func goldenKeyTexture(size: CGSize) -> SKTexture {
        let w = max(18, size.width)
        let h = max(30, size.height)
        let key = "golden_key_\(Int(w.rounded()))x\(Int(h.rounded()))"
        if let cached = goldenKeyTextureCache[key] { return cached }

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h))
        let image = renderer.image { ctx in
            let cg = ctx.cgContext
            let cx = w * 0.5

            // Color Palette: Antique 24K Gold & Burnished Cast Bronze
            let bronzeDeep = UIColor(red: 0.28, green: 0.15, blue: 0.02, alpha: 1.0)
            let bronzeShadow = UIColor(red: 0.52, green: 0.32, blue: 0.05, alpha: 1.0)
            let goldDeep = UIColor(red: 0.80, green: 0.56, blue: 0.10, alpha: 1.0)
            let goldMid = UIColor(red: 0.96, green: 0.76, blue: 0.18, alpha: 1.0)
            let goldBright = UIColor(red: 1.00, green: 0.88, blue: 0.32, alpha: 1.0)
            let champagneHighlight = UIColor(red: 1.00, green: 0.98, blue: 0.82, alpha: 1.0)

            let rgbSpace = CGColorSpaceCreateDeviceRGB()

            // ── 1. Ornate Victorian Trefoil Bow (Head) ──────────────────
            let bowR = w * 0.38
            let bowCY = bowR + h * 0.035

            let lobeR = bowR * 0.54
            let topLobeC = CGPoint(x: cx, y: bowCY - bowR * 0.38)
            let leftLobeC = CGPoint(x: cx - bowR * 0.44, y: bowCY + bowR * 0.10)
            let rightLobeC = CGPoint(x: cx + bowR * 0.44, y: bowCY + bowR * 0.10)

            let outerBow = CGMutablePath()
            outerBow.addArc(center: topLobeC, radius: lobeR, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            outerBow.addArc(center: leftLobeC, radius: lobeR, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            outerBow.addArc(center: rightLobeC, radius: lobeR, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            outerBow.addArc(center: CGPoint(x: cx, y: bowCY), radius: bowR * 0.60, startAngle: 0, endAngle: .pi * 2, clockwise: false)

            // Cast contact drop shadow for 3D metallic presence
            cg.saveGState()
            cg.addPath(outerBow)
            cg.setShadow(offset: CGSize(width: 0.5, height: 1.2), blur: 1.8, color: UIColor(white: 0, alpha: 0.45).cgColor)
            cg.setFillColor(bronzeDeep.cgColor)
            cg.fillPath()
            cg.restoreGState()

            // Outer bow body with diagonal metallic gradient
            cg.saveGState()
            cg.addPath(outerBow)
            cg.clip()
            let bowGradColors = [
                champagneHighlight.cgColor,
                goldBright.cgColor,
                goldMid.cgColor,
                goldDeep.cgColor,
                bronzeShadow.cgColor
            ] as CFArray
            if let bowGrad = CGGradient(colorsSpace: rgbSpace, colors: bowGradColors, locations: [0.0, 0.20, 0.50, 0.80, 1.0]) {
                cg.drawLinearGradient(bowGrad,
                                      start: CGPoint(x: cx - bowR, y: bowCY - bowR),
                                      end: CGPoint(x: cx + bowR, y: bowCY + bowR),
                                      options: [])
            }
            cg.restoreGState()

            // Outer rim beveled highlight
            cg.saveGState()
            cg.addPath(outerBow)
            cg.setStrokeColor(champagneHighlight.withAlphaComponent(0.85).cgColor)
            cg.setLineWidth(max(0.6, w * 0.025))
            cg.strokePath()
            cg.restoreGState()

            // Pierced antique filigree cutouts (openwork where liquid shines through)
            let innerR = lobeR * 0.50
            let cutouts = CGMutablePath()
            cutouts.addArc(center: CGPoint(x: cx, y: bowCY - bowR * 0.36), radius: innerR * 0.85, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            cutouts.addArc(center: CGPoint(x: cx - bowR * 0.42, y: bowCY + bowR * 0.10), radius: innerR * 0.85, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            cutouts.addArc(center: CGPoint(x: cx + bowR * 0.42, y: bowCY + bowR * 0.10), radius: innerR * 0.85, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            cutouts.addArc(center: CGPoint(x: cx, y: bowCY), radius: innerR * 0.75, startAngle: 0, endAngle: .pi * 2, clockwise: false)

            cg.saveGState()
            cg.addPath(cutouts)
            cg.setBlendMode(.clear)
            cg.fillPath()
            cg.restoreGState()

            // Inner cutout recessed shadow bevels
            cg.saveGState()
            cg.addPath(cutouts)
            cg.setStrokeColor(bronzeDeep.cgColor)
            cg.setLineWidth(max(0.7, w * 0.028))
            cg.strokePath()
            cg.restoreGState()

            // Central raised ornamental medallion boss
            let bossR = max(2.2, bowR * 0.22)
            let bossRect = CGRect(x: cx - bossR, y: bowCY - bossR, width: bossR * 2, height: bossR * 2)
            cg.saveGState()
            cg.addEllipse(in: bossRect)
            cg.clip()
            let bossGradColors = [
                champagneHighlight.cgColor,
                goldBright.cgColor,
                goldDeep.cgColor
            ] as CFArray
            if let bossGrad = CGGradient(colorsSpace: rgbSpace, colors: bossGradColors, locations: [0.0, 0.45, 1.0]) {
                cg.drawRadialGradient(bossGrad,
                                      startCenter: CGPoint(x: cx - bossR * 0.3, y: bowCY - bossR * 0.3),
                                      startRadius: 0,
                                      endCenter: CGPoint(x: cx, y: bowCY),
                                      endRadius: bossR,
                                      options: [])
            }
            cg.restoreGState()

            // Specular glint on boss
            cg.addEllipse(in: CGRect(x: cx - bossR * 0.5, y: bowCY - bossR * 0.5, width: bossR * 0.5, height: bossR * 0.5))
            cg.setFillColor(UIColor.white.withAlphaComponent(0.92).cgColor)
            cg.fillPath()

            // ── 2. Lathe-Turned Spindle Stem (Shaft) ──────────────────────
            let stemTopY = bowCY + bowR * 0.62
            let stemBottomY = h * 0.88
            let stemW = max(3.2, w * 0.15)
            let stemLeft = cx - stemW * 0.5
            let stemH = stemBottomY - stemTopY

            // Turned upper neck collar moulding
            let upperCollarW = max(5.6, stemW * 1.85)
            let upperCollarH = max(2.4, h * 0.048)
            let upperCollarRect = CGRect(x: cx - upperCollarW * 0.5, y: stemTopY + 0.5, width: upperCollarW, height: upperCollarH)
            let upperCollarPath = UIBezierPath(roundedRect: upperCollarRect, cornerRadius: upperCollarH * 0.4).cgPath
            cg.saveGState()
            cg.addPath(upperCollarPath)
            cg.clip()
            let collarGradColors = [champagneHighlight.cgColor, goldBright.cgColor, goldDeep.cgColor, bronzeShadow.cgColor] as CFArray
            if let cGrad = CGGradient(colorsSpace: rgbSpace, colors: collarGradColors, locations: [0.0, 0.25, 0.70, 1.0]) {
                cg.drawLinearGradient(cGrad, start: CGPoint(x: upperCollarRect.minX, y: upperCollarRect.minY),
                                      end: CGPoint(x: upperCollarRect.maxX, y: upperCollarRect.maxY), options: [])
            }
            cg.restoreGState()

            // Middle accent bead ring
            let midBeadY = stemTopY + stemH * 0.28
            let midBeadW = stemW * 1.40
            let midBeadH = max(1.8, h * 0.032)
            let midBeadRect = CGRect(x: cx - midBeadW * 0.5, y: midBeadY, width: midBeadW, height: midBeadH)
            let midBeadPath = UIBezierPath(roundedRect: midBeadRect, cornerRadius: midBeadH * 0.45).cgPath
            cg.saveGState()
            cg.addPath(midBeadPath)
            cg.clip()
            if let cGrad = CGGradient(colorsSpace: rgbSpace, colors: collarGradColors, locations: [0.0, 0.3, 0.75, 1.0]) {
                cg.drawLinearGradient(cGrad, start: CGPoint(x: midBeadRect.minX, y: midBeadY),
                                      end: CGPoint(x: midBeadRect.maxX, y: midBeadY), options: [])
            }
            cg.restoreGState()

            // Lower collar moulding (above bit)
            let lowerCollarY = stemTopY + stemH * 0.52
            let lowerCollarW = stemW * 1.50
            let lowerCollarH = max(1.9, h * 0.035)
            let lowerCollarRect = CGRect(x: cx - lowerCollarW * 0.5, y: lowerCollarY, width: lowerCollarW, height: lowerCollarH)
            let lowerCollarPath = UIBezierPath(roundedRect: lowerCollarRect, cornerRadius: lowerCollarH * 0.4).cgPath
            cg.saveGState()
            cg.addPath(lowerCollarPath)
            cg.clip()
            if let cGrad = CGGradient(colorsSpace: rgbSpace, colors: collarGradColors, locations: [0.0, 0.3, 0.75, 1.0]) {
                cg.drawLinearGradient(cGrad, start: CGPoint(x: lowerCollarRect.minX, y: lowerCollarY),
                                      end: CGPoint(x: lowerCollarRect.maxX, y: lowerCollarY), options: [])
            }
            cg.restoreGState()

            // Main cylindrical stem with lathe horizontal specular gradient
            let stemRect = CGRect(x: stemLeft, y: upperCollarRect.maxY - 0.5, width: stemW, height: stemBottomY - upperCollarRect.maxY)
            let stemPath = UIBezierPath(roundedRect: stemRect, cornerRadius: stemW * 0.25).cgPath
            cg.saveGState()
            cg.addPath(stemPath)
            cg.clip()
            let stemGradColors = [
                bronzeShadow.cgColor,
                champagneHighlight.cgColor,
                goldMid.cgColor,
                goldDeep.cgColor,
                bronzeDeep.cgColor,
                goldDeep.cgColor
            ] as CFArray
            if let stemGrad = CGGradient(colorsSpace: rgbSpace, colors: stemGradColors, locations: [0.0, 0.22, 0.50, 0.78, 0.94, 1.0]) {
                cg.drawLinearGradient(stemGrad,
                                      start: CGPoint(x: stemLeft, y: stemRect.midY),
                                      end: CGPoint(x: stemLeft + stemW, y: stemRect.midY),
                                      options: [])
            }
            cg.restoreGState()

            // ── 3. Ornate Classical Skeleton Bit / Wards (Teeth) ────────
            let bitStartX = cx + stemW * 0.35
            let bitWidth = max(5.4, w * 0.34)
            let bitTopY = lowerCollarY + lowerCollarH * 0.6
            let bitBottomY = stemBottomY - 0.5
            let bitH = bitBottomY - bitTopY

            let bitPath = CGMutablePath()
            bitPath.move(to: CGPoint(x: bitStartX, y: bitTopY))
            bitPath.addLine(to: CGPoint(x: bitStartX + bitWidth, y: bitTopY))
            bitPath.addLine(to: CGPoint(x: bitStartX + bitWidth, y: bitTopY + bitH * 0.30))
            // Center ward tumbler notch
            bitPath.addLine(to: CGPoint(x: bitStartX + bitWidth * 0.36, y: bitTopY + bitH * 0.30))
            bitPath.addLine(to: CGPoint(x: bitStartX + bitWidth * 0.36, y: bitTopY + bitH * 0.56))
            bitPath.addLine(to: CGPoint(x: bitStartX + bitWidth, y: bitTopY + bitH * 0.56))
            bitPath.addLine(to: CGPoint(x: bitStartX + bitWidth, y: bitTopY + bitH * 0.82))
            // Bottom ward notch
            bitPath.addLine(to: CGPoint(x: bitStartX + bitWidth * 0.60, y: bitTopY + bitH * 0.82))
            bitPath.addLine(to: CGPoint(x: bitStartX + bitWidth * 0.60, y: bitBottomY))
            bitPath.addLine(to: CGPoint(x: bitStartX, y: bitBottomY))
            bitPath.closeSubpath()

            cg.saveGState()
            cg.addPath(bitPath)
            cg.clip()
            let bitGradColors = [champagneHighlight.cgColor, goldBright.cgColor, goldMid.cgColor, bronzeShadow.cgColor] as CFArray
            if let bitGrad = CGGradient(colorsSpace: rgbSpace, colors: bitGradColors, locations: [0.0, 0.18, 0.65, 1.0]) {
                cg.drawLinearGradient(bitGrad,
                                      start: CGPoint(x: bitStartX, y: bitTopY),
                                      end: CGPoint(x: bitStartX + bitWidth, y: bitBottomY),
                                      options: [])
            }
            cg.restoreGState()

            // Bit top edge highlight & tooth tip gleams
            cg.saveGState()
            cg.setStrokeColor(champagneHighlight.cgColor)
            cg.setLineWidth(max(0.7, w * 0.026))
            cg.move(to: CGPoint(x: bitStartX, y: bitTopY))
            cg.addLine(to: CGPoint(x: bitStartX + bitWidth, y: bitTopY))
            cg.strokePath()

            cg.setStrokeColor(goldBright.cgColor)
            cg.move(to: CGPoint(x: bitStartX + bitWidth, y: bitTopY + bitH * 0.56))
            cg.addLine(to: CGPoint(x: bitStartX + bitWidth, y: bitTopY + bitH * 0.82))
            cg.strokePath()
            cg.restoreGState()

            // ── 4. Stem Bottom Finial Bead ────────────────────────────────
            let finialR = stemW * 0.68
            let finialRect = CGRect(x: cx - finialR, y: stemBottomY - finialR * 0.4, width: finialR * 2, height: finialR * 2)
            cg.saveGState()
            cg.addEllipse(in: finialRect)
            cg.clip()
            if let fGrad = CGGradient(colorsSpace: rgbSpace, colors: collarGradColors, locations: [0.0, 0.35, 0.8, 1.0]) {
                cg.drawRadialGradient(fGrad,
                                      startCenter: CGPoint(x: cx - finialR * 0.35, y: stemBottomY),
                                      startRadius: 0,
                                      endCenter: CGPoint(x: cx, y: stemBottomY + finialR * 0.4),
                                      endRadius: finialR,
                                      options: [])
            }
            cg.restoreGState()

            // ── 5. Realistic Optical Star Glint Flare ──────────────────────
            let glintX = cx - bowR * 0.42
            let glintY = bowCY - bowR * 0.42
            let glintR = max(3.0, w * 0.14)

            // Soft radial lens bloom
            let bloomColors = [UIColor.white.cgColor, UIColor(red: 1.0, green: 0.94, blue: 0.65, alpha: 0.45).cgColor, UIColor.clear.cgColor] as CFArray
            if let bloomGrad = CGGradient(colorsSpace: rgbSpace, colors: bloomColors, locations: [0.0, 0.35, 1.0]) {
                cg.drawRadialGradient(bloomGrad,
                                      startCenter: CGPoint(x: glintX, y: glintY),
                                      startRadius: 0,
                                      endCenter: CGPoint(x: glintX, y: glintY),
                                      endRadius: glintR,
                                      options: [])
            }

            // Cross diffraction spikes
            cg.saveGState()
            cg.setStrokeColor(UIColor.white.cgColor)
            cg.setLineWidth(max(0.65, w * 0.022))
            let spikeLen = max(4.0, w * 0.20)
            cg.move(to: CGPoint(x: glintX - spikeLen, y: glintY))
            cg.addLine(to: CGPoint(x: glintX + spikeLen, y: glintY))
            cg.move(to: CGPoint(x: glintX, y: glintY - spikeLen))
            cg.addLine(to: CGPoint(x: glintX, y: glintY + spikeLen))
            cg.strokePath()

            // Core pinpoint
            cg.addEllipse(in: CGRect(x: glintX - 0.8, y: glintY - 0.8, width: 1.6, height: 1.6))
            cg.setFillColor(UIColor.white.cgColor)
            cg.fillPath()
            cg.restoreGState()
        }

        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        goldenKeyTextureCache[key] = texture
        return texture
    }

    /// Creates an exquisitely rendered antique Golden Relic Key SpriteKit node
    /// with royal trefoil bow, sculpted collar rings, precision wards, specular reflections, and animated glints.
    static func createGoldenKeyNode(size: CGSize = CGSize(width: 22, height: 38)) -> SKNode {
        let key = SKNode()
        key.name = "golden_key"

        let w = max(18, size.width)
        let h = max(30, size.height)

        // 1. Subtle, ethereal warm amber relic aura
        let auraSize = CGSize(width: w * 1.55, height: h * 1.35)
        let aura = SKShapeNode(ellipseOf: auraSize)
        aura.name = "aura"
        aura.fillColor = SKColor(red: 1.0, green: 0.84, blue: 0.28, alpha: 0.16)
        aura.strokeColor = .clear
        aura.zPosition = -1
        key.addChild(aura)

        let a1 = SKAction.fadeAlpha(to: 0.24, duration: 2.2)
        a1.timingMode = .easeInEaseOut
        let a2 = SKAction.fadeAlpha(to: 0.10, duration: 2.2)
        a2.timingMode = .easeInEaseOut
        let auraShimmer = SKAction.repeatForever(SKAction.sequence([a1, a2]))
        aura.run(auraShimmer)

        // 2. High-resolution antique skeleton key sprite
        let texture = goldenKeyTexture(size: CGSize(width: w, height: h))
        let sprite = SKSpriteNode(texture: texture, size: CGSize(width: w, height: h))
        sprite.name = "key_sprite"
        sprite.zPosition = 1
        key.addChild(sprite)

        // 3. Delicate optical glint sparkle on bow crown
        let glint = SKShapeNode(circleOfRadius: max(1.2, w * 0.05))
        glint.name = "glint"
        glint.fillColor = .white
        glint.strokeColor = SKColor(red: 1.0, green: 0.95, blue: 0.7, alpha: 0.8)
        glint.lineWidth = 0.5
        glint.position = CGPoint(x: -w * 0.16, y: h * 0.32)
        glint.zPosition = 2
        key.addChild(glint)

        let s1 = SKAction.scale(to: 1.4, duration: 1.2)
        s1.timingMode = .easeInEaseOut
        let f1 = SKAction.fadeAlpha(to: 1.0, duration: 1.2)
        f1.timingMode = .easeInEaseOut
        let s2 = SKAction.scale(to: 0.7, duration: 1.2)
        s2.timingMode = .easeInEaseOut
        let f2 = SKAction.fadeAlpha(to: 0.25, duration: 1.2)
        f2.timingMode = .easeInEaseOut

        let glintPulse = SKAction.repeatForever(SKAction.sequence([
            SKAction.group([s1, f1]),
            SKAction.group([s2, f2])
        ]))
        glint.run(glintPulse)

        return key
    }

    private static var bubbleCache: SKTexture?
    private static var discCache: SKTexture?
}
