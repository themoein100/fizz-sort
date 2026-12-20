//
//  WinCelebration.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit

/// The level-complete card, built the way the GUI pack builds one: a parchment
/// panel, a carved red title, the score line, and a row of round buttons along
/// the bottom.
///
/// The old celebration was a glow, a floating word and a "tap to continue"
/// line drawn straight onto the board — no card, no frame, and every tap
/// anywhere skipped to the next level whether that was what you meant or not.
final class WinCelebration: SKNode {

    /// Stars still go to ProgressStore; the panel shows a word as well, which
    /// reads at a glance.
    enum Rank {
        case perfect, great, sorted

        init(stars: Int) {
            switch stars {
            case 3: self = .perfect
            case 2: self = .great
            default: self = .sorted
            }
        }

        var title: String {
            switch self {
            case .perfect: return "PERFECT!"
            case .great:   return "GREAT!"
            case .sorted:  return "SORTED!"
            }
        }

        var stars: Int {
            switch self {
            case .perfect: return 3
            case .great:   return 2
            case .sorted:  return 1
            }
        }
    }

    private let sceneSize: CGSize
    private var buttons: [ButtonNode] = []
    private var cardContainer = SKNode()

    init(size: CGSize, level: Int, moves: Int, par: Int?, penalty: Int, rank: Rank,
         coinsEarned: Int = 0,
         heartEarned: Bool = false,
         onNext: @escaping () -> Void,
         onRetry: @escaping () -> Void,
         onMap: @escaping () -> Void) {
        self.sceneSize = size
        super.init()

        zPosition = 1300
        buildDim()
        buildConfetti()
        buildCard(level: level, moves: moves, par: par, penalty: penalty, rank: rank,
                  coinsEarned: coinsEarned, heartEarned: heartEarned,
                  onNext: onNext, onRetry: onRetry, onMap: onMap)
    }

    required init?(coder: NSCoder) {
        fatalError("WinCelebration is created in code")
    }

    // MARK: - Layers

    private func buildDim() {
        let dim = SKSpriteNode(color: SKColor(white: 0.02, alpha: 0.66), size: sceneSize)
        dim.position = CGPoint(x: sceneSize.width / 2, y: sceneSize.height / 2)
        dim.alpha = 0
        addChild(dim)
        dim.run(.fadeIn(withDuration: 0.28))
    }

    private func buildCard(level: Int, moves: Int, par: Int?, penalty: Int, rank: Rank,
                           coinsEarned: Int,
                           heartEarned: Bool,
                           onNext: @escaping () -> Void,
                           onRetry: @escaping () -> Void,
                           onMap: @escaping () -> Void) {
        let width = min(sceneSize.width * 0.88, 350)
        let height = width * 1.28

        // Sleek Royal Navy Fantasy Card with golden filigree border
        cardContainer.position = CGPoint(x: sceneSize.width / 2, y: sceneSize.height * 0.51)
        cardContainer.zPosition = 5
        addChild(cardContainer)

        let shadow = SKShapeNode(rectOf: CGSize(width: width + 8, height: height + 8), cornerRadius: 26)
        shadow.fillColor = SKColor.black.withAlphaComponent(0.40)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: -6)
        shadow.zPosition = -1
        cardContainer.addChild(shadow)

