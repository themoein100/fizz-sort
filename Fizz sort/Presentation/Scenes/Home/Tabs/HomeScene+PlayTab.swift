//
//  HomeScene+PlayTab.swift
//  Fizz sort
//

import SpriteKit

extension HomeScene {

    // MARK: - Play

    /// Radius the Play button answers to, shared by the drawing and the touch
    /// test so the two can never drift apart.
    static let playButtonRadius: CGFloat = 54

    var playButtonCenter: CGPoint {
        CGPoint(x: size.width / 2,
                y: tabBarHeight + safeBottomMargin + Self.playButtonRadius + 26)
    }

    func buildPlayTab(in container: SKNode? = nil) {
        let target = container ?? contentLayer
        let width = size.width

        // Let the bright illustration do all the visual work. This screen
        // intentionally has no header, cards or copy layered over the art.
        let contentHeight = size.height - tabBarHeight
        let artwork = SKSpriteNode(imageNamed: "play_lab_bright")
        artwork.size = CGSize(width: width, height: contentHeight)
        artwork.position = CGPoint(x: width / 2,
                                   y: tabBarHeight + contentHeight / 2)

        let crop = SKCropNode()
        crop.maskNode = SKSpriteNode(color: .white,
                                     size: CGSize(width: width, height: contentHeight))
        crop.maskNode?.position = CGPoint(x: width / 2,
                                          y: tabBarHeight + contentHeight / 2)
        crop.zPosition = -20
        crop.addChild(artwork)
        target.addChild(crop)

        // The level the button will open, built in the background so the tap
        // does not have to wait for the par search.
        let nextLevel = min(LevelGenerator.levelsPerChapter, ProgressStore.shared.lastPlayedLevel(forMode: selectedMode))
        LevelPrefetcher.prefetch(number: nextLevel, mode: selectedMode)

        let button = SKNode()
        button.name = "start_play_btn"
        button.position = playButtonCenter
        button.zPosition = 5
        target.addChild(button)

        // A soft halo lifts the pack's button off the busy artwork behind it.
        let radius = Self.playButtonRadius
        let halo = SKShapeNode(circleOfRadius: radius * 0.98)
        halo.fillColor = SKColor(white: 0, alpha: 0.16)
        halo.strokeColor = UIArt.Ink.gold
        halo.lineWidth = 4
        halo.zPosition = 0
        button.addChild(halo)

        let face = UIArt.sprite(UIArt.play, side: radius * 1.72)
        face.zPosition = 1
        button.addChild(face)

        let caption = UIArt.captionPill("LEVEL \(nextLevel)", fontSize: 13)
        caption.position = CGPoint(x: 0, y: -radius - 18)
        caption.zPosition = 2
        button.addChild(caption)

        // One slow breath. The old button pulsed on the whole node, which put
        // it mid-scale whenever a touch landed and made the press feel loose.
        let breathe = SKAction.sequence([
            .scale(to: 1.06, duration: 0.9),
            .scale(to: 1.00, duration: 0.9)
        ])
        breathe.timingMode = .easeInEaseOut
        halo.run(.repeatForever(breathe))
    }

    /// Press feedback for the Play button, played before the scene swap so the
    /// tap is acknowledged even while the next level is being finished off.
    func flashPlayButton() {
        guard let button = childNode(withName: "//start_play_btn") else { return }
        button.removeAction(forKey: "press")
        button.run(.sequence([
            .scale(to: 0.90, duration: 0.06),
            .scale(to: 1.0, duration: 0.10)
        ]), withKey: "press")
    }
}
