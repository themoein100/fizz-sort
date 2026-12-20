//
//  SVGPathParser.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import CoreGraphics
import Foundation

nonisolated enum SVGPathParser {

    /// Parses a path definition. Returns `nil` if the string is malformed.
    static func path(fromPathData data: String) -> CGPath? {
        var scanner = TokenScanner(data)
        let path = CGMutablePath()

        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        /// Reflection anchors for the S/T shorthands.
        var lastCubicControl: CGPoint?
        var lastQuadControl: CGPoint?
        var command: Character?

        while true {
            if let next = scanner.peekCommand() {
                command = next
                scanner.advance()
            } else if scanner.isAtEnd {
                break
            } else if command == nil {
                return nil                      // numbers before any command
            } else if command == "M" {
                command = "L"                   // repeated moves become lines
            } else if command == "m" {
                command = "l"
            }

            guard let verb = command else { break }
            let relative = verb.isLowercase
            let base = relative ? current : .zero

            func point() -> CGPoint? {
                guard let x = scanner.nextNumber(), let y = scanner.nextNumber() else { return nil }
                return CGPoint(x: base.x + x, y: base.y + y)
            }

            switch Character(verb.uppercased()) {
            case "M":
                guard let target = point() else { return nil }
                path.move(to: target)
                current = target
                subpathStart = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "L":
                guard let target = point() else { return nil }
                path.addLine(to: target)
                current = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "H":
                guard let x = scanner.nextNumber() else { return nil }
                current = CGPoint(x: (relative ? current.x : 0) + x, y: current.y)
                path.addLine(to: current)
                lastCubicControl = nil
                lastQuadControl = nil

            case "V":
                guard let y = scanner.nextNumber() else { return nil }
                current = CGPoint(x: current.x, y: (relative ? current.y : 0) + y)
                path.addLine(to: current)
                lastCubicControl = nil
                lastQuadControl = nil

            case "C":
                guard let c1 = point(), let c2 = point(), let target = point() else { return nil }
                path.addCurve(to: target, control1: c1, control2: c2)
                current = target
                lastCubicControl = c2
                lastQuadControl = nil

            case "S":
                guard let c2 = point(), let target = point() else { return nil }
                let c1 = reflect(lastCubicControl, around: current)
                path.addCurve(to: target, control1: c1, control2: c2)
                current = target
                lastCubicControl = c2
                lastQuadControl = nil

            case "Q":
                guard let control = point(), let target = point() else { return nil }
                path.addQuadCurve(to: target, control: control)
                current = target
                lastQuadControl = control
                lastCubicControl = nil

            case "T":
                guard let target = point() else { return nil }
                let control = reflect(lastQuadControl, around: current)
                path.addQuadCurve(to: target, control: control)
                current = target
                lastQuadControl = control
                lastCubicControl = nil

            case "A":
                guard let rx = scanner.nextNumber(), let ry = scanner.nextNumber(),
                      let rotation = scanner.nextNumber(),
                      let largeArc = scanner.nextFlag(), let sweep = scanner.nextFlag(),
                      let target = point() else { return nil }
                appendArc(to: path, from: current, to: target,
                          rx: rx, ry: ry, rotationDegrees: rotation,
                          largeArc: largeArc, sweep: sweep)
                current = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "Z":
                path.closeSubpath()
                current = subpathStart
                lastCubicControl = nil
                lastQuadControl = nil

            default:
                return nil
            }

            if scanner.isAtEnd { break }
        }

        return path.isEmpty ? nil : path.copy()
    }

    private static func reflect(_ control: CGPoint?, around point: CGPoint) -> CGPoint {
        // With no previous curve the spec says the control point is the current
        // point, which degrades the curve to a line, exactly what we want.
        guard let control else { return point }
        return CGPoint(x: 2 * point.x - control.x, y: 2 * point.y - control.y)
    }

    /// Converts an SVG elliptical arc into cubic segments, following the
    /// endpoint-to-centre parameterisation from the SVG specification.
    private static func appendArc(to path: CGMutablePath, from start: CGPoint, to end: CGPoint,
                                  rx: CGFloat, ry: CGFloat, rotationDegrees: CGFloat,
                                  largeArc: Bool, sweep: Bool) {
        if start == end { return }

        var rx = abs(rx), ry = abs(ry)
        if rx == 0 || ry == 0 {
            path.addLine(to: end)
            return
        }

        let phi = rotationDegrees * .pi / 180
        let cosPhi = cos(phi), sinPhi = sin(phi)

        let dx2 = (start.x - end.x) / 2, dy2 = (start.y - end.y) / 2
        let x1p = cosPhi * dx2 + sinPhi * dy2
        let y1p = -sinPhi * dx2 + cosPhi * dy2

        // Scale the radii up if they are too small to span the two endpoints.
        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1 {
            let scale = sqrt(lambda)
            rx *= scale
            ry *= scale
        }

        let numerator = max(0, rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p)
        let denominator = rx * rx * y1p * y1p + ry * ry * x1p * x1p
        var coefficient = denominator == 0 ? 0 : sqrt(numerator / denominator)
        if largeArc == sweep { coefficient = -coefficient }

        let cxp = coefficient * rx * y1p / ry
        let cyp = -coefficient * ry * x1p / rx
        let centre = CGPoint(x: cosPhi * cxp - sinPhi * cyp + (start.x + end.x) / 2,
                             y: sinPhi * cxp + cosPhi * cyp + (start.y + end.y) / 2)

        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            let dot = ux * vx + uy * vy
            let len = sqrt(ux * ux + uy * uy) * sqrt(vx * vx + vy * vy)
            guard len > 0 else { return 0 }
            let value = acos(min(1, max(-1, dot / len)))
            return (ux * vy - uy * vx < 0) ? -value : value
        }

        let startAngle = angle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
        var sweepAngle = angle((x1p - cxp) / rx, (y1p - cyp) / ry,
                               (-x1p - cxp) / rx, (-y1p - cyp) / ry)
        if !sweep && sweepAngle > 0 { sweepAngle -= 2 * .pi }
        if sweep && sweepAngle < 0 { sweepAngle += 2 * .pi }

        // A cubic approximates at most 90 degrees of an ellipse well.
        let segments = max(1, Int(ceil(abs(sweepAngle) / (.pi / 2))))
        let delta = sweepAngle / CGFloat(segments)
        let alpha = 4.0 / 3.0 * tan(delta / 4)

        var theta = startAngle
        for _ in 0..<segments {
            let next = theta + delta

            func onArc(_ t: CGFloat) -> CGPoint {
                let x = rx * cos(t), y = ry * sin(t)
                return CGPoint(x: cosPhi * x - sinPhi * y + centre.x,
                               y: sinPhi * x + cosPhi * y + centre.y)
            }
            func derivative(_ t: CGFloat) -> CGPoint {
                let x = -rx * sin(t), y = ry * cos(t)
                return CGPoint(x: cosPhi * x - sinPhi * y, y: sinPhi * x + cosPhi * y)
            }

            let p1 = onArc(theta), p2 = onArc(next)
            let d1 = derivative(theta), d2 = derivative(next)
            path.addCurve(to: p2,
                          control1: CGPoint(x: p1.x + alpha * d1.x, y: p1.y + alpha * d1.y),
                          control2: CGPoint(x: p2.x - alpha * d2.x, y: p2.y - alpha * d2.y))
            theta = next
        }
    }
}

