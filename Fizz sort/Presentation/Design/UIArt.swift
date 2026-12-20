//
//  UIArt.swift
//  Fizz sort
//

import SpriteKit
import UIKit

/// The storybook sprite pack the app is skinned with.
///
/// Every sprite is drawn by `Tools/draw_ui_sprites.py` into a square texture
/// with the same padding, so any two of them line up at the same nominal size
/// without per-icon nudging. Names live here rather than as string literals at
/// the call sites, which is what let the old tab bar drift into five icons at
/// five different optical sizes.
enum UIArt {

    // MARK: - Sprites

    static let plate = "ui_btn_blank"
    static let play = "ui_btn_play"
    static let settings = "ui_btn_settings"
    static let home = "ui_btn_home"
    static let gift = "ui_btn_gift"
    static let trophy = "ui_btn_trophy"
    static let scroll = "ui_btn_scroll"
    static let close = "ui_btn_close"
    static let arrowLeft = "ui_arrow_left"
    static let arrowRight = "ui_arrow_right"
    /// Panels are dark cards in the Theme palette, so labels on them read
    /// cream, not deep red.
    static let panel = "ui_panel_square"
    static let panelTall = "ui_panel_tall"
    static let coin = "ui_coin"
    static let coinStack = "ui_coin_stack"
    static let gem = "ui_gem"
    static let lock = "ui_lock"
    static let potionRed = "ui_potion_red"
    static let potionTeal = "ui_potion_teal"

    /// Cream, gold and deep red taken from the pack itself, so labels drawn in
    /// code sit on the artwork instead of beside it.
    enum Ink {
        static let cream = SKColor(red: 0.98, green: 0.91, blue: 0.72, alpha: 1)
        static let gold = SKColor(red: 0.93, green: 0.75, blue: 0.33, alpha: 1)
        static let deepRed = SKColor(red: 0.36, green: 0.05, blue: 0.09, alpha: 1)
        static let parchment = SKColor(red: 0.97, green: 0.85, blue: 0.60, alpha: 1)
    }

    // MARK: - Nodes

    /// A pack sprite at a given square size. The slices are already square and
    /// evenly padded, so this is all the sizing any icon needs.
    static func sprite(_ name: String, side: CGFloat) -> SKSpriteNode {
        let node = SKSpriteNode(imageNamed: name)
        node.size = CGSize(width: side, height: side)
        return node
    }

    /// A number with the pack's coin beside it, laid out left to right and
    /// centred on the node's origin.
    ///
    /// The 🪙 emoji is what this replaces: at the sizes the HUD wants, and in
    /// the display face the rest of the game is set in, it renders as a flat
    /// grey disc that reads as anything but a coin. The pack ships the real
    /// article, so the counters use it.
    static func coinAmount(_ text: String,
                           fontSize: CGFloat,
                           color: SKColor = Ink.gold) -> SKNode {
        let row = SKNode()

        let label = SKLabelNode(fontNamed: Theme.Font.display)
        label.text = text
        label.fontSize = fontSize
        label.fontColor = color
        label.horizontalAlignmentMode = .left
        label.verticalAlignmentMode = .center
        label.zPosition = 1

        let side = fontSize * 1.25
        let gap = fontSize * 0.22
        let width = side + gap + label.frame.width

        let coinSprite = sprite(coin, side: side)
        coinSprite.position = CGPoint(x: -width / 2 + side / 2, y: 0)
        coinSprite.zPosition = 1
        row.addChild(coinSprite)

        label.position = CGPoint(x: -width / 2 + side + gap, y: 0)
        row.addChild(label)

        return row
    }