        let panel = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: 24)
        panel.fillColor = Theme.ink.withAlphaComponent(0.94)
        panel.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.80)
        panel.lineWidth = 2.0
        panel.zPosition = 0
        cardContainer.addChild(panel)

        // Inner gold trim
        let innerTrim = SKShapeNode(rectOf: CGSize(width: width - 14, height: height - 14), cornerRadius: 18)
        innerTrim.fillColor = .clear
        innerTrim.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.30)
        innerTrim.lineWidth = 1.0
        innerTrim.zPosition = 1
        cardContainer.addChild(innerTrim)

        // ── 1. Header Title ───────────────────────────────────────────────
        let titleY = height * 0.38
        let title = SKLabelNode(fontNamed: Theme.Font.display)
        title.text = "LEVEL COMPLETE"
        title.fontSize = min(28, width * 0.082)
        title.fontColor = UIArt.Ink.gold
        title.verticalAlignmentMode = .center
        title.position = CGPoint(x: 0, y: titleY)
        title.zPosition = 2
        cardContainer.addChild(title)

        let subtitle = SKLabelNode(fontNamed: Theme.Font.body)
        subtitle.text = "Level \(level) Solved!"
        subtitle.fontSize = min(12, width * 0.035)
        subtitle.fontColor = UIArt.Ink.cream.withAlphaComponent(0.75)
        subtitle.verticalAlignmentMode = .center
        subtitle.position = CGPoint(x: 0, y: titleY - title.fontSize * 0.68)
        subtitle.zPosition = 2
        cardContainer.addChild(subtitle)

        // ── 2. Three 3D Golden Stars ──────────────────────────────────────
        let starsY = height * 0.16
        let starSize = width * 0.21
        buildStars(in: cardContainer, rank: rank, starSize: starSize, centreY: starsY)

        // Rank Badge:
        let rankLabel = SKLabelNode(fontNamed: Theme.Font.display)
        rankLabel.text = rank.title
        rankLabel.fontSize = min(20, width * 0.058)
        rankLabel.fontColor = UIArt.Ink.cream
        rankLabel.verticalAlignmentMode = .center
        rankLabel.position = CGPoint(x: 0, y: starsY - starSize * 0.58)
        rankLabel.zPosition = 2
        rankLabel.alpha = 0
        cardContainer.addChild(rankLabel)
        rankLabel.run(.sequence([.wait(forDuration: 0.65), .fadeIn(withDuration: 0.22)]))

        // ── 3. Stats & Rewards Pill ───────────────────────────────────────
        let pillY = -height * 0.08
        let statsPillW = width * 0.82
        let statsPillH = height * 0.18
        let statsPill = SKShapeNode(rectOf: CGSize(width: statsPillW, height: statsPillH), cornerRadius: 14)
        statsPill.fillColor = SKColor.black.withAlphaComponent(0.28)
        statsPill.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.25)
        statsPill.lineWidth = 1.0
        statsPill.position = CGPoint(x: 0, y: pillY)
        statsPill.zPosition = 2
        cardContainer.addChild(statsPill)

        // Moves / Par stats line:
        let statsText = par.map { "\(moves) Moves (Par: \($0))" } ?? "\(moves) Moves Taken"
        let statsLabel = SKLabelNode(fontNamed: Theme.Font.body)
        statsLabel.text = statsText
        statsLabel.fontSize = min(13, width * 0.038)
        statsLabel.fontColor = UIArt.Ink.cream.withAlphaComponent(0.90)
        statsLabel.position = CGPoint(x: 0, y: statsPillH * 0.18)
        statsLabel.zPosition = 1
        statsPill.addChild(statsLabel)

        // Rewards row (Coins + optional Heart):
        let rewardRow = SKNode()
        rewardRow.position = CGPoint(x: 0, y: -statsPillH * 0.20)
        rewardRow.zPosition = 1
        statsPill.addChild(rewardRow)

        if coinsEarned > 0 {
            let coinReward = UIArt.coinAmount("+\(coinsEarned)", fontSize: min(15, width * 0.044))
            coinReward.position = CGPoint(x: heartEarned ? -width * 0.16 : 0, y: 0)
            rewardRow.addChild(coinReward)
        } else if !heartEarned {
            let completeLabel = SKLabelNode(fontNamed: Theme.Font.display)
            completeLabel.text = "LEVEL CLEARED"
            completeLabel.fontSize = min(12, width * 0.035)
            completeLabel.fontColor = UIArt.Ink.gold.withAlphaComponent(0.85)
            completeLabel.verticalAlignmentMode = .center
            rewardRow.addChild(completeLabel)
        }

        if heartEarned {
            let heartRow = SKNode()
            let gemSprite = UIArt.sprite(UIArt.gem, side: 18)
            gemSprite.position = CGPoint(x: 0, y: 0)
            heartRow.addChild(gemSprite)
            let heartTxt = SKLabelNode(fontNamed: Theme.Font.display)
            heartTxt.text = "+1"
            heartTxt.fontSize = 14
            heartTxt.fontColor = UIArt.Ink.gold
            heartTxt.verticalAlignmentMode = .center
            heartTxt.position = CGPoint(x: 18, y: 0)
            heartRow.addChild(heartTxt)
            heartRow.position = CGPoint(x: width * 0.16, y: 0)
            rewardRow.addChild(heartRow)
        }

        // ── 4. Action Buttons ─────────────────────────────────────────────
        let buttonY = -height * 0.34
        let buttonDiameter = width * 0.175
        buildButtons(in: cardContainer, centreY: buttonY, diameter: buttonDiameter,
                     onNext: onNext, onRetry: onRetry, onMap: onMap)

        // Entrance animation
        cardContainer.setScale(0.65)
        cardContainer.alpha = 0
        let entrance = SKAction.group([
            .fadeIn(withDuration: 0.20),
            .sequence([
                .scale(to: 1.05, duration: 0.24),
                .scale(to: 0.98, duration: 0.08),
                .scale(to: 1.00, duration: 0.06)
            ])
        ])
        entrance.timingMode = .easeOut
        cardContainer.run(entrance)
    }

    private func buildButtons(in parent: SKNode, centreY: CGFloat, diameter: CGFloat,
                              onNext: @escaping () -> Void,
                              onRetry: @escaping () -> Void,
                              onMap: @escaping () -> Void) {
        let specs: [(face: ButtonNode.Face, caption: String, action: () -> Void)] = [
            (.symbol("arrow.clockwise"), "RETRY", onRetry),
            (.art(UIArt.play),           "NEXT",  onNext),
            (.art(UIArt.home),           "MAP",   onMap)
        ]
        let spacing = diameter * 1.62
        var x = -spacing
        for (index, spec) in specs.enumerated() {
            let isCenter = (index == 1)
            let btnDiameter = isCenter ? diameter * 1.28 : diameter * 0.94
            let button = ButtonNode(face: spec.face, caption: spec.caption,
                                    diameter: btnDiameter,
                                    action: spec.action)
            button.position = CGPoint(x: x, y: centreY)
            button.zPosition = 5
            button.setScale(0.2)
            button.alpha = 0
            parent.addChild(button)
            buttons.append(button)

            let pop = SKAction.sequence([
                .wait(forDuration: 0.70 + Double(index) * 0.08),
                .group([
                    .fadeIn(withDuration: 0.12),
                    .scale(to: 1.15, duration: 0.16)
                ]),
                .scale(to: 1.0, duration: 0.08)
            ])
            pop.timingMode = .easeOut
            button.run(pop)
            x += spacing
        }
    }

    private func buildStars(in parent: SKNode, rank: Rank, starSize: CGFloat, centreY: CGFloat) {
        let earned = rank.stars
        let spacing = starSize * 1.12

        for slot in 0..<3 {
            let isEarned = slot < earned
            let star = UIArt.starNode(size: starSize, filled: isEarned)

            // Middle star sits proudly higher
            let lift: CGFloat = (slot == 1) ? starSize * 0.18 : 0
            star.position = CGPoint(
                x: -spacing + CGFloat(slot) * spacing,
                y: centreY + lift
            )
            star.zPosition = 4
            parent.addChild(star)

            star.setScale(0.1)
            star.alpha = 0

            var actions: [SKAction] = [
                .wait(forDuration: 0.28 + Double(slot) * 0.16),
                .group([
                    .fadeIn(withDuration: 0.10),
                    .scale(to: 1.35, duration: 0.18)
                ]),
                .scale(to: 0.92, duration: 0.08),
                .scale(to: 1.00, duration: 0.06)
            ]

            if isEarned {
                actions.append(.run {
                    AudioService.shared.play(.tap)
                    UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred(intensity: 0.75)
                })
            }

            star.run(.sequence(actions))
        }
    }

    /// Paper confetti in the soda colours, tumbling down the whole screen.
    private func buildConfetti() {
        let emitter = SKEmitterNode()
        emitter.particleTexture = BottleArt.discTexture()
        emitter.position = CGPoint(x: sceneSize.width / 2, y: sceneSize.height + 30)
        emitter.particlePositionRange = CGVector(dx: sceneSize.width * 1.1, dy: 0)
        emitter.zPosition = 8

        emitter.particleBirthRate = 90
        emitter.particleLifetime = 4.5
        emitter.particleSize = CGSize(width: 11, height: 5)
        emitter.particleScaleRange = 0.7
        emitter.particleAlpha = 0.95
        emitter.particleAlphaSpeed = -0.16

        emitter.emissionAngle = -.pi / 2
        emitter.emissionAngleRange = 0.5
        emitter.particleSpeed = 190
        emitter.particleSpeedRange = 130
        emitter.yAcceleration = -140
        emitter.xAcceleration = 24

        // Spin, so the flakes flash as they turn.
        emitter.particleRotationRange = .pi * 2
        emitter.particleRotationSpeed = 4.5

        // Cycling the whole soda palette keeps the confetti on-brand.
        emitter.particleColorSequence = nil
        emitter.particleColorBlendFactor = 1
        emitter.particleColor = Theme.color(for: .cherry)
        emitter.particleColorRedRange = 0.9
        emitter.particleColorGreenRange = 0.9
        emitter.particleColorBlueRange = 0.9

        addChild(emitter)
        // Heavy at first, then a light drift so it never becomes noise.
        emitter.run(.sequence([
            .wait(forDuration: 1.4),
            .run { emitter.particleBirthRate = 16 }
        ]))
    }

    // MARK: - Input

    /// Routes a touch to the card's buttons. Taps off the buttons do nothing:
    /// the level you just finished is worth looking at for a second, and an
    /// anywhere-tap used to jump to the next board before the stars landed.
    func handleTouch(_ touch: UITouch) -> Bool {
        let point = touch.location(in: cardContainer)
        for button in buttons where button.contains(scenePoint: point) {
            button.flash()
            button.action()
            return true
        }
        return true
    }
}
