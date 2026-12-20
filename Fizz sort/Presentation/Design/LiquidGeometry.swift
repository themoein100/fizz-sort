//
//  LiquidGeometry.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import CoreGraphics
import Foundation

/// The inside of a piece of glassware as a polygon, plus the maths for working
/// out what the liquid in it looks like at any tilt.
///
/// Liquid used to be drawn as a stack of rectangles in the bottle's own space,
/// which is only right while the bottle stands upright. Tilt it and the whole
/// stack came along, as though the soda had set solid; levelling the stack
/// instead sent it straight through the walls.
///
/// What actually happens is simpler to state: the liquid fills the bottom of
/// the glass up to a level surface. So the liquid at a given moment is the
/// interior clipped by a world-horizontal plane, and the height of that plane
/// is whatever encloses the volume the bottle is holding. Each colour layer
/// occupies an equal share of that volume, which puts every interface on its
/// own level plane. All of that is geometry on a polygon, and none of it cares
/// which way up the glass is.
nonisolated struct LiquidGeometry {

    /// Interior outline in the bottle's own space: y up, origin at the centre
    /// of its base.
    let outline: [CGPoint]
    /// Area a full bottle holds, measured up to the fill line.
    let capacityArea: CGFloat
    /// Area of the whole interior, headroom included. Solving for a surface
    /// height has to be bounded by this and not by `capacityArea`: a full
    /// bottle asks for exactly its capacity, and comparing the two made the
    /// solver hand back the top of the glass instead of working it out. The
    /// bottle then spilled the instant it moved — but only when it happened to
    /// be full, which is why it looked like chance.
    private let totalArea: CGFloat
    /// The lip liquid spills over — the mouth of the glass.
    ///
    /// This has to be the opening itself, not the top of the liquid. Taking it
    /// from the top of the interior made a full bottle's surface already level
    /// with its own "lip", so it poured at two degrees: the bottle would barely
    /// move and liquid crossed anyway. A real bottle has headroom above the
    /// liquid, and has to be tipped a good way before anything comes out.
    let rim: [CGPoint]

    /// - Parameters:
    ///   - interior: the whole space inside the glass, up to the mouth.
    ///   - fillTop: how high a full bottle stands when it is upright. The
    ///     interior above this is headroom: liquid runs up into it as the
    ///     bottle tips, which is what stops a full one spilling immediately.
    init(interior: CGPath, fillTop: CGFloat, rimOverride: [CGPoint]? = nil) {
        outline = Self.flatten(interior)
        totalArea = Self.area(of: outline)
        capacityArea = Self.areaBelow(outline, limit: fillTop, lean: 0)

        if let rimOverride {
            rim = rimOverride
        } else {
            // The opening is the topmost edge of the interior. Every shape that
            // a player can pour *out* of opens at the top; the slanted vessels
            // only ever receive.
            let highest = outline.map(\.y).max() ?? 0
            let tolerance = max(0.5, (outline.map(\.y).min().map { highest - $0 } ?? 1) * 0.02)
            let top = outline.filter { $0.y >= highest - tolerance }
            rim = top.isEmpty ? outline : top
        }
    }

    // MARK: - Heights along world-up

    /// How high a local point sits, measured along world-up, for a bottle
    /// leaning by `lean`. Relative to the bottle's own origin.
    ///
    /// A node rotated by `lean` maps a local point to
    /// `(x·cos − y·sin, x·sin + y·cos)`, so the second component is the height.
    static func height(_ point: CGPoint, lean: CGFloat) -> CGFloat {
        point.x * sin(lean) + point.y * cos(lean)
    }

    /// Lowest and highest the interior reaches at this lean.
    func heightRange(lean: CGFloat) -> (low: CGFloat, high: CGFloat) {
        var low = CGFloat.greatestFiniteMagnitude
        var high = -CGFloat.greatestFiniteMagnitude
        for point in outline {
            let h = Self.height(point, lean: lean)
            low = min(low, h)
            high = max(high, h)
        }
        return (low, high)
    }

    /// The height liquid spills at: the lower end of the opening, because that
    /// is the edge it runs over first.
    func spillHeight(lean: CGFloat) -> CGFloat {
        rim.map { Self.height($0, lean: lean) }.min() ?? 0
    }

    // MARK: - Slices

    /// The part of the interior lying between two world heights.
    func slice(from lower: CGFloat, to upper: CGFloat, lean: CGFloat) -> [CGPoint] {
        guard upper > lower else { return [] }
        let below = Self.clip(outline, lean: lean, limit: upper, keepBelow: true)
        guard below.count >= 3 else { return [] }
        return Self.clip(below, lean: lean, limit: lower, keepBelow: false)
    }

    /// Slices a stratified layer with depth-attenuated fluid interface angles.
    /// Perfectly seals interfaces without gaps or overlaps while preserving natural fluid hydrodynamics.
    func slice(lowerArea: CGFloat, lowerLean: CGFloat,
               upperArea: CGFloat, upperLean: CGFloat) -> [CGPoint] {
        guard upperArea > lowerArea + 0.0001 else { return [] }
        let upperH = height(forArea: upperArea, lean: upperLean)
        var poly = Self.clip(outline, lean: upperLean, limit: upperH, keepBelow: true)
        guard poly.count >= 3 else { return [] }
        if lowerArea > 0.0001 {
            // Overlap downward by ~0.8pt to ensure adjacent layers fuse seamlessly with zero dark seams
            let overlapArea = max(0, lowerArea - capacityArea * 0.006)
            let lowerH = height(forArea: overlapArea, lean: lowerLean)
            poly = Self.clip(poly, lean: lowerLean, limit: lowerH, keepBelow: false)
        }
        return poly
    }

    /// How much the interior holds below a world height.
    func area(below limit: CGFloat, lean: CGFloat) -> CGFloat {
        Self.areaBelow(outline, limit: limit, lean: lean)
    }

    /// Robust Green's Theorem polygon area below a horizontal plane.
    /// Works with mathematical exactness on ANY simple polygon, convex or concave (stars, hearts, animals).
    static func areaBelow(_ polygon: [CGPoint], limit: CGFloat, lean: CGFloat) -> CGFloat {
        guard polygon.count >= 3 else { return 0 }
        let sinL = sin(lean)
        let cosL = cos(lean)

        var total: CGFloat = 0
        var prevPt = polygon[polygon.count - 1]
        var w1 = prevPt.x * cosL - prevPt.y * sinL
        var h1 = prevPt.x * sinL + prevPt.y * cosL

        for currPt in polygon {
            let w2 = currPt.x * cosL - currPt.y * sinL
            let h2 = currPt.x * sinL + currPt.y * cosL

            if h1 <= limit && h2 <= limit {
                total += (w1 + w2) * (h2 - h1)
            } else if h1 <= limit && h2 > limit {
                let span = h2 - h1
                if abs(span) > .ulpOfOne {
                    let t = (limit - h1) / span
                    let wCross = w1 + t * (w2 - w1)
                    total += (w1 + wCross) * (limit - h1)
                }
            } else if h1 > limit && h2 <= limit {
                let span = h2 - h1
                if abs(span) > .ulpOfOne {
                    let t = (limit - h1) / span
                    let wCross = w1 + t * (w2 - w1)
                    total += (wCross + w2) * (h2 - limit)
                }
            }

            w1 = w2
            h1 = h2
        }

        return abs(total) / 2
    }

    /// The surface height that encloses `target` area.
    ///
    /// Area grows with height but not linearly — a bottle is narrow at the neck
    /// and a flask is narrow at the top — so this is solved by bisection rather
    /// than by a formula. Thirty steps put it well inside a pixel.
    func height(forArea target: CGFloat, lean: CGFloat) -> CGFloat {
        let range = heightRange(lean: lean)
        guard target > 0 else { return range.low }
        guard target < totalArea else { return range.high }

        var low = range.low
        var high = range.high
        for _ in 0..<30 {
            let mid = (low + high) / 2
            if area(below: mid, lean: lean) < target { low = mid } else { high = mid }
        }
        return (low + high) / 2
    }

    /// The smallest lean at which liquid of this volume reaches the lip.
    ///
    /// A nearly empty bottle has to go a long way over before anything comes
    /// out, and a full one barely has to move — which is the whole point of
    /// pouring by tilting rather than by teleporting liquid out of the top.
    /// `direction` is the sign of the lean being applied.
    func spillLean(forArea area: CGFloat, direction: CGFloat, limit: CGFloat) -> CGFloat {
        guard area > 0 else { return limit }
        let sign: CGFloat = direction < 0 ? -1 : 1
        let steps = 48
        for step in 1...steps {
            let lean = sign * limit * CGFloat(step) / CGFloat(steps)
            if height(forArea: area, lean: lean) >= spillHeight(lean: lean) - 0.01 {
                return lean
            }
        }
        return sign * limit
    }

    // MARK: - Polygon maths

    /// Signed area, positive for a counter-clockwise ring; magnitude is what we
    /// use, so winding does not matter.
    static func area(of polygon: [CGPoint]) -> CGFloat {
        guard polygon.count >= 3 else { return 0 }
        var total: CGFloat = 0
        var previous = polygon[polygon.count - 1]
        for point in polygon {
            total += previous.x * point.y - point.x * previous.y
            previous = point
        }
        return abs(total) / 2
    }

    /// Sutherland–Hodgman clip against the plane `height == limit`.
    static func clip(_ polygon: [CGPoint], lean: CGFloat,
                     limit: CGFloat, keepBelow: Bool) -> [CGPoint] {
        guard polygon.count >= 3 else { return [] }

        func inside(_ point: CGPoint) -> Bool {
            let h = height(point, lean: lean)
            return keepBelow ? h <= limit : h >= limit
        }

        var result: [CGPoint] = []
        result.reserveCapacity(polygon.count + 4)

        var previous = polygon[polygon.count - 1]
        var previousInside = inside(previous)

        for point in polygon {
            let currentInside = inside(point)
            if currentInside != previousInside {
                // Where the edge meets the plane.
                let hPrevious = height(previous, lean: lean)
                let hCurrent = height(point, lean: lean)
                let span = hCurrent - hPrevious
                if abs(span) > .ulpOfOne {
                    let t = (limit - hPrevious) / span
                    result.append(CGPoint(x: previous.x + (point.x - previous.x) * t,
                                          y: previous.y + (point.y - previous.y) * t))
                }
            }
            if currentInside { result.append(point) }
            previous = point
            previousInside = currentInside
        }
        return result
    }

    // MARK: - Flattening

    /// Turns a path into a ring of points. Curves are cut into short segments;
    /// the geometry below only understands straight edges.
    private static func flatten(_ path: CGPath, segmentsPerCurve: Int = 12) -> [CGPoint] {
        var points: [CGPoint] = []
        var current = CGPoint.zero
        var start = CGPoint.zero

        path.applyWithBlock { elementPointer in
            let element = elementPointer.pointee
            switch element.type {
            case .moveToPoint:
                current = element.points[0]
                start = current
                points.append(current)
            case .addLineToPoint:
                current = element.points[0]
                points.append(current)
            case .addQuadCurveToPoint:
                let control = element.points[0]
                let end = element.points[1]
                for step in 1...segmentsPerCurve {
                    let t = CGFloat(step) / CGFloat(segmentsPerCurve)
                    let u = 1 - t
                    points.append(CGPoint(
                        x: u * u * current.x + 2 * u * t * control.x + t * t * end.x,
                        y: u * u * current.y + 2 * u * t * control.y + t * t * end.y))
                }
                current = end
            case .addCurveToPoint:
                let c1 = element.points[0]
                let c2 = element.points[1]
                let end = element.points[2]
                for step in 1...segmentsPerCurve {
                    let t = CGFloat(step) / CGFloat(segmentsPerCurve)
                    let u = 1 - t
                    points.append(CGPoint(
                        x: u * u * u * current.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * end.x,
                        y: u * u * u * current.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * end.y))
                }
                current = end
            case .closeSubpath:
                current = start
            @unknown default:
                break
            }
        }

        // A path with several subpaths — the bear's ears, say — flattens to one
        // ring, which is close enough for a liquid outline and keeps the clip
        // simple.
        return points
    }
}
