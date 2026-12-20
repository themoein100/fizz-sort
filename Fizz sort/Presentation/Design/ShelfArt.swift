//
//  ShelfArt.swift
//  Fizz sort
//

import SpriteKit
import UIKit

/// The wooden ledge each row of bottles stands on.
///
/// Bottles used to float in the middle of an empty backdrop with nothing to
/// say where the floor was, which is why a board never looked like a place.
/// A plank under each row gives every bottle a surface, a contact shadow and a
/// horizon — the same workbench the home artwork shows.
enum ShelfArt {

    private struct Key: Hashable {
        let width: Int
        let height: Int
    }

    private static var cache: [Key: SKTexture] = [:]

    /// Wood tones, warm enough to sit under the pack's red-and-gold furniture.
    private enum Wood {
        static let top = UIColor(red: 0.80, green: 0.58, blue: 0.33, alpha: 1)
        static let face = UIColor(red: 0.55, green: 0.35, blue: 0.19, alpha: 1)
        static let faceDark = UIColor(red: 0.38, green: 0.22, blue: 0.11, alpha: 1)
        static let edge = UIColor(red: 0.24, green: 0.13, blue: 0.06, alpha: 1)
        static let grain = UIColor(red: 0.32, green: 0.18, blue: 0.08, alpha: 0.55)
    }

    /// A plank drawn to fill `width` × `height`, with the top surface — the bit
    /// the bottles stand on — along the top edge.
    static func texture(width: CGFloat, height: CGFloat) -> SKTexture {
        let key = Key(width: Int(width.rounded()), height: Int(height.rounded()))
        if let cached = cache[key] { return cached }

        let size = CGSize(width: max(8, width), height: max(6, height))
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let cg = context.cgContext
            let corner = min(size.height * 0.34, size.width * 0.03)
            let body = CGRect(origin: .zero, size: size).insetBy(dx: 0, dy: 0)
            let plank = UIBezierPath(roundedRect: body, cornerRadius: corner).cgPath

            // Front face: lighter along the top surface, dark under the lip.
            cg.saveGState()
            cg.addPath(plank)
            cg.clip()
            let colors = [Wood.top.cgColor, Wood.face.cgColor, Wood.faceDark.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: colors, locations: [0, 0.34, 1]) {
                cg.drawLinearGradient(gradient,
                                      start: CGPoint(x: 0, y: 0),
                                      end: CGPoint(x: 0, y: size.height),
                                      options: [])
            }

            // The lit top surface, a narrow band along the very top.
            cg.setFillColor(UIColor(white: 1, alpha: 0.22).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.16))

            // Grain: long, low-contrast strokes that follow the plank.
            cg.setLineCap(.round)
            cg.setStrokeColor(Wood.grain.cgColor)
            let grainCount = 4
            for index in 0..<grainCount {
                let t = CGFloat(index + 1) / CGFloat(grainCount + 1)
                let y = size.height * (0.22 + t * 0.66)
                let inset = size.width * CGFloat(0.04 + 0.05 * Double((index % 3)))
                let path = CGMutablePath()
                path.move(to: CGPoint(x: inset, y: y))
                path.addQuadCurve(to: CGPoint(x: size.width - inset, y: y),
                                  control: CGPoint(x: size.width / 2,
                                                   y: y + (index.isMultiple(of: 2) ? -1 : 1) * size.height * 0.06))
                cg.addPath(path)
                cg.setLineWidth(max(0.8, size.height * 0.035))
                cg.strokePath()
            }
            cg.restoreGState()

