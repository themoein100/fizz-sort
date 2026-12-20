//
//  HomeScene+UIStyle.swift
//  Fizz sort
//

import SpriteKit

extension HomeScene {

    /// Adds a bright tab-specific illustration. Each page owns its backdrop,
    /// so it scrolls with the page strip rather than peeking into a neighbour.
    func addTabArtwork(named imageName: String, to target: SKNode) {
        let artwork = SKSpriteNode(imageNamed: imageName)
        // The artwork belongs to the page, not the navigation. Giving it the
        // exact content height prevents the tab bar from covering its lower
        // illustration on short phones.
        let contentHeight = size.height - tabBarHeight
        artwork.size = CGSize(width: size.width, height: contentHeight)
        artwork.position = CGPoint(x: size.width / 2,
                                   y: tabBarHeight + contentHeight / 2)
        artwork.zPosition = -30
        artwork.alpha = 1
        target.addChild(artwork)
    }

    /// Shared visual language for the Home tabs: layered aquatic cards with a
    /// thin, high-contrast edge that remains readable over the live backdrop.
    func makeHomeCard(size: CGSize, cornerRadius: CGFloat = 22, accent: SKColor? = nil) -> SKShapeNode {
        let card = SKShapeNode(rectOf: size, cornerRadius: cornerRadius)
        card.fillColor = Theme.surface
        card.strokeColor = (accent ?? Theme.outline).withAlphaComponent(0.72)
        card.lineWidth = 1.4
        return card
    }

    /// Header for a Home tab.
    ///
    /// Every tab sits on its own bright illustration, and white-on-bright is
    /// what made these titles vanish into the artwork — the aqua eyebrow worst
    /// of all. Both lines are now cream over a dark keyline, which holds up on
    /// a white tile and on a deep-blue one alike.
    func addHomeHeader(title: String, eyebrow: String, icon: String, to target: SKNode) -> CGFloat {
        let topY = safeTop

        let titleNode = UIArt.caption(title.uppercased(), fontSize: min(27, size.width * 0.068))
        titleNode.position = CGPoint(x: size.width / 2, y: topY - 16)
        titleNode.zPosition = 3
        target.addChild(titleNode)

        let eyebrowNode = UIArt.caption("\(icon)  \(eyebrow.uppercased())", fontSize: min(10.5, size.width * 0.028))
        eyebrowNode.position = CGPoint(x: size.width / 2, y: topY - 38)
        eyebrowNode.zPosition = 3
        target.addChild(eyebrowNode)

        return topY - 66
    }

    /// A small status pill. `icon` names a `UIArt` sprite that rides inside the
    /// pill's left end, with the text shifted clear of it.
    func addHomePill(text: String, color: SKColor, position: CGPoint, icon: String? = nil, in target: SKNode) {
        let label = SKLabelNode(fontNamed: Theme.Font.display)
        label.text = text
        label.fontSize = 11
        label.verticalAlignmentMode = .center
        label.fontColor = Theme.text
        label.zPosition = 1

        let iconRoom: CGFloat = icon == nil ? 0 : 26
        let width = max(84, label.frame.width + 28 + iconRoom)
        let pill = SKShapeNode(rectOf: CGSize(width: width, height: 28), cornerRadius: 14)
        pill.fillColor = color.withAlphaComponent(0.52)
        pill.strokeColor = color.withAlphaComponent(0.75)
        pill.lineWidth = 1
        pill.position = position

        if let icon {
            let sprite = UIArt.sprite(icon, side: 22)
            sprite.position = CGPoint(x: -width / 2 + 16, y: 0)
            sprite.zPosition = 1
            pill.addChild(sprite)
            label.position = CGPoint(x: iconRoom / 2, y: 0)
        }

        pill.addChild(label)
        target.addChild(pill)
    }
}