/// Walks the characters of a path definition handing back commands, numbers and
/// arc flags. SVG lets numbers run together (`1-2.5.3`), so this cannot simply
/// split on whitespace.
/// Runs on the networking thread, so it must not pick up main-actor isolation.
nonisolated private struct TokenScanner {
    private let characters: [Character]
    private var index: Int = 0

    init(_ string: String) {
        characters = Array(string)
    }

    var isAtEnd: Bool {
        var probe = index
        while probe < characters.count, characters[probe].isSeparator { probe += 1 }
        return probe >= characters.count
    }

    mutating func advance() {
        index += 1
    }

    /// The command letter at the cursor, if there is one. Does not consume.
    mutating func peekCommand() -> Character? {
        skipSeparators()
        guard index < characters.count else { return nil }
        let character = characters[index]
        return "MmLlHhVvCcSsQqTtAaZz".contains(character) ? character : nil
    }

    mutating func nextNumber() -> CGFloat? {
        skipSeparators()
        var text = ""
        if index < characters.count, characters[index] == "-" || characters[index] == "+" {
            text.append(characters[index])
            index += 1
        }
        var sawDot = false
        while index < characters.count {
            let character = characters[index]
            if character.isNumber {
                text.append(character)
            } else if character == "." && !sawDot {
                sawDot = true
                text.append(character)
            } else if character == "e" || character == "E" {
                text.append(character)
                index += 1
                if index < characters.count, characters[index] == "-" || characters[index] == "+" {
                    text.append(characters[index])
                    index += 1
                }
                continue
            } else {
                break
            }
            index += 1
        }
        guard let value = Double(text) else { return nil }
        return CGFloat(value)
    }

    /// Arc flags are a single character and may be packed against what follows.
    mutating func nextFlag() -> Bool? {
        skipSeparators()
        guard index < characters.count else { return nil }
        let character = characters[index]
        guard character == "0" || character == "1" else { return nil }
        index += 1
        return character == "1"
    }

    private mutating func skipSeparators() {
        while index < characters.count, characters[index].isSeparator { index += 1 }
    }
}

nonisolated private extension Character {
    var isSeparator: Bool {
        self == "," || isWhitespace
    }
}