            // A dark keyline all the way round keeps the plank readable on any
            // backdrop, light or dark.
            cg.addPath(plank)
            cg.setStrokeColor(Wood.edge.withAlphaComponent(0.9).cgColor)
            cg.setLineWidth(max(1.2, size.height * 0.06))
            cg.strokePath()
        }

        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        cache[key] = texture
        return texture
    }

    /// The soft dark patch where a bottle meets the wood.
    static func contactShadow(width: CGFloat) -> SKShapeNode {
        let shadow = SKShapeNode(ellipseOf: CGSize(width: width * 0.80, height: min(width * 0.20, 14)))
        shadow.fillColor = SKColor(white: 0, alpha: 0.24)
        shadow.strokeColor = .clear
        shadow.zPosition = 1
        return shadow
    }

    private static var bracketCache: [Int: SKTexture] = [:]

    /// Architectural wall brackets that anchor shelves to the background wall,
    /// giving the room physical realism and eliminating the floating plank feel.
    static func bracketTexture(height h: CGFloat, flipped: Bool = false) -> SKTexture {
        let clampedH = max(18, min(48, Int(h.rounded())))
        let cacheKey = clampedH * (flipped ? -1 : 1)
        if let cached = bracketCache[cacheKey] { return cached }

        let w = CGFloat(clampedH) * 0.68
        let size = CGSize(width: w, height: CGFloat(clampedH))
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            if flipped {
                cg.translateBy(x: w, y: 0)
                cg.scaleBy(x: -1, y: 1)
            }

            // Scrolled classical wall bracket silhouette
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: w * 0.88, y: 0))
            path.addQuadCurve(to: CGPoint(x: w * 0.72, y: size.height * 0.32),
                              control: CGPoint(x: w * 0.84, y: size.height * 0.16))
            path.addCurve(to: CGPoint(x: w * 0.18, y: size.height * 0.92),
                          control1: CGPoint(x: w * 0.35, y: size.height * 0.48),
                          control2: CGPoint(x: w * 0.42, y: size.height * 0.78))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            path.closeSubpath()

            // Bracket body: dark wrought iron / carved antique walnut
            cg.saveGState()
            cg.addPath(path)
            cg.clip()
            let colors = [Wood.faceDark.cgColor, Wood.edge.cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: colors, locations: [0, 1]) {
                cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0),
                                      end: CGPoint(x: w, y: size.height), options: [])
            }

            // Brass mounting rivet / stud
            let rivetR = max(1.5, w * 0.12)
            cg.setFillColor(UIColor(red: 0.92, green: 0.76, blue: 0.35, alpha: 0.85).cgColor)
            cg.fillEllipse(in: CGRect(x: w * 0.22 - rivetR, y: size.height * 0.18 - rivetR,
                                      width: rivetR * 2, height: rivetR * 2))
            cg.restoreGState()

            cg.addPath(path)
            cg.setStrokeColor(Wood.edge.cgColor)
            cg.setLineWidth(1.0)
            cg.strokePath()
        }

        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        bracketCache[cacheKey] = texture
        return texture
    }

    private static var workbenchCache: [Int: SKTexture] = [:]

    /// Warm alchemical laboratory countertop that anchors the bottom screen above HUD controls.
    static func workbenchTexture(width w: CGFloat, height h: CGFloat) -> SKTexture {
        let key = Int(w.rounded())
        if let cached = workbenchCache[key] { return cached }

        let size = CGSize(width: max(100, w), height: max(14, h))
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let rect = CGRect(origin: .zero, size: size)

            // Warm rich walnut/oak table slab
            let colors = [
                UIColor(red: 0.45, green: 0.28, blue: 0.15, alpha: 0.95).cgColor,
                UIColor(red: 0.28, green: 0.16, blue: 0.08, alpha: 0.98).cgColor,
                UIColor(red: 0.18, green: 0.10, blue: 0.05, alpha: 1.00).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: colors, locations: [0, 0.45, 1.0]) {
                cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0),
                                      end: CGPoint(x: 0, y: size.height), options: [])
            }

            // Polished brass / golden bevel trim on top edge
            cg.setFillColor(UIColor(red: 0.95, green: 0.78, blue: 0.38, alpha: 0.55).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: size.width, height: 1.5))

            // Subtle wood grain lines across table
            cg.setStrokeColor(UIColor(red: 0.22, green: 0.12, blue: 0.06, alpha: 0.40).cgColor)
            cg.setLineWidth(1.0)
            for i in 1...3 {
                let y = CGFloat(i) * (size.height / 4.0)
                cg.move(to: CGPoint(x: 0, y: y))
                cg.addLine(to: CGPoint(x: size.width, y: y))
                cg.strokePath()
            }
        }

        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        workbenchCache[key] = texture
        return texture
    }
}
