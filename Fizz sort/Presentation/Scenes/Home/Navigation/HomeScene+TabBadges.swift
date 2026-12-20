//
//  HomeScene+TabBadges.swift
//  Fizz sort
//

import SpriteKit

extension HomeScene {

    // MARK: - Tab badges

    /// One pack button per tab, in tab order.
    static let tabIcons = [
        UIArt.potionRed,  // master
        UIArt.home,       // worlds
        UIArt.play,       // play
        UIArt.trophy,     // stats
        UIArt.settings    // settings
    ]

    static let tabTitles = ["MASTER", "WORLDS", "PLAY", "STATS", "SETTINGS"]

    func makeTabBadgeNode(for tabIndex: Int, isSelected: Bool) -> SKNode {
        let container = SKNode()
        guard Self.tabIcons.indices.contains(tabIndex) else { return container }

        let side: CGFloat = isSelected ? 50 : 44

        // A dark disc under the artwork seats it on the bar, and a warm glow on
        // the selected one carries the eye to the tab you are actually on.
        let seat = SKShapeNode(circleOfRadius: side * 0.52)
        seat.fillColor = SKColor(white: 0, alpha: isSelected ? 0.22 : 0.16)
        seat.strokeColor = isSelected
            ? UIArt.Ink.gold.withAlphaComponent(0.75)
            : SKColor(white: 1, alpha: 0.10)
        seat.lineWidth = isSelected ? 2 : 1
        seat.position = CGPoint(x: 0, y: -1)
        seat.zPosition = 0
        container.addChild(seat)

        // The slices are square and evenly padded, so every tab icon can share
        // one size and still look optically equal.
        let icon = UIArt.sprite(Self.tabIcons[tabIndex], side: side)
        icon.alpha = isSelected ? 1.0 : 0.92
        icon.zPosition = 1
        container.addChild(icon)
        return container
    }
}