    /// A row of heart sprites using the pack's gem (red flower) icon.
    ///
    /// Filled slots show vibrant red gems; empty slots show clean crystal socket frames.
    static func heartsRow(count: Int, max: Int, side: CGFloat) -> SKNode {
        let row = SKNode()
        let gap: CGFloat = side * 0.18
        let totalWidth = side * CGFloat(max) + gap * CGFloat(max - 1)

        for i in 0..<max {
            let cx = -totalWidth / 2 + side / 2 + CGFloat(i) * (side + gap)
            let slot = SKNode()
            slot.position = CGPoint(x: cx, y: 0)

            if i < count {
                // Active vibrant red heart gem
                let heart = sprite(gem, side: side)
                heart.zPosition = 1
                slot.addChild(heart)
            } else {
                // Clean empty crystal socket frame
                let socket = SKShapeNode(circleOfRadius: side * 0.42)
                socket.fillColor = Theme.surface.withAlphaComponent(0.70)
                socket.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.40)
                socket.lineWidth = 1.2
                socket.zPosition = 0
                slot.addChild(socket)

                let emptyIcon = glyph(symbol: "heart", side: side * 0.65)
                emptyIcon.alpha = 0.40
                emptyIcon.zPosition = 1
                slot.addChild(emptyIcon)
            }

            row.addChild(slot)
        }
        return row
    }

    /// Renders a crisp, glossy, 3D cartoon star in the game's fantasy GUI style.
    static func starNode(size: CGFloat, filled: Bool) -> SKNode {
        let container = SKNode()
        let r = size * 0.50
        let path = starPath(radius: r)

        if filled {
            // 1. Soft gold halo glow
            let glow = SKShapeNode(path: path)
            glow.fillColor = SKColor(red: 1.0, green: 0.85, blue: 0.25, alpha: 0.35)
            glow.strokeColor = .clear
            glow.setScale(1.22)
            glow.zPosition = 0
            container.addChild(glow)

            // 2. Main golden star body with warm gradient feel
            let star = SKShapeNode(path: path)
            star.fillColor = SKColor(red: 1.0, green: 0.82, blue: 0.18, alpha: 1.0)
            star.strokeColor = SKColor(red: 0.68, green: 0.42, blue: 0.06, alpha: 1.0)
            star.lineWidth = max(1.5, size * 0.04)
            star.zPosition = 1
            container.addChild(star)

            // 3. Inner specular top shine
            let shinePath = CGMutablePath()
            let topY = r * 0.90
            let inY  = r * 0.15
            shinePath.move(to: CGPoint(x: 0, y: topY))
            shinePath.addLine(to: CGPoint(x: r * 0.28, y: inY))
            shinePath.addLine(to: CGPoint(x: -r * 0.28, y: inY))
            shinePath.closeSubpath()

            let shine = SKShapeNode(path: shinePath)
            shine.fillColor = SKColor.white.withAlphaComponent(0.55)
            shine.strokeColor = .clear
            shine.zPosition = 2
            container.addChild(shine)
        } else {
            // Unfilled slot: elegant dark translucent silhouette
            let star = SKShapeNode(path: path)
            star.fillColor = Theme.ink.withAlphaComponent(0.65)
            star.strokeColor = SKColor(white: 1.0, alpha: 0.25)
            star.lineWidth = max(1.2, size * 0.035)
            star.zPosition = 1
            container.addChild(star)
        }

        return container
    }

    /// Generates a standard symmetrical 5-pointed star path.
    private static func starPath(radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let points = 5
        let innerRadius = radius * 0.42
        let step = .pi / CGFloat(points)
        var angle: CGFloat = -.pi / 2

        path.move(to: CGPoint(x: radius * cos(angle), y: -radius * sin(angle)))
        for _ in 0..<points {
            angle += step
            path.addLine(to: CGPoint(x: innerRadius * cos(angle), y: -innerRadius * sin(angle)))
            angle += step
            path.addLine(to: CGPoint(x: radius * cos(angle), y: -radius * sin(angle)))
        }
        path.closeSubpath()
        return path
    }

    /// A gold, dark-edged symbol to stamp on `plate` for actions the pack has
    /// no artwork for, drawn to match the outlined gold symbols it does ship.
    static func glyph(symbol: String, side: CGFloat) -> SKSpriteNode {
        let node = SKSpriteNode(texture: glyphTexture(symbol: symbol, side: side))
        node.size = CGSize(width: side, height: side)
        return node
    }

    private static var glyphCache: [String: SKTexture] = [:]

    private static func glyphTexture(symbol: String, side: CGFloat) -> SKTexture {
        let pointSize = (side * 2).rounded()
        let key = "\(symbol)@\(pointSize)"
        if let cached = glyphCache[key] { return cached }

        let configuration = UIImage.SymbolConfiguration(pointSize: pointSize * 0.72, weight: .black)
        let base = UIImage(systemName: symbol, withConfiguration: configuration) ?? UIImage()
        let edge = max(2, pointSize * 0.035)
        let canvas = CGSize(width: pointSize, height: pointSize)

        let image = UIGraphicsImageRenderer(size: canvas).image { _ in
            let origin = CGPoint(x: (canvas.width - base.size.width) / 2,
                                 y: (canvas.height - base.size.height) / 2)
            // Eight offset copies make the dark keyline the pack draws around
            // every gold symbol; a shadow alone reads as a drop shadow instead.
            let outline = base.withTintColor(Ink.deepRed, renderingMode: .alwaysOriginal)
            for angle in stride(from: 0.0, to: 2 * Double.pi, by: Double.pi / 4) {
                outline.draw(at: CGPoint(x: origin.x + edge * cos(angle),
                                         y: origin.y + edge * sin(angle)))
            }
            base.withTintColor(Ink.cream, renderingMode: .alwaysOriginal).draw(at: origin)
        }

        let texture = SKTexture(image: image)
        glyphCache[key] = texture
        return texture
    }

    /// A caption on its own deep-red plate, for captions that have to sit on
    /// bright artwork where the plain keyline is not enough.
    static func captionPill(_ text: String, fontSize: CGFloat) -> SKNode {
        let label = SKLabelNode(fontNamed: Theme.Font.display)
        label.text = text
        label.fontSize = fontSize
        label.fontColor = Ink.cream
        label.verticalAlignmentMode = .center
        label.zPosition = 1

        let height = fontSize * 2.0
        let pill = SKShapeNode(rectOf: CGSize(width: label.frame.width + fontSize * 2.2, height: height),
                               cornerRadius: height / 2)
        pill.fillColor = Ink.deepRed.withAlphaComponent(0.86)
        pill.strokeColor = Ink.gold.withAlphaComponent(0.9)
        pill.lineWidth = 1.6
        pill.zPosition = 0
        pill.addChild(label)
        return pill
    }

    /// Caption under a button: cream on a dark keyline, legible on both the
    /// bright home artwork and the dark game backdrop.
    ///
    /// The view renders with `ignoresSiblingOrder`, so the keyline and the face
    /// need explicit z positions; left equal, SpriteKit is free to batch the
    /// dark copy on top and the caption reads as a smudge.
    static func caption(_ text: String, fontSize: CGFloat, color: SKColor = Ink.cream) -> SKNode {
        let node = SKNode()
        let shadow = SKLabelNode(fontNamed: Theme.Font.display)
        shadow.text = text
        shadow.fontSize = fontSize
        shadow.fontColor = Ink.deepRed
        shadow.verticalAlignmentMode = .center
        shadow.position = CGPoint(x: 0, y: -1.2)
        shadow.zPosition = 0
        node.addChild(shadow)

        let label = SKLabelNode(fontNamed: Theme.Font.display)
        label.text = text
        label.fontSize = fontSize
        label.fontColor = color
        label.verticalAlignmentMode = .center
        label.zPosition = 1
        node.addChild(label)
        return node
    }
}
