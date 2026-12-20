//
//  ButtonNode.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

/// A round storybook button cut from the GUI pack.
///
/// Buttons the pack draws (settings, home, gift, …) use their own artwork; the
/// ones it does not (undo, hint, restart) stamp a gold symbol onto the pack's
/// empty plate, so a row of them still reads as one set.
final class ButtonNode: SKNode {

    enum Face {
        /// A finished button from the pack, named as in `UIArt`.
        case art(String)
        /// The empty plate with an SF Symbol stamped on it.
        case symbol(String)
    }

    let action: () -> Void
    private let plate: SKSpriteNode
    private let captionNode: SKNode?
    private let diameter: CGFloat
    /// The price tag's number, kept so it can turn red when the purse is short.
    private var priceLabel: SKLabelNode?

    /// Greyed out and unresponsive.
    var isEnabled: Bool = true {
        didSet {
            alpha = isEnabled ? 1.0 : 0.38
        }
    }

    enum Badge {
        case count(Int)
        case price(Int)
    }

    init(face: Face, caption: String = "", diameter: CGFloat,
         badge: Badge? = nil, action: @escaping () -> Void) {
        self.action = action
        self.diameter = diameter

        switch face {
        case .art(let name):
            plate = UIArt.sprite(name, side: diameter)
        case .symbol:
            plate = UIArt.sprite(UIArt.plate, side: diameter)
        }

        captionNode = caption.isEmpty ? nil : UIArt.caption(caption, fontSize: max(9, diameter * 0.20))

        super.init()

        isUserInteractionEnabled = false   // the scene routes touches
        // The view renders with `ignoresSiblingOrder`, so the plate, the symbol
        // and the caption each need their own z position.
        plate.zPosition = 0
        addChild(plate)

        if case .symbol(let symbol) = face {
            let glyph = UIArt.glyph(symbol: symbol, side: diameter * 0.56)
            glyph.zPosition = 1
            addChild(glyph)
        }

        if let captionNode {
            // Below the plate rather than on it: the plates are round, and a
            // word laid across one loses to the artwork underneath.
            captionNode.position = CGPoint(x: 0, y: -diameter * 0.62)
            captionNode.zPosition = 2
            addChild(captionNode)
        }

        if let badge {
            addChild(makeBadgeNode(badge))
        }
    }

    required init?(coder: NSCoder) {
        fatalError("ButtonNode is created in code")
    }

    private func makeBadgeNode(_ badge: Badge) -> SKNode {
        switch badge {
        case .count(let count):
            let container = SKNode()
            let disc = UIArt.sprite(UIArt.plate, side: diameter * 0.42)
            disc.zPosition = 0
            container.addChild(disc)
            let label = SKLabelNode(fontNamed: Theme.Font.display)
            label.text = "\(count)"
            label.fontSize = diameter * 0.22
            label.fontColor = UIArt.Ink.cream
            label.verticalAlignmentMode = .center
            label.zPosition = 1
            container.addChild(label)
            container.position = CGPoint(x: diameter * 0.36, y: -diameter * 0.34)
            container.zPosition = 3
            return container

        case .price(let cost):
            // Sleek Fantasy-themed price badge attached to the button top rim:
            // shows [🪙 3] cleanly without negative signs, perfectly centered.
            let container = SKNode()
            let height = max(18, diameter * 0.36)
            let fs = height * 0.64
            let coinSide = height * 0.78
            let gap = height * 0.16

            let label = SKLabelNode(fontNamed: Theme.Font.display)
            label.text = "\(cost)"
            label.fontSize = fs
            label.fontColor = UIArt.Ink.gold
            label.horizontalAlignmentMode = .left
            label.verticalAlignmentMode = .center
            label.zPosition = 2

            let contentW = coinSide + gap + label.frame.width
            let width = max(diameter * 0.68, contentW + height * 0.60)

            let pill = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: height / 2)
            pill.fillColor = Theme.ink.withAlphaComponent(0.92)
            pill.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.70)
            pill.lineWidth = 1.3
            pill.zPosition = 0
            container.addChild(pill)

            let coin = UIArt.sprite(UIArt.coin, side: coinSide)
            coin.position = CGPoint(x: -contentW / 2 + coinSide / 2, y: 0)
            coin.zPosition = 2
            container.addChild(coin)

            label.position = CGPoint(x: -contentW / 2 + coinSide + gap, y: 0)
            container.addChild(label)
            priceLabel = label

            container.position = CGPoint(x: 0, y: diameter * 0.54)
            container.zPosition = 3
            return container
        }
    }

    /// Colours the price tag by whether the player can pay it.
    ///
    /// The button stays live either way: pressing one you cannot afford is how
    /// you find out what it costs and how to earn it, so it opens the card
    /// rather than doing nothing.
    func setAffordable(_ affordable: Bool) {
        priceLabel?.fontColor = affordable
            ? UIArt.Ink.gold
            : SKColor(red: 1.0, green: 0.42, blue: 0.36, alpha: 1.0)
    }

    /// True when `point`, in this node's parent's coordinates, is on the button.
    func contains(scenePoint point: CGPoint) -> Bool {
        guard isEnabled else { return false }
        let local = CGPoint(x: point.x - position.x, y: point.y - position.y)
        return hypot(local.x, local.y) <= diameter * 0.58
    }

    func flash() {
        // Sound and haptics live here rather than at each call site: every
        // button in the game is pressed through `flash()`, so this is the one
        // place that makes the whole interface answer back. Both respect their
        // own switch in Settings.
        AudioService.shared.play(.tap)
        UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred(intensity: 0.7)

        removeAction(forKey: "press")
        run(.sequence([
            .scale(to: 0.90, duration: 0.06),
            .scale(to: 1.06, duration: 0.08),
            .scale(to: 1.0, duration: 0.08)
        ]), withKey: "press")
    }
}
