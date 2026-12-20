//
//  GameScene+HUD.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension GameScene {

    // MARK: - HUD
    func buildHUD() {
        levelLabel = SKLabelNode(fontNamed: Theme.Font.display)
        levelLabel.fontColor = .white
        levelLabel.horizontalAlignmentMode = .center

        movesLabel = SKLabelNode(fontNamed: Theme.Font.body)
        movesLabel.fontColor = Theme.textDim
        movesLabel.horizontalAlignmentMode = .center

        layoutHUD()
    }

    /// Rebuilds the HUD. The board is the screen; the HUD around it is kept to
    /// what a player actually reaches for — where am I, how am I doing, and the
    /// three moves that change the board.
    func layoutHUD() {
        hudLayer.removeAllChildren()
 
        let safeTop = size.height - (view?.safeAreaInsets.top ?? 20) - 24
        let cornerDiameter = min(size.width * 0.13, 48)

        // Top left: return to the chapter map. This is deliberately a back
        // arrow, not a home badge: it takes the player to the screen they came
        // from, with the rightward transition reinforcing that direction.
        let mapButton = ButtonNode(face: .art(UIArt.arrowLeft), diameter: cornerDiameter) { [weak self] in
            self?.showLevelMap()
        }
        mapButton.name = "backButton"
        mapButton.position = CGPoint(x: cornerDiameter * 0.62 + 12, y: safeTop - cornerDiameter * 0.4)
        mapButton.zPosition = 10
        hudLayer.addChild(mapButton)

        // Top right: pause, which is also where restart lives.
        let pauseButton = ButtonNode(face: .art(UIArt.settings), diameter: cornerDiameter) { [weak self] in
            self?.showPauseCard()
        }
        pauseButton.name = "pauseButton"
        pauseButton.position = CGPoint(x: size.width - cornerDiameter * 0.62 - 12,
                                       y: safeTop - cornerDiameter * 0.4)
        pauseButton.zPosition = 10
        hudLayer.addChild(pauseButton)

        // Top center: level title and moves counter.
        levelLabel.fontSize = min(30, size.width * 0.070)
        levelLabel.position = CGPoint(x: size.width / 2, y: safeTop - levelLabel.fontSize * 0.7)
        hudLayer.addChild(levelLabel)

        movesLabel.fontSize = min(14, size.width * 0.036)
        movesLabel.position = CGPoint(x: size.width / 2, y: levelLabel.position.y - movesLabel.fontSize * 1.7)
        hudLayer.addChild(movesLabel)

        boardTopLimit = movesLabel.position.y - movesLabel.fontSize - 18

        // Economy bar: 🪙 coins and ❤️ hearts just below the moves counter
        buildEconomyBar()

        // Bottom: the three in-board actions, each wearing its price.
        let specs: [(action: PurchasableAction, run: () -> Void)] = [
            (.undo,        { [weak self] in self?.performUndo() }),
            (.hint,        { [weak self] in self?.performHint() }),
            (.extraBottle, { [weak self] in self?.performExtraBottle() })
        ]

        let spacingRatio: CGFloat = 1.5
        let diameter = min(62, (size.width - 40) / (spacingRatio * CGFloat(specs.count - 1) + 1))
        let captionRoom = diameter * 0.62 + 10
        let safeBottom = (view?.safeAreaInsets.bottom ?? 0) + captionRoom + diameter / 2 + 6
        // The price tag sits above the plate, so the board has to stop higher
        // than the buttons themselves.
        boardBottomLimit = safeBottom + diameter * 0.75 + 34

        buttons = specs.map {
            ButtonNode(face: .symbol($0.action.symbol),
                       caption: $0.action.title,
                       diameter: diameter,
                       badge: .price($0.action.cost),
                       action: $0.run)
        }
        undoButton = buttons[0]
        extraButton = buttons[2]

        let spacing = diameter * spacingRatio
        let totalWidth = spacing * CGFloat(buttons.count - 1) + diameter
        var x = size.width / 2 - totalWidth / 2 + diameter / 2
        for button in buttons {
            button.position = CGPoint(x: x, y: safeBottom)
            button.zPosition = 10
            hudLayer.addChild(button)
            x += spacing
        }
    }

    func showLevelMap() {
        GameAnalytics.shared.levelQuit(session: session)
        // Leaving mid-level via back arrow = quit penalty (only when level is in progress and not paused via MAP button which already called this)
        if session != nil && !session.isSolved && childNode(withName: "pauseOverlay") == nil {
            EconomyStore.shared.recordQuit(runID: quitRunID)
        }
        let home = HomeScene(size: size)
        home.scaleMode = .resizeFill
        if let ch = masterChapter {
            home.selectedTab = .master
            home.currentMasterChapterIndex = ch - 1
            home.currentWorld = max(1, min(5, ((masterLevel ?? 1) - 1) / HomeScene.levelsPerPage + 1))
            home.isViewingMasterGrid = true
            view?.presentScene(home, transition: .push(with: .right, duration: 0.28))
            return
        }
        home.selectedTab = .worlds
        home.selectedMode = gameMode
        home.currentChapterIndex = gameMode.rawValue
        home.currentWorld = max(1, min(HomeScene.totalPages,
                                       (session.level.number - 1) / HomeScene.levelsPerPage + 1))
        home.isViewingChapterGrid = true
        view?.presentScene(home, transition: .push(with: .right, duration: 0.28))
    }

    func refreshHUD() {
        guard let session else { return }
        if session.level.isMasterLevel {
            let ch = session.level.masterChapterNumber ?? masterChapter ?? 1
            let lvl = session.level.masterLevelInChapter ?? masterLevel ?? (((session.level.number - 1) % MasterLevelGenerator.levelsPerChapter) + 1)
            if session.level.isKeyLevel {
                levelLabel.text = "🗝️ Find The Key · Level \(lvl)"
            } else {
                levelLabel.text = "Master Ch.\(ch) · Level \(lvl)"
            }
            levelLabel.fontSize = min(19, size.width * 0.048)
            updateTargetBlueprintDisplay()
        } else {
            levelLabel.text = "Level \(session.level.number)"
            levelLabel.fontSize = min(22, size.width * 0.056)
        }

        updateTimerDisplay()

        undoButton?.isEnabled = session.canUndo
        extraButton?.isEnabled = !session.usedExtraBottle

        // Prices turn red when the coins run short. The buttons stay live —
        // pressing one is how the player is told what it costs and offered a
        // way to earn it.
        for (button, action) in zip(buttons, PurchasableAction.allCases) {
            button.setAffordable(action.isAffordable)
        }

        refreshEconomyBar()
    }

    // MARK: - Economy Bar

    func buildEconomyBar() {
        hudLayer.childNode(withName: "economyBar")?.removeFromParent()

        let bar = SKNode()
        bar.name = "economyBar"

        // Anchor at origin in hudLayer space so each pill can be placed by its
        // absolute X, matching the back and settings button columns exactly.
        let safeTop = size.height - (view?.safeAreaInsets.top ?? 20) - 24
        let cornerDiameter = min(size.width * 0.13, 48)
        let buttonY = safeTop - cornerDiameter * 0.4
        bar.position = CGPoint(x: 0, y: buttonY)
        bar.zPosition = 11
        hudLayer.addChild(bar)

        // Pills sit beside the corner buttons; boardTopLimit is already set by
        // the moves label in layoutHUD() and does not need adjusting here.

        refreshEconomyBarContent(in: bar)
    }

    func refreshEconomyBar() {
        guard let bar = hudLayer.childNode(withName: "economyBar") else {
            buildEconomyBar()
            return
        }
        bar.removeAllChildren()
        refreshEconomyBarContent(in: bar)
    }

    private func refreshEconomyBarContent(in bar: SKNode) {
        let econ = EconomyStore.shared
        let coins = econ.coins
        let hearts = econ.hearts

        // Match the same geometry the buttons use so pills land exactly in their
        // column without re-computing from scratch.
        let cornerDiameter = min(size.width * 0.13, 48)
        let buttonCenterX  = cornerDiameter * 0.62 + 12   // same as back/settings button x
        let buttonRadius   = cornerDiameter / 2
        let pillGapFromBtn: CGFloat = 6                    // vertical gap below button bottom

        // Scale pill contents with screen width (SE → iPad).
        let fs: CGFloat = min(13, size.width * 0.033)
        let heartSide: CGFloat = min(15, size.width * 0.038)
        let pillH: CGFloat = fs + 12
        let cornerR: CGFloat = pillH / 2

        // The bar node sits at buttonY, so pills drop to just below each button.
        let pillY: CGFloat = -(buttonRadius + pillGapFromBtn + pillH / 2)

        let fillColor  = Theme.ink.withAlphaComponent(0.88)
        let goldBorder = UIArt.Ink.gold.withAlphaComponent(0.60)
        let redBorder  = SKColor(red: 0.85, green: 0.25, blue: 0.30, alpha: 0.65)

        // ── Coin pill — left column (under back button) ───────────────────────
        let coinContent = UIArt.coinAmount("\(coins)", fontSize: fs)
        // Hug the content with a small horizontal margin.
        let coinLabelW = CGFloat("\(coins)".count) * fs * 0.60
        let coinPillW  = max(fs * 1.25 + fs * 0.22 + coinLabelW + fs * 1.8, fs * 5.0)

        let coinPill = SKShapeNode(rectOf: CGSize(width: coinPillW, height: pillH),
                                   cornerRadius: cornerR)
        coinPill.name        = "coinPill"
        coinPill.fillColor   = fillColor
        coinPill.strokeColor = goldBorder
        coinPill.lineWidth   = 1.4
        coinPill.zPosition   = 0
        coinContent.zPosition = 1
        coinPill.addChild(coinContent)
        // Left-edge of coin pill aligns with the left edge of the back button.
        coinPill.position = CGPoint(x: buttonCenterX - buttonRadius + coinPillW / 2,
                                    y: pillY)
        bar.addChild(coinPill)

        // ── Heart pill — right column (under settings button) ─────────────────
        let heartGap     = heartSide * 0.14
        let totalHeartsW = heartSide * CGFloat(EconomyStore.maxHearts) + heartGap * CGFloat(EconomyStore.maxHearts - 1)
        let heartPillW   = totalHeartsW + heartSide * 1.0

        let heartPill = SKShapeNode(rectOf: CGSize(width: heartPillW, height: pillH),
                                    cornerRadius: cornerR)
        heartPill.zPosition = 0

        if hearts == 0 {
            // ── Empty state: urgent red pill + pulse animation ─────────────
            // Five faded dots give no signal. A red-filled pill with the
            // healing-potion icon and "0" reads immediately as "out of lives".
            heartPill.fillColor   = SKColor(red: 0.55, green: 0.06, blue: 0.09, alpha: 0.92)
            heartPill.strokeColor = SKColor(red: 1.0, green: 0.28, blue: 0.28, alpha: 0.90)
            heartPill.lineWidth   = 1.8

            // Healing-potion icon (the red potion sprite from the pack) + "0".
            let emptyContent = SKNode()

            let potionIcon = UIArt.sprite(UIArt.potionRed, side: heartSide * 1.1)
            potionIcon.zPosition = 1

            let zeroLabel = SKLabelNode(fontNamed: Theme.Font.display)
            zeroLabel.text = "0"
            zeroLabel.fontSize = fs
            zeroLabel.fontColor = SKColor(red: 1.0, green: 0.55, blue: 0.55, alpha: 1)
            zeroLabel.verticalAlignmentMode  = .center
            zeroLabel.horizontalAlignmentMode = .left
            zeroLabel.zPosition = 1

            let contentW  = potionIcon.size.width + fs * 0.18 + zeroLabel.frame.width
            potionIcon.position = CGPoint(x: -contentW / 2 + potionIcon.size.width / 2, y: 0)
            zeroLabel.position  = CGPoint(x: -contentW / 2 + potionIcon.size.width + fs * 0.18, y: 0)

            emptyContent.addChild(potionIcon)
            emptyContent.addChild(zeroLabel)
            emptyContent.zPosition = 1
            heartPill.addChild(emptyContent)

        } else {
            // ── Normal / critical state: flower row ───────────────────────
            // hearts == 1 → coral border to hint at low health.
            if hearts == 1 {
                heartPill.fillColor   = SKColor(red: 0.38, green: 0.05, blue: 0.08, alpha: 0.90)
                heartPill.strokeColor = SKColor(red: 1.0, green: 0.40, blue: 0.30, alpha: 0.85)
            } else {
                heartPill.fillColor   = fillColor
                heartPill.strokeColor = redBorder
            }
            heartPill.lineWidth = 1.4

            let heartsNode = UIArt.heartsRow(count: hearts, max: EconomyStore.maxHearts, side: heartSide)
            heartsNode.zPosition = 1
            heartPill.addChild(heartsNode)
        }

        // Right-edge of heart pill aligns with the right edge of the settings button.
        let settingsX = size.width - buttonCenterX
        heartPill.position = CGPoint(x: settingsX + buttonRadius - heartPillW / 2,
                                     y: pillY)
        bar.addChild(heartPill)
    }

    /// Real-time countdown timer display and time-based star rating.
    func updateTimerDisplay() {
        guard let session else { return }
        hideParSkeleton()

        let limit = session.level.timeLimit
        let remaining = max(0, limit - session.elapsedTime)
        let mins = Int(remaining) / 60
        let secs = Int(remaining) % 60
        let timerStr = String(format: "%02d:%02d", mins, secs)

        let starStr: String
        if session.level.number == 1 {
            starStr = "★★★"
        } else if remaining > 0 {
            starStr = "★★★"
        } else if session.elapsedTime <= limit * 1.35 {
            starStr = "★★☆"
        } else {
            starStr = "★☆☆"
        }

        movesLabel.text = "\(session.totalMoves) moves  •  ⏱ \(timerStr) \(starStr)"
        movesLabel.position.x = size.width / 2

        if remaining <= 15.0 && remaining > 0 {
            movesLabel.fontColor = SKColor(red: 1.0, green: 0.38, blue: 0.30, alpha: 1.0)
        } else {
            movesLabel.fontColor = UIArt.Ink.cream.withAlphaComponent(0.92)
        }
    }

    // MARK: - Waiting for par

    /// A shimmering pill where the star target will appear, laid out so the
    /// subtitle stays centred as a whole.
    private func showParSkeleton() {
        let height = movesLabel.fontSize * 1.05
        let width = movesLabel.fontSize * 1.9
        let gap = movesLabel.fontSize * 0.42

        let pill: SKShapeNode
        if let existing = parSkeleton as? SKShapeNode {
            pill = existing
        } else {
            pill = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: height / 2)
            pill.fillColor = Theme.text.withAlphaComponent(0.16)
            pill.strokeColor = Theme.text.withAlphaComponent(0.28)
            pill.lineWidth = 1
            pill.zPosition = movesLabel.zPosition
            pill.run(.repeatForever(.sequence([
                .fadeAlpha(to: 0.45, duration: 0.65),
                .fadeAlpha(to: 1.0, duration: 0.65)
            ])), withKey: "shimmer")
            hudLayer.addChild(pill)
            parSkeleton = pill
        }

        let labelWidth = movesLabel.frame.width
        let group = labelWidth + gap + width
        movesLabel.position.x = size.width / 2 - group / 2 + labelWidth / 2
        pill.position = CGPoint(x: size.width / 2 + group / 2 - width / 2,
                                y: movesLabel.position.y + movesLabel.fontSize * 0.34)
    }

    private func hideParSkeleton() {
        guard let skeleton = parSkeleton else { return }
        parSkeleton = nil
        skeleton.removeAction(forKey: "shimmer")
        skeleton.run(.sequence([.fadeOut(withDuration: 0.18), .removeFromParent()]))
    }

    // MARK: - Toast

    func showToast(_ text: String) {
        childNode(withName: "toast")?.removeFromParent()

        let container = SKNode()
        container.name = "toast"
        container.zPosition = 200

        let label = SKLabelNode(fontNamed: Theme.Font.body)
        label.text = text
        label.fontSize = min(14, size.width * 0.036)
        label.fontColor = UIArt.Ink.cream
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center

        let padX: CGFloat = 16
        let padY: CGFloat = 7
        let bgWidth = label.frame.width + padX * 2
        let bgHeight = label.frame.height + padY * 2
        let bg = SKShapeNode(rectOf: CGSize(width: bgWidth, height: bgHeight), cornerRadius: bgHeight / 2)
        bg.fillColor = Theme.ink.withAlphaComponent(0.88)
        bg.strokeColor = Theme.text.withAlphaComponent(0.20)
        bg.lineWidth = 1.0

        container.addChild(bg)
        container.addChild(label)

        // Positioned safely at the top below the moves counter — completely away from bottom buttons
        let topY = movesLabel.position.y - movesLabel.fontSize - 16
        container.position = CGPoint(x: size.width / 2, y: topY)
        container.alpha = 0
        addChild(container)

        container.run(.sequence([
            .group([.fadeIn(withDuration: 0.18), .moveBy(x: 0, y: -4, duration: 0.18)]),
            .wait(forDuration: 1.8),
            .group([.fadeOut(withDuration: 0.25), .moveBy(x: 0, y: 4, duration: 0.25)]),
            .removeFromParent()
        ]))
    }

    // MARK: - Coin Reward Animation

    /// Arcade-grade juicy coin-collect animation:
    ///  1. Golden sunburst flash & "+coins" popup at screen centre.
    ///  2. 5–6 coins pop out with spring physics and flip in 3D during flight.
    ///  3. Natural bezier trajectory curving gracefully toward the top-left HUD pill.
    ///  4. On impact: coin pill expands with golden glow, number punches up, and haptics fire.
    func animateCoinReward(amount: Int) {
        // ── Coin pill target in scene space ───────────────────────────────
        let cornerDiameter = min(size.width * 0.13, 48)
        let buttonCenterX  = cornerDiameter * 0.62 + 12
        let buttonRadius   = cornerDiameter / 2
        let safeTop        = size.height - (view?.safeAreaInsets.top ?? 20) - 24
        let buttonY        = safeTop - cornerDiameter * 0.4
        let fs             = min(13, size.width * 0.033)
        let pillH          = fs + 12
        let coinTarget     = CGPoint(
            x: buttonCenterX,
            y: buttonY - buttonRadius - 6 - pillH / 2
        )

        let count    = min(amount, 6)
        let coinSide = min(44, size.width * 0.11)
        let origin   = CGPoint(x: size.width / 2, y: size.height * 0.48)

        let container = SKNode()
        container.zPosition = 300
        addChild(container)

        // ── Centre burst flash ────────────────────────────────────────────
        let flash = SKShapeNode(circleOfRadius: coinSide * 1.5)
        flash.position = origin
        flash.fillColor = UIArt.Ink.gold.withAlphaComponent(0.65)
        flash.strokeColor = .white
        flash.lineWidth = 2.0
        flash.setScale(0.2)
        flash.alpha = 1.0
        container.addChild(flash)
        flash.run(.sequence([
            .group([
                .scale(to: 2.4, duration: 0.32),
                .fadeOut(withDuration: 0.32)
            ]),
            .removeFromParent()
        ]))

        // ── Floating "+Amount" badge ──────────────────────────────────────
        let badge = SKLabelNode(fontNamed: Theme.Font.display)
        badge.text = "+\(amount)"
        badge.fontSize = min(32, size.width * 0.08)
        badge.fontColor = UIArt.Ink.gold
        badge.position = CGPoint(x: origin.x, y: origin.y + coinSide * 0.9)
        badge.zPosition = 10
        badge.setScale(0.3)
        badge.alpha = 0
        container.addChild(badge)

        badge.run(.sequence([
            .group([
                .fadeIn(withDuration: 0.12),
                .scale(to: 1.15, duration: 0.18),
                .moveBy(x: 0, y: 18, duration: 0.25)
            ]),
            .wait(forDuration: 0.20),
            .group([
                .fadeOut(withDuration: 0.28),
                .scale(to: 0.8, duration: 0.28),
                .moveBy(x: 0, y: 12, duration: 0.28)
            ]),
            .removeFromParent()
        ]))

        // ── Spawn coins with 3D flip & bezier arc ─────────────────────────
        for i in 0..<count {
            let coin = UIArt.sprite(UIArt.coin, side: coinSide)

            let angle  = (2 * .pi / Double(count)) * Double(i) - .pi / 2
            let radius = coinSide * 0.65
            let spawnPt = CGPoint(
                x: origin.x + radius * cos(angle),
                y: origin.y + radius * sin(angle)
            )
            coin.position = spawnPt
            coin.alpha    = 0
            coin.setScale(0.1)
            coin.zPosition = CGFloat(i + 1)
            container.addChild(coin)

            let spawnDelay = Double(i) * 0.06

            // Spring pop-out
            let popIn = SKAction.group([
                .fadeIn(withDuration: 0.10),
                .sequence([
                    .scale(to: 1.25, duration: 0.14),
                    .scale(to: 0.90, duration: 0.08),
                    .scale(to: 1.00, duration: 0.06)
                ])
            ])

            // 3D coin spin flip (xScale oscillates 1 -> -1 -> 1)
            let coinFlip = SKAction.repeatForever(.sequence([
                .scaleX(to: 0.15, duration: 0.10),
                .scaleX(to: 1.00, duration: 0.10),
                .scaleX(to: 0.15, duration: 0.10),
                .scaleX(to: 1.00, duration: 0.10)
            ]))

            // Arc path to coin pill
            let midX    = (spawnPt.x + coinTarget.x) * 0.5
            let midY    = max(spawnPt.y, coinTarget.y)
            let arcLift = coinSide * 2.8 - CGFloat(i) * 5.0
            let control = CGPoint(x: midX - coinSide * 0.4, y: midY + arcLift)

            let path = CGMutablePath()
            path.move(to: spawnPt)
            path.addQuadCurve(to: coinTarget, control: control)

            let flyDur = 0.48 + Double(i) * 0.04
            let arcMove = SKAction.group([
                .follow(path, asOffset: false, orientToPath: false, duration: flyDur),
                .sequence([
                    .scale(to: 0.80, duration: flyDur * 0.60),
                    .scale(to: 0.15, duration: flyDur * 0.40)
                ]),
                .sequence([
                    .wait(forDuration: flyDur * 0.70),
                    .fadeOut(withDuration: flyDur * 0.30)
                ])
            ])
            arcMove.timingMode = .easeIn

            let isFirst = (i == 0)
            let isLast  = (i == count - 1)

            let seq = SKAction.sequence([
                .wait(forDuration: spawnDelay),
                popIn,
                .wait(forDuration: 0.06),
                .group([
                    arcMove,
                    coinFlip
                ]),
                .run { [weak self] in
                    guard let self else { return }
                    self.bounceCoinPill(isFinal: isLast)
                    if isLast {
                        self.refreshEconomyBar()
                        self.haptics.fizzImpactOccurred(intensity: 0.85)
                    } else if isFirst {
                        self.haptics.fizzImpactOccurred(intensity: 0.40)
                    } else {
                        self.haptics.fizzImpactOccurred(intensity: 0.25)
                    }
                },
                .removeFromParent()
            ])
            coin.run(seq)
        }

        let total = Double(count) * 0.06 + 0.06 + 0.60 + 0.15
        container.run(.sequence([.wait(forDuration: total), .removeFromParent()]))
    }

    /// Satisfying punchy bounce on the coin pill when coins land.
    private func bounceCoinPill(isFinal: Bool = false) {
        guard let bar  = hudLayer.childNode(withName: "economyBar"),
              let pill = bar.childNode(withName: "coinPill") else { return }

        pill.removeAction(forKey: "bounce")
        if isFinal {
            pill.run(.sequence([
                .scale(to: 1.28, duration: 0.08),
                .scale(to: 0.92, duration: 0.07),
                .scale(to: 1.04, duration: 0.05),
                .scale(to: 1.00, duration: 0.04)
            ]), withKey: "bounce")
        } else {
            pill.run(.sequence([
                .scale(to: 1.12, duration: 0.05),
                .scale(to: 1.00, duration: 0.05)
            ]), withKey: "bounce")
        }
    }
}
