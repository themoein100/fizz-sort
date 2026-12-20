//
//  GameScene+Deadlock.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension GameScene {

    // MARK: - Background preflight

    /// The board changed, so a pending answer belongs to an older position.
    /// Clearing these UI-side snapshots lets the new state immediately start
    /// its own request while the session cancels the old worker.
    func invalidateProactiveSolvabilityProbe() {
        pendingSolvabilityBoard = nil
        checkedSolvabilityBoard = nil
        provenDeadBoard = nil
    }

    /// Starts one proof search for the currently stable position. It runs while
    /// the player is reading the board or while the previous pour animates, so
    /// the answer is normally ready before the next tap. A search budget that
    /// expires is recorded as "not proved", never as a deadlock.
    func startProactiveSolvabilityProbe() {
        guard !session.isSolved, session.solverUnderstandsLevel else { return }

        let probeSession = session!
        let snapshot = probeSession.board
        guard pendingSolvabilityBoard != snapshot,
              checkedSolvabilityBoard != snapshot else { return }

        pendingSolvabilityBoard = snapshot
        Logger.shared.d("Deadlock", probeSession.deadlockDiagnostic(event: "probe-requested"))
        probeSession.checkSolvability { [weak self] isDeadlock in
            guard let self else { return }
            // A level can change while a low-priority proof is still running.
            // Never let an old answer rescue or redraw the newly loaded level.
            guard self.session === probeSession else { return }
            if self.pendingSolvabilityBoard == snapshot {
                self.pendingSolvabilityBoard = nil
            }
            guard self.session.board == snapshot else { return }

            self.checkedSolvabilityBoard = snapshot
            self.provenDeadBoard = isDeadlock ? snapshot : nil
            Logger.shared.d("Deadlock", self.session.deadlockDiagnostic(
                event: "probe-finished dead=\(isDeadlock) threeStep=\(self.session.hasNonLoopContinuation())"
            ))

            // A completed exhaustive proof is the only automatic-correction
            // trigger. A board with legal moves is still corrected when none
            // of those moves can ever reach a complete board.
            if isDeadlock,
               !self.isAnimating,
               !self.session.hasRescuedCurrentState {
                self.autoRescueDeadlockOrLoop()
            }
        }
    }

    /// Called at the final tap before a pour begins. It never blocks the user
    /// on a search, but it honors a proof that finished while they were
    /// considering the move and keeps that doomed move from being applied.
    func isCurrentBoardClearedForNextMove() -> Bool {
        guard !session.isSolved else { return false }
        if provenDeadBoard == session.board {
            autoRescueDeadlockOrLoop()
            return false
        }
        startProactiveSolvabilityProbe()
        return true
    }

    /// Repairs a proven dead end without interrupting the player. The repair
    /// is visibly redrawn and announced, rather than delegated to a modal.
    func autoRescueDeadlockOrLoop() {
        guard !session.isSolved,
              !isAnimating,
              !session.hasRescuedCurrentState,
              (session.isStuck || provenDeadBoard == session.board) else { return }
        deselect()
        clearHint()
        Logger.shared.w("Deadlock", session.deadlockDiagnostic(
            event: "automatic-recovery-started provenDead=\(provenDeadBoard == session.board) stuck=\(session.isStuck)"
        ))
        isAnimating = true
        let rescueSession = session!
        rescueSession.rescueInBackground { [weak self] touched in
            guard let self, self.session === rescueSession, !rescueSession.isSolved else { return }

            if let touched {
                // A repair can affect bottles outside the latest pour, so
                // redraw all of them before play resumes.
                self.syncBoard()
                self.isAnimating = false
                self.refreshHUD()
                Logger.shared.w("Deadlock", self.session.deadlockDiagnostic(
                    event: "automatic-recovery-applied-tubes=\(touched)"
                ))
                self.showToast("✨ Board restored — keep sorting!")
                GameAnalytics.shared.boardRescued()
                self.startProactiveSolvabilityProbe()
                return
            }

            // Never alter the board shape as part of recovery. A failed pass
            // simply retries the colour-only search; `rescueInBackground`
            // already tries unit swaps and a solver-verified reshuffle.
            self.isAnimating = false
            Logger.shared.w("Deadlock", self.session.deadlockDiagnostic(
                event: "automatic-recovery-colour-search-retrying"
            ))
            self.run(.sequence([
                .wait(forDuration: 0.15),
                .run { [weak self] in self?.autoRescueDeadlockOrLoop() }
            ]))
        }
    }

    /// Runs the full-route proof after every settled pour. The proof, rather
    /// than a heuristic such as an empty bottle or a repeated move, decides
    /// whether a correction is allowed.
    func checkAndAutoRescueIfNeeded() {
        guard !session.isSolved, !isAnimating, !session.hasRescuedCurrentState else { return }

        // 1. Hard deadlock: 0 valid moves left on the board
        if session.isStuck {
            autoRescueDeadlockOrLoop()
            return
        }

        if provenDeadBoard == session.board {
            autoRescueDeadlockOrLoop()
        } else {
            startProactiveSolvabilityProbe()
        }
    }

    /// Opens a stuck board back up smoothly by executing a magical bottle position swap.
    func rescueFromDeadlock() {
        if session.isStuck || provenDeadBoard == session.board {
            triggerDeadlockMagicReshuffle()
        } else {
            autoRescueDeadlockOrLoop()
        }
    }

    /// Triggers a full magic reshuffle of active bottles with a dynamic carousel swap animation.
    func triggerDeadlockMagicReshuffle() {
        guard !session.isSolved else { return }

        isAnimating = true
        notificationHaptics.fizzNotificationOccurred(.warning)

        let rules = session.moveRules
        let untouchable = rules.frozen.union(session.board.receiveOnlyIndices(rules))
        // Exactly the bottles `Board.magicReshuffle` is allowed to rewrite,
        // decided the same way and *before* the reshuffle. Reading them back
        // afterwards picked a different set, so the bottles that changed but
        // fell outside it kept drawing their old liquid — a board that looked
        // impossible because what was on screen was not what the game thought
        // it had dealt.
        let activeIndices = bottles.indices.filter {
            $0 < session.board.tubeCount &&
            !untouchable.contains($0) &&
            !session.board[$0].isComplete
        }

        let success = session.magicReshuffle()
        if success {
            playMagicalWhirlwindReshuffle(touchedIndices: activeIndices) { [weak self] in
                guard let self else { return }
                self.isAnimating = false
                // Belt and braces: whatever the animation did or did not touch,
                // the screen ends up showing the board the session holds.
                self.syncBoard()
                self.refreshHUD()
                self.showToast("✨ Magic Reshuffle! 🚀")
            }
        } else {
            isAnimating = false
            refreshHUD()
        }
    }

    // MARK: - Magical Swap & Reshuffle Animations

    /// Choreographs a physical bottle swap between `idxA` and `idxB`:
    /// - Both bottles hop into the air on distinct curved 3D arcs.
    /// - Magical sparkles, pop sounds, and fizzy haptics play.
    /// - Mid-flight, contents are seamlessly updated to the destination state.
    /// - On landing, bottles settle with a tactile squash bounce and their indices / array slots update.
    func playMagicalSwap(idxA: Int, idxB: Int, completion: @escaping () -> Void) {
        guard idxA < bottles.count, idxB < bottles.count, idxA != idxB else {
            completion()
            return
        }

        let bottleA = bottles[idxA]
        let bottleB = bottles[idxB]

        let posA = bottleA.restingPosition
        let posB = bottleB.restingPosition

        // Lift both bottles above regular z-layers during the flight
        bottleA.zPosition = 80
        bottleB.zPosition = 80

        // Play magic pop sound & haptic impulse
        AudioService.shared.play(.corkPop)
        haptics.fizzImpactOccurred(intensity: 0.9)

        // Magic sparkle bursts
        emitMagicSparkles(at: bottleA, color: SKColor(red: 1.0, green: 0.85, blue: 0.35, alpha: 1.0))
        emitMagicSparkles(at: bottleB, color: SKColor(red: 0.35, green: 0.88, blue: 1.0, alpha: 1.0))

        let duration: TimeInterval = 0.52
        let midX = (posA.x + posB.x) / 2
        let hopApexA = max(posA.y, posB.y) + bottleA.bottleHeight * 0.46 + 18
        let hopApexB = max(posA.y, posB.y) + bottleB.bottleHeight * 0.20 - 4

        // Flight paths
        let pathA = CGMutablePath()
        pathA.move(to: posA)
        pathA.addQuadCurve(to: posB, control: CGPoint(x: midX, y: hopApexA))

        let pathB = CGMutablePath()
        pathB.move(to: posB)
        pathB.addQuadCurve(to: posA, control: CGPoint(x: midX, y: hopApexB))

        let moveA = SKAction.follow(pathA, asOffset: false, orientToPath: false, duration: duration)
        moveA.timingMode = .easeInEaseOut

        let moveB = SKAction.follow(pathB, asOffset: false, orientToPath: false, duration: duration)
        moveB.timingMode = .easeInEaseOut

        // Gentle tilt in flight
        let dirA: CGFloat = posB.x >= posA.x ? 1.0 : -1.0
        let tiltA = SKAction.sequence([
            .rotate(toAngle: -0.12 * dirA, duration: duration * 0.45),
            .rotate(toAngle: bottleA.restingRotation, duration: duration * 0.55)
        ])
        let tiltB = SKAction.sequence([
            .rotate(toAngle: 0.12 * dirA, duration: duration * 0.45),
            .rotate(toAngle: bottleB.restingRotation, duration: duration * 0.55)
        ])

        let scalePop = SKAction.sequence([
            .scale(to: 1.07, duration: duration * 0.35),
            .scale(to: 1.0, duration: duration * 0.65)
        ])

        // Mid-flight content update
        let midWait = SKAction.wait(forDuration: duration * 0.46)
        let swapContentsAction = SKAction.run { [weak self, weak bottleA, weak bottleB] in
            guard let self, let bottleA, let bottleB else { return }
            bottleA.setContents(self.session.board[idxB].colors, hiddenMask: self.session.hidden[idxB])
            bottleB.setContents(self.session.board[idxA].colors, hiddenMask: self.session.hidden[idxA])
            bottleA.triggerSlosh(amplitude: 0.14, frequency: 16.0, damping: 5.0, duration: 0.45)
            bottleB.triggerSlosh(amplitude: 0.14, frequency: 16.0, damping: 5.0, duration: 0.45)
        }

        // Tactile landing squash & bounce
        let landingBounce = SKAction.sequence([
            .scaleY(to: 0.93, duration: 0.07),
            .scaleY(to: 1.0, duration: 0.10)
        ])

        let groupA = SKAction.group([moveA, tiltA, scalePop, SKAction.sequence([midWait, swapContentsAction])])
        let groupB = SKAction.group([moveB, tiltB, scalePop])

        bottleA.run(SKAction.sequence([groupA, landingBounce]))
        bottleB.run(SKAction.sequence([groupB, landingBounce]))

        run(.sequence([
            .wait(forDuration: duration + 0.18),
            .run { [weak self] in
                guard let self else { return }
                bottleA.position = posB
                bottleA.restingPosition = posB
                bottleA.zPosition = 5

                bottleB.position = posA
                bottleB.restingPosition = posA
                bottleB.zPosition = 5

                // Swap in self.bottles array and update bottle.index
                self.bottles.swapAt(idxA, idxB)
                self.bottles[idxA].index = idxA
                self.bottles[idxB].index = idxB

                self.haptics.fizzImpactOccurred(intensity: 0.75)
                completion()
            }
        ]))
    }

    /// Choreographs a full whirlwind reshuffle across all touched bottles:
    /// - Bottles translate along a circular permutation to new shelf spots.
    /// - Mid-flight, contents update to match the reshuffled board.
    func playMagicalWhirlwindReshuffle(touchedIndices: [Int], completion: @escaping () -> Void) {
        let validIndices = touchedIndices.filter { $0 < bottles.count }
        guard validIndices.count >= 2 else {
            // Fallback for 1 or 0 bottles
            for idx in validIndices {
                bottles[idx].playMagicTransformEffect(newColors: session.board[idx].colors,
                                                      hiddenMask: session.hidden[idx])
            }
            run(.sequence([
                .wait(forDuration: 0.60),
                .run { completion() }
            ]))
            return
        }

        AudioService.shared.play(.corkPop)
        haptics.fizzImpactOccurred(intensity: 0.95)

        let duration: TimeInterval = 0.58
        let count = validIndices.count
        let oldPositions = validIndices.map { bottles[$0].restingPosition }

        // Circular shift: bottle at validIndices[i] moves to oldPositions[(i + 1) % count]
        var targetPositions: [CGPoint] = []
        var targetIndices: [Int] = []
        for i in 0..<count {
            let nextI = (i + 1) % count
            targetPositions.append(oldPositions[nextI])
            targetIndices.append(validIndices[nextI])
        }

        for (i, srcIdx) in validIndices.enumerated() {
            let bottle = bottles[srcIdx]
            let startPos = oldPositions[i]
            let destPos = targetPositions[i]
            let destIdx = targetIndices[i]

            bottle.zPosition = 80 + CGFloat(i)
            emitMagicSparkles(at: bottle, color: SKColor(red: 1.0, green: 0.82, blue: 0.30, alpha: 1.0))

            let midX = (startPos.x + destPos.x) / 2
            let hopApex = max(startPos.y, destPos.y) + bottle.bottleHeight * 0.40 + 15

            let path = CGMutablePath()
            path.move(to: startPos)
            path.addQuadCurve(to: destPos, control: CGPoint(x: midX, y: hopApex))

            let move = SKAction.follow(path, asOffset: false, orientToPath: false, duration: duration)
            move.timingMode = .easeInEaseOut

            let dir: CGFloat = destPos.x >= startPos.x ? 1.0 : -1.0
            let tilt = SKAction.sequence([
                .rotate(toAngle: -0.10 * dir, duration: duration * 0.45),
                .rotate(toAngle: bottle.restingRotation, duration: duration * 0.55)
            ])

            let scalePop = SKAction.sequence([
                .scale(to: 1.08, duration: duration * 0.35),
                .scale(to: 1.0, duration: duration * 0.65)
            ])

            let midWait = SKAction.wait(forDuration: duration * 0.46)
            let updateContents = SKAction.run { [weak self, weak bottle] in
                guard let self, let bottle else { return }
                bottle.setContents(self.session.board[destIdx].colors, hiddenMask: self.session.hidden[destIdx])
                bottle.triggerSlosh(amplitude: 0.12, frequency: 16.0, damping: 5.0, duration: 0.40)
            }

            let landingBounce = SKAction.sequence([
                .scaleY(to: 0.93, duration: 0.07),
                .scaleY(to: 1.0, duration: 0.10)
            ])

            let group = SKAction.group([move, tilt, scalePop, SKAction.sequence([midWait, updateContents])])
            bottle.run(SKAction.sequence([group, landingBounce]))
        }

        run(.sequence([
            .wait(forDuration: duration + 0.18),
            .run { [weak self] in
                guard let self else { return }
                var newBottles = self.bottles

                for (i, srcIdx) in validIndices.enumerated() {
                    let destIdx = targetIndices[i]
                    let destPos = targetPositions[i]
                    let bottle = self.bottles[srcIdx]

                    bottle.position = destPos
                    bottle.restingPosition = destPos
                    bottle.zPosition = 5
                    bottle.index = destIdx

                    newBottles[destIdx] = bottle
                }

                self.bottles = newBottles
                self.haptics.fizzImpactOccurred(intensity: 0.8)
                completion()
            }
        ]))
    }

    /// Emits a burst of sparkling magical stars around a bottle node.
    private func emitMagicSparkles(at bottle: BottleNode, color: SKColor) {
        let sparkle = SKEmitterNode()
        sparkle.particleTexture = BottleArt.discTexture()
        sparkle.numParticlesToEmit = 18
        sparkle.particleBirthRate = 280
        sparkle.particleLifetime = 0.48
        sparkle.particleSize = CGSize(width: bottle.bottleWidth * 0.11, height: bottle.bottleWidth * 0.11)
        sparkle.particleAlpha = 0.95
        sparkle.particleAlphaSpeed = -1.9
        sparkle.particleSpeed = bottle.bottleWidth * 1.5
        sparkle.particleSpeedRange = bottle.bottleWidth * 0.7
        sparkle.emissionAngleRange = .pi * 2
        sparkle.particleColor = color
        sparkle.particleColorBlendFactor = 1.0
        sparkle.position = CGPoint(x: 0, y: bottle.bottleHeight * 0.5)
        sparkle.zPosition = 52
        bottle.addChild(sparkle)
        sparkle.run(.sequence([.wait(forDuration: 0.65), .removeFromParent()]))
    }

    // MARK: - Recovery card

    func showDeadlockRecovery(message: String) {
        guard childNode(withName: "deadlockOverlay") == nil else { return }

        notificationHaptics.fizzNotificationOccurred(.warning)

        // Fullscreen dark backdrop so the player clearly sees the rescue options
        let scrim = SKShapeNode(rectOf: size)
        scrim.name = "deadlockScrim"
        scrim.fillColor = SKColor.black.withAlphaComponent(0.68)
        scrim.strokeColor = .clear
        scrim.position = CGPoint(x: size.width / 2, y: size.height / 2)
        scrim.zPosition = 195
        scrim.alpha = 0
        addChild(scrim)
        scrim.run(.fadeIn(withDuration: 0.20))

        let cardW = min(size.width * 0.88, 350)
        let cardH: CGFloat = 265
        let card = SKShapeNode(rectOf: CGSize(width: cardW, height: cardH), cornerRadius: 26)
        card.name = "deadlockOverlay"
        card.fillColor = SKColor(red: 0.08, green: 0.08, blue: 0.18, alpha: 0.98)
        card.strokeColor = SKColor(red: 1.0, green: 0.78, blue: 0.22, alpha: 0.85)
        card.lineWidth = 2.0
        card.position = CGPoint(x: size.width / 2, y: size.height / 2)
        card.zPosition = 200
        addChild(card)

        card.setScale(0.75)
        card.alpha = 0
        card.run(.group([
            .fadeIn(withDuration: 0.22),
            .scale(to: 1.0, duration: 0.22)
        ]))

        let icon = SKLabelNode(text: "🚨")
        icon.fontSize = 32
        icon.position = CGPoint(x: 0, y: cardH / 2 - 44)
        card.addChild(icon)
        icon.run(.repeatForever(.sequence([
            .scale(to: 1.14, duration: 0.5),
            .scale(to: 0.92, duration: 0.5)
        ])))

        let title = SKLabelNode(fontNamed: Theme.Font.display)
        title.text = "No More Moves!"
        title.fontSize = 20
        title.fontColor = SKColor(red: 1.0, green: 0.84, blue: 0.35, alpha: 1.0)
        title.position = CGPoint(x: 0, y: cardH / 2 - 76)
        card.addChild(title)

        let msg = SKLabelNode(fontNamed: Theme.Font.body)
        msg.text = message
        msg.fontSize = 11.5
        msg.fontColor = SKColor(white: 1, alpha: 0.72)
        msg.numberOfLines = 2
        msg.preferredMaxLayoutWidth = cardW - 36
        msg.horizontalAlignmentMode = .center
        msg.position = CGPoint(x: 0, y: cardH / 2 - 100)
        card.addChild(msg)

        // 1. PRIMARY HERO BUTTON: "✨ Auto-Fix & Reshuffle" (reopens the board immediately!)
        let primaryBtnW = cardW - 40
        let primaryBtnH: CGFloat = 46
        let primaryBtnY: CGFloat = cardH / 2 - 146
        let primaryShape = SKShapeNode(rectOf: CGSize(width: primaryBtnW, height: primaryBtnH), cornerRadius: 15)
        primaryShape.fillColor = SKColor(red: 0.85, green: 0.58, blue: 0.12, alpha: 0.35)
        primaryShape.strokeColor = SKColor(red: 1.0, green: 0.80, blue: 0.25, alpha: 0.95)
        primaryShape.lineWidth = 1.6
        primaryShape.position = CGPoint(x: 0, y: primaryBtnY)
        primaryShape.name = "dlBtn_0"
        card.addChild(primaryShape)

        let primaryLbl = SKLabelNode(fontNamed: Theme.Font.display)
        primaryLbl.text = "✨  Auto-Fix & Reshuffle"
        primaryLbl.fontSize = 14
        primaryLbl.fontColor = SKColor(red: 1.0, green: 0.88, blue: 0.40, alpha: 1.0)
        primaryLbl.verticalAlignmentMode = .center
        primaryLbl.position = CGPoint(x: 0, y: 0)
        primaryShape.addChild(primaryLbl)

        // Subtle glow pulse on the Auto-Fix button
        primaryShape.run(.repeatForever(.sequence([
            .fadeAlpha(to: 0.80, duration: 0.8),
            .fadeAlpha(to: 1.0, duration: 0.8)
        ])))

        // 2. SECONDARY BUTTONS ROW: Undo, Extra Bottle, Restart
        let canUndo = session.canUndo
        let canExtraBottle = !session.usedExtraBottle
        let btnSpecs: [(emoji: String, label: String, enabled: Bool)] = [
            ("↶", "Undo",    canUndo),
            ("+",   "Bottle", canExtraBottle),
            ("↻",   "Restart", true)
        ]

        let subBtnW: CGFloat = (cardW - 56) / 3
        let subBtnH: CGFloat = 42
        let subBtnY: CGFloat = -cardH / 2 + 36
        let subSpacing = subBtnW + 8
        let subStartX = -subSpacing

        for (i, spec) in btnSpecs.enumerated() {
            let btnIdx = i + 1
            let btnX = subStartX + CGFloat(i) * subSpacing
            let shape = SKShapeNode(rectOf: CGSize(width: subBtnW, height: subBtnH), cornerRadius: 13)
            shape.fillColor = spec.enabled
                ? SKColor(red: 0.16, green: 0.16, blue: 0.36, alpha: 1.0)
                : SKColor(red: 0.10, green: 0.10, blue: 0.20, alpha: 1.0)
            shape.strokeColor = spec.enabled
                ? SKColor(red: 1.0, green: 0.75, blue: 0.2, alpha: 0.55)
                : SKColor(white: 0.28, alpha: 0.3)
            shape.lineWidth = 1.2
            shape.position = CGPoint(x: btnX, y: subBtnY)
            shape.name = "dlBtn_\(btnIdx)"
            card.addChild(shape)

            let emojiLbl = SKLabelNode(text: spec.emoji)
            emojiLbl.fontSize = 15
            emojiLbl.verticalAlignmentMode = .center
            emojiLbl.position = CGPoint(x: 0, y: 6)
            emojiLbl.alpha = spec.enabled ? 1.0 : 0.3
            shape.addChild(emojiLbl)

            let txtLbl = SKLabelNode(fontNamed: Theme.Font.body)
            txtLbl.text = spec.label
            txtLbl.fontSize = 10
            txtLbl.fontColor = spec.enabled
                ? SKColor(white: 1, alpha: 0.88)
                : SKColor(white: 0.45, alpha: 1)
            txtLbl.verticalAlignmentMode = .center
            txtLbl.position = CGPoint(x: 0, y: -9)
            shape.addChild(txtLbl)
        }

        deadlockActions = [
            (true,           { [weak self] in self?.rescueFromDeadlock() }),
            (canUndo,        { [weak self] in self?.performUndo() }),
            (canExtraBottle, { [weak self] in self?.performExtraBottle() }),
            (true,           { [weak self] in self?.performRestart() })
        ]
    }

    func dismissDeadlockRecovery(completion: (() -> Void)? = nil) {
        let overlay = childNode(withName: "deadlockOverlay")
        let scrim = childNode(withName: "deadlockScrim")

        let fadeOut = SKAction.group([
            .fadeOut(withDuration: 0.16),
            .scale(to: 0.8, duration: 0.16)
        ])

        deadlockActions = []

        scrim?.run(.sequence([.fadeOut(withDuration: 0.16), .removeFromParent()]))
        if let overlay = overlay {
            overlay.run(.sequence([
                fadeOut,
                .removeFromParent(),
                .run { completion?() }
            ]))
        } else {
            completion?()
        }
    }

    func handleDeadlockTap(buttonIndex: Int) {
        guard buttonIndex < deadlockActions.count else { return }
        let entry = deadlockActions[buttonIndex]
        guard entry.enabled else {
            haptics.fizzImpactOccurred()
            return
        }
        dismissDeadlockRecovery {
            entry.action()
        }
    }
}
