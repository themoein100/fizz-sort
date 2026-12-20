//
//  SplashScene.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

final class SplashScene: SKScene {

    private var hasNavigated = false

    override func didMove(to view: SKView) {
        scaleMode = .resizeFill

        buildBackground()
        buildTitleCard()

        // The first level is built while the title card is on screen, so the
        // first tap opens a board instead of waiting for one.
        LevelPrefetcher.prefetch(number: ProgressStore.shared.lastPlayedLevel(forMode: .classic),
                                 mode: .classic)

        // Present App Open ad during splash if ready/loaded within timeout,
        // otherwise proceed smoothly to Home.
        //
        // The notification question comes first and holds the splash until the
        // player has answered it.
        AdsService.shared.presentAppOpenOnLaunch(
            minSplashDuration: 1.0,
            maxAdTimeout: 2.5,
            afterConsent: { await PushNotificationManager.shared.askOnLaunch() }
        ) { [weak self] in
            self?.navigateToHome()
        }
    }

    private func buildBackground() {
        backgroundColor = Theme.backgroundTop
        let backdrop = SKSpriteNode(imageNamed: "splash_fantasy_backdrop")
        backdrop.size = size
        backdrop.position = CGPoint(x: size.width / 2, y: size.height / 2)
        backdrop.zPosition = -100
        addChild(backdrop)
    }

    /// The glass card carrying the game's name, so the first screen already
    /// looks like the rest of the app.
    private func buildTitleCard() {
        let panelWidth = min(size.width * 0.76, 320)
        let panel = SKSpriteNode(imageNamed: UIArt.panel)
        panel.size = CGSize(width: panelWidth, height: panelWidth)
        panel.position = CGPoint(x: size.width / 2, y: size.height * 0.60)
        panel.zPosition = 10
        addChild(panel)

        let title = SKLabelNode(fontNamed: Theme.Font.display)
        title.text = "FIZZ"
        title.fontSize = panelWidth * 0.24
        title.fontColor = UIArt.Ink.cream
        title.verticalAlignmentMode = .center
        title.position = CGPoint(x: 0, y: panelWidth * 0.10)
        title.zPosition = 1
        panel.addChild(title)

        let title2 = SKLabelNode(fontNamed: Theme.Font.display)
        title2.text = "SORT"
        title2.fontSize = panelWidth * 0.24
        title2.fontColor = UIArt.Ink.cream
        title2.verticalAlignmentMode = .center
        title2.position = CGPoint(x: 0, y: -panelWidth * 0.10)
        title2.zPosition = 1
        panel.addChild(title2)

        let subtitle = SKLabelNode(fontNamed: Theme.Font.display)
        subtitle.text = "PUZZLE ADVENTURE"
        subtitle.fontSize = panelWidth * 0.052
        subtitle.fontColor = UIArt.Ink.cream.withAlphaComponent(0.66)
        subtitle.verticalAlignmentMode = .center
        subtitle.position = CGPoint(x: 0, y: -panelWidth * 0.27)
        subtitle.zPosition = 1
        panel.addChild(subtitle)

        // Three of the pack's potions along the bottom of the card, so the
        // title screen shows what the game is about at a glance.
        let trinkets = [UIArt.potionRed, UIArt.coinStack, UIArt.potionTeal]
        for (index, name) in trinkets.enumerated() {
            let sprite = UIArt.sprite(name, side: panelWidth * 0.17)
            sprite.position = CGPoint(x: panelWidth * (CGFloat(index) - 1) * 0.22,
                                      y: -panelWidth * 0.37)
            sprite.zPosition = 2
            panel.addChild(sprite)

            let bob = SKAction.sequence([
                .moveBy(x: 0, y: 5, duration: 0.7 + Double(index) * 0.12),
                .moveBy(x: 0, y: -5, duration: 0.7 + Double(index) * 0.12)
            ])
            bob.timingMode = .easeInEaseOut
            sprite.run(.repeatForever(bob))
        }

        panel.setScale(0.8)
        panel.alpha = 0
        panel.run(.group([
            .fadeIn(withDuration: 0.35),
            .scale(to: 1.0, duration: 0.45)
        ]))
    }

    private func buildBubbles() {
        let emitter = SKEmitterNode()
        emitter.particleTexture = BottleArt.bubbleTexture()
        emitter.particleBirthRate = 16
        emitter.particleLifetime = 3.5
        emitter.particleSize = CGSize(width: 14, height: 14)
        emitter.particleScaleRange = 0.7
        emitter.particleAlpha = 0.40
        emitter.particleAlphaSpeed = -0.15
        emitter.particleSpeed = 110
        emitter.particleSpeedRange = 60
        emitter.emissionAngle = .pi / 2
        emitter.emissionAngleRange = 0.4
        emitter.particleColor = Theme.star
        emitter.particlePositionRange = CGVector(dx: size.width, dy: 20)
        emitter.position = CGPoint(x: size.width / 2, y: 0)
        emitter.zPosition = -10
        addChild(emitter)
    }

    private func navigateToHome() {
        guard !hasNavigated else { return }
        hasNavigated = true

        UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred()
        SceneCoordinator.shared.presentHome()
    }
}
