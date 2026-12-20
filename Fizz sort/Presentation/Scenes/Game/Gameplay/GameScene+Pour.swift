//
//  GameScene+Pour.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension GameScene {

    // MARK: - Pouring

    func performPour(from source: Int, to destination: Int) {
        guard let outcome = session.pour(from: source, to: destination) else { return }
        invalidateProactiveSolvabilityProbe()

        // Begin proving the newly reached state immediately. It runs under
        // the animation, so a confirmed dead end is handled before a second
        // pour can be made.
        startProactiveSolvabilityProbe()

        // Hide tutorial overlay immediately so the screen is completely clean during pouring
        if isTutorialActive {
            hideTutorialOverlay()
        }

        isAnimating = true
        refreshHUD()

        animatePour(outcome: outcome) { [weak self] in
            guard let self else { return }
            self.isAnimating = false
            self.syncFizz()
            self.refreshHUD()

            if outcome.solvedLevel {
                // The last move can reveal Mystery layers in a bottle that
                // did not participate in the pour. Redraw the whole board
                // before the celebration so no `?` remains visible beneath
                // the win card.
                self.syncBoard()
                if outcome.keyFreed, let keyBottle = self.session.level.keyBottleIndex, keyBottle < self.bottles.count {
                    self.bottles[keyBottle].playKeyLodgeInMouthAnimation { [weak self] in
                        self?.dismissTutorial()
                        self?.finishLevel()
                    }
                } else {
                    self.dismissTutorial()
                    self.finishLevel()
                }
            } else {
                // A proved dead end or repeated exact loop is rescued only
                // after the pour has settled, so the bottle and its contents
                // can move together in one coherent animation.
                self.checkAndAutoRescueIfNeeded()
                // Only after the liquid has completely poured and the bottle settled,
                // present the next tutorial step!
                if self.isTutorialActive {
                    let solution = self.session.level.knownSolution ?? []
                    if self.session.moveCount >= solution.count {
                        self.dismissTutorial()
                    } else {
                        self.run(.sequence([
                            .wait(forDuration: 0.32),
                            .run { [weak self] in
                                self?.updateTutorialOverlay()
                            }
                        ]))
                    }
                }
            }
        }
    }

    /// The scene position of a bottle's opening. Most open over the top, but
    /// the spouted tube is filled through a funnel on its side, and every
    /// opening moves with the bottle when it leans.
    func mouth(of bottle: BottleNode) -> CGPoint {
        let offset = BottleArt.mouthOffset(bottle.silhouette,
                                           width: bottle.bottleWidth,
                                           height: bottle.bottleHeight)
        let lean = bottle.restingRotation
        return CGPoint(
            x: bottle.restingPosition.x + offset.x * cos(lean) - offset.y * sin(lean),
            y: bottle.restingPosition.y + offset.x * sin(lean) + offset.y * cos(lean))
    }

    /// Tips the source bottle until the soda in it actually reaches the lip,
    /// then lets it run out.
    ///
    /// The bottle used to swing to a fixed 66° and liquid appeared at the
    /// destination regardless — even when what it was holding was sitting in
    /// the base, nowhere near the opening. Now the angle comes out of the
    /// physics: the tilt needed for this much liquid to reach the rim. A full
    /// bottle barely moves, a nearly empty one goes right over, and the pour
    /// starts at the moment the surface arrives at the lip. As it empties, the
    /// bottle keeps turning by exactly as much as it takes to hold the surface
    /// there, which is what your wrist does.
    private func animatePour(outcome: PourOutcome, completion: @escaping () -> Void) {
        let sourceNode = bottles[outcome.result.move.from]
        let destinationNode = bottles[outcome.result.move.to]

        // Where the destination's mouth actually is.
        let destMouth = mouth(of: destinationNode)
        let pourRight = destMouth.x >= sourceNode.restingPosition.x
        let sign: CGFloat = pourRight ? -1 : 1
        let direction: CGFloat = sign

        let startUnits = sourceNode.filledUnits
        let amount = CGFloat(outcome.result.amount)
        let endUnits = max(0, startUnits - amount)

        // Physical, prominent pouring angles (66° to 105°) so the bottle visibly tips/inverts over the target.
        let minPourTilt: CGFloat = 1.15      // ~66 degrees minimum visible tip
        let maxPourTilt: CGFloat = 1.82      // ~104 degrees maximum tip for emptying
        let fillRatio = startUnits / max(1, CGFloat(sourceNode.capacity))
        let geometricSpillStart = abs(sourceNode.spillLean(direction: direction, limit: maxPourTilt))
        let baseStartTilt = max(minPourTilt, geometricSpillStart)
        let spillStart = sign * min(maxPourTilt, baseStartTilt + (1.0 - fillRatio) * 0.28)

        let endFillRatio = endUnits / max(1, CGFloat(sourceNode.capacity))
        let geometricSpillEnd = abs(sourceNode.geometry.spillLean(forArea: endUnits * sourceNode.unitArea,
                                                                 direction: direction, limit: maxPourTilt))
        let baseEndTilt = max(abs(spillStart) + 0.12, max(minPourTilt + 0.16, geometricSpillEnd))
        let spillEnd = sign * min(maxPourTilt, baseEndTilt + (1.0 - endFillRatio) * 0.24)

        // Where the lip has to end up: elevated cleanly above the destination mouth opening.
        let destMouthSpec = BottleArt.mouthSpec(destinationNode.silhouette,
                                                width: destinationNode.bottleWidth,
                                                height: destinationNode.bottleHeight)
        let mouthCollarHalf = destMouthSpec?.collarHalf ?? (destinationNode.bottleWidth * 0.20)
        let lipHorizOffset = max(8, min(22, mouthCollarHalf * 0.85))
        let lipElev = max(24, min(42, destinationNode.bottleHeight * 0.12 + 10))
        let lipTarget = CGPoint(
            x: destMouth.x + (pourRight ? -lipHorizOffset : lipHorizOffset),
            y: destMouth.y + lipElev)

        /// Position that puts the spilling lip on `lipTarget` at a given lean.
        func placement(for lean: CGFloat) -> CGPoint {
            let lip = sourceNode.lipOffset(lean: lean)
            let rotated = CGPoint(x: lip.x * cos(lean) - lip.y * sin(lean),
                                  y: lip.x * sin(lean) + lip.y * cos(lean))
            return CGPoint(x: lipTarget.x - rotated.x, y: lipTarget.y - rotated.y)
        }

        let restPosition = sourceNode.restingPosition
        let restLean = sourceNode.restingRotation
        let tiltSpan = min(1, abs(spillStart - restLean) / maxPourTilt)
        let tiltTime = Theme.travelDuration * (0.75 + 0.45 * Double(tiltSpan))
        let flowTime = Theme.pourUnitDuration * Double(amount) + 0.14
        let backTime = Theme.returnDuration * (0.85 + 0.40 * Double(tiltSpan))
        let arcHeight = max(destinationNode.bottleHeight * 0.50, 65.0)

        sourceNode.zPosition = 100
        sourceNode.removeAction(forKey: "select")
        sourceNode.removeAction(forKey: "hover")
        sourceNode.dismissSelectionEffects()
        sourceNode.removeAction(forKey: "volume")
        sourceNode.removeAction(forKey: "slosh")

        let initialLip = lipPoint(of: sourceNode, lean: spillStart)
        let destStartUnits = destinationNode.filledUnits
        let initialLanding = destinationNode.surfaceLandingPoint(for: destStartUnits)

        let stream = LiquidStream(color: outcome.result.color,
                                  from: initialLip,
                                  into: destMouth,
                                  downTo: initialLanding,
                                  width: sourceNode.bottleWidth * 0.14)

        let destColors = session.board[outcome.result.move.to].colors
        let destHidden = session.hidden[outcome.result.move.to]
        let sourceColors = session.board[outcome.result.move.from].colors
        let sourceHidden = session.hidden[outcome.result.move.from]

        // 1. Smooth, clean upward parabolic lift arc
        let tilt = SKAction.customAction(withDuration: tiltTime) { node, elapsed in
            let progress = min(1, CGFloat(elapsed) / CGFloat(tiltTime))
            let p = progress
            let ease = p * p * (3 - 2 * p)
            let lean = restLean + (spillStart - restLean) * ease
            let target = placement(for: spillStart)
            let arc = sin(p * .pi) * arcHeight
            node.xScale = 1.0
            node.yScale = 1.0
            node.position = CGPoint(x: restPosition.x + (target.x - restPosition.x) * ease,
                                    y: restPosition.y + (target.y - restPosition.y) * ease + arc)
            node.zRotation = lean
            // Dynamic fluid inertia: liquid lags slightly behind fast initial tip, then rushes forward to lip
            let fluidInertia = -sin(p * .pi) * 0.07 * sign
            sourceNode.setSlosh(fluidInertia)
            sourceNode.setLiquid(lean: lean, filledUnits: startUnits)
        }

        // 2. Smooth, steady flow with dynamic stream tracking and impact turbulence
        let flow = SKAction.customAction(withDuration: flowTime) { [weak self] node, elapsed in
            guard let self else { return }
            let progress = min(1, CGFloat(elapsed) / CGFloat(flowTime))
            let currentSourceUnits = startUnits - amount * progress
            let currentDestUnits = destStartUnits + amount * progress

            let lean = spillStart + (spillEnd - spillStart) * progress
            // Organic living fluid tremor (natural barista hand dynamics)
            let microWobble = sin(CGFloat(elapsed) * 26.0) * 0.004 * (1.0 - progress * 0.25)

            node.xScale = 1.0
            node.yScale = 1.0
            node.zRotation = lean + microWobble
            node.position = placement(for: lean)

            // Dynamic fluid displacement inside source bottle as it empties
            let flowPulse = sin(CGFloat(elapsed) * 16.0) * 0.025 * (1.0 - progress * 0.4)
            sourceNode.setSlosh(flowPulse)
            sourceNode.setLiquid(lean: lean, filledUnits: currentSourceUnits)
            destinationNode.setLiquid(lean: destinationNode.lean, filledUnits: currentDestUnits)

            // Dynamic stream updating from source lip into destination mouth and down to surface
            let currentLip = self.lipPoint(of: sourceNode, lean: lean)
            let currentLanding = destinationNode.surfaceLandingPoint(for: currentDestUnits)
            let flowRate: CGFloat = (progress < 0.10) ? (progress / 0.10) : ((progress > 0.88) ? max(0.0, 1.0 - (progress - 0.88) / 0.12) : 1.0)

            stream.update(from: currentLip, into: destMouth, downTo: currentLanding, flowRate: flowRate)

            // Hydrodynamic impact wave and active agitation on destination liquid surface
            let impactSlosh = sin(CGFloat(elapsed) * 22.0) * 0.065 * (1.0 - progress * 0.15)
            destinationNode.setSlosh(impactSlosh)
            destinationNode.updatePourImpact(units: currentDestUnits)
        }

        // 3. Smooth, graceful return arc back to resting spot
        let settle = SKAction.customAction(withDuration: backTime) { node, elapsed in
            let progress = min(1, CGFloat(elapsed) / CGFloat(backTime))
            let p = progress
            let ease = p * p * (3 - 2 * p)
            let lean = spillEnd + (restLean - spillEnd) * ease
            let from = placement(for: spillEnd)
            let arc = sin(p * .pi) * (arcHeight * 0.45)
            node.position = CGPoint(x: from.x + (restPosition.x - from.x) * ease,
                                    y: from.y + (restPosition.y - from.y) * ease + arc)
            node.zRotation = lean
            let returnSlosh = sin(p * .pi) * 0.05 * (pourRight ? -1 : 1)
            sourceNode.setSlosh(returnSlosh)
            sourceNode.setLiquid(lean: lean, filledUnits: endUnits)
        }

        sourceNode.run(.sequence([
            tilt,
            .run { [weak self] in
                guard let self else { return }
                self.addChild(stream)
                destinationNode.setContents(destColors, hiddenMask: destHidden, deferCap: true)
                destinationNode.setLiquid(lean: destinationNode.lean, filledUnits: destStartUnits)
                destinationNode.startPourImpact(color: outcome.result.color)
                AudioService.shared.playPourLoop()
                self.haptics.fizzImpactOccurred(intensity: 0.65)
            },
            flow,
            .run { [weak self] in
                guard let self else { return }
                stream.stop()
                destinationNode.stopPourImpact()
                AudioService.shared.stopPourLoop()
                destinationNode.triggerSlosh(amplitude: 0.08, frequency: 14.0, damping: 5.5, duration: 0.55)
                sourceNode.setContents(sourceColors, hiddenMask: sourceHidden, deferCap: true)
                sourceNode.setLiquid(lean: sourceNode.lean, filledUnits: endUnits)

                // Clean, realistic barista dripping (قطره‌چکانی): 2 glossy teardrop beads detach from lip
                let finalLanding = destinationNode.surfaceLandingPoint(for: destStartUnits + amount)

                let lip1 = self.lipPoint(of: sourceNode, lean: spillEnd)
                self.spawnPourDroplet(from: lip1, into: destMouth, downTo: finalLanding, in: destinationNode,
                                      color: outcome.result.color, delay: 0.01, size: 4.8)

                let lean2 = spillEnd + (restLean - spillEnd) * 0.20
                let lip2 = self.lipPoint(of: sourceNode, lean: lean2)
                self.spawnPourDroplet(from: lip2, into: destMouth, downTo: finalLanding, in: destinationNode,
                                      color: outcome.result.color, delay: 0.09, size: 3.8)
            },
            settle,
            .run { [weak self] in
                guard let self else { return }
                sourceNode.zPosition = 5
                sourceNode.triggerSlosh(amplitude: -0.05, frequency: 15.0, damping: 6.8, duration: 0.45)
                destinationNode.triggerSlosh(amplitude: 0.07, frequency: 14.5, damping: 5.8, duration: 0.55)

                if outcome.didOverflow {
                    destinationNode.playOverflow()
                    AudioService.shared.play(.overflow)
                    self.notificationHaptics.fizzNotificationOccurred(.warning)
                    self.showToast("Too fizzy! +\(GameSession.overflowPenalty) moves")
                }
                // Cap only once the bottle is complete and fully revealed (DISABLED in Blueprint pattern levels).
                if self.session.level.targetPattern == nil {
                    if destinationNode.isFullyRevealedComplete && destinationNode.cap == nil {
                        destinationNode.refreshCap(animated: true)
                        self.notificationHaptics.fizzNotificationOccurred(.success)
                    }

                    // The source can finish too.
                    if sourceNode.isFullyRevealedComplete && sourceNode.cap == nil {
                        sourceNode.refreshCap(animated: true)
                        self.notificationHaptics.fizzNotificationOccurred(.success)
                    }

                    // On hero levels: when all hero vessels are filled, unlock caps on all
                    // ordinary bottles; if not all filled, make sure ordinary bottles still don't have caps yet.
                    if self.session.level.isHeroLevel {
                        let allVesselsFilled = self.session.level.heroIndices.allSatisfy { idx in
                            idx < self.bottles.count && self.bottles[idx].isFullyRevealedComplete
                        }
                        for bottle in self.bottles where !self.session.level.heroIndices.contains(bottle.index) {
                            bottle.updateCapPermission(vesselFilled: allVesselsFilled)
                        }
                    }
                }

                // Frozen Bottle Shatter: When a bottle completes, shatter one frozen bottle!
                if let unfrozenIdx = outcome.unfrozenBottle, unfrozenIdx < self.bottles.count {
                    self.run(.sequence([
                        .wait(forDuration: 0.18),
                        .run { [weak self] in
                            guard let self else { return }
                            self.notificationHaptics.fizzNotificationOccurred(.success)
                            self.bottles[unfrozenIdx].shatterIce { [weak self] in
                                self?.showToast("🧊 Ice Shattered! Bottle Unlocked! ✨")
                            }
                        }
                    ]))
                }

                completion()
            }
        ]))
    }

    /// Calculates the scene position of the pouring lip for a bottle at a given lean.
    func lipPoint(of bottle: BottleNode, lean: CGFloat) -> CGPoint {
        let offset = bottle.lipOffset(lean: lean)
        let rotated = CGPoint(x: offset.x * cos(lean) - offset.y * sin(lean),
                              y: offset.x * sin(lean) + offset.y * cos(lean))
        return CGPoint(x: bottle.position.x + rotated.x, y: bottle.position.y + rotated.y)
    }

    /// Spawns a physical liquid droplet that detaches from the pouring lip,
    /// arcs into the destination bottle and visually sinks into the liquid surface.
    func spawnPourDroplet(from sourcePoint: CGPoint, into mouth: CGPoint, downTo targetPoint: CGPoint,
                          in destinationBottle: BottleNode, color: SodaColor, delay: TimeInterval, size: CGFloat = 4.5) {
        run(.sequence([
            .wait(forDuration: delay),
            .run { [weak self] in
                guard let self else { return }

                // Teardrop shape: slightly wider than tall, rounded like a real droplet
                let droplet = SKShapeNode(ellipseOf: CGSize(width: size * 0.90, height: size * 1.20))
                droplet.position = sourcePoint
                droplet.fillColor = Theme.color(for: color)
                droplet.strokeColor = Theme.color(for: color).withAlphaComponent(0.6)
                droplet.lineWidth = 0.5
                droplet.zPosition = 95
                self.addChild(droplet)

                // Arc path: lip → through mouth → down to liquid surface
                let fallDuration: TimeInterval = 0.16
                let ctrl = CGPoint(x: mouth.x, y: sourcePoint.y - 6.0)
                let path = CGMutablePath()
                path.move(to: sourcePoint)
                path.addQuadCurve(to: targetPoint, control: ctrl)

                let follow = SKAction.follow(path, asOffset: false, orientToPath: true, duration: fallDuration)
                follow.timingMode = .easeIn

                // "Sinking" absorption: droplet reaches surface, shrinks and descends
                // a few pixels into the liquid while fading — looks like it merges.
                let sinkDepth: CGFloat = size * 0.9
                let sinkMove = SKAction.moveBy(x: 0, y: -sinkDepth, duration: 0.13)
                sinkMove.timingMode = .easeIn
                let sinkShrink = SKAction.scale(to: 0.08, duration: 0.13)
                sinkShrink.timingMode = .easeIn
                let sinkFade = SKAction.fadeOut(withDuration: 0.10)
                sinkFade.timingMode = .easeIn

                let sink = SKAction.group([sinkMove, sinkShrink, sinkFade])

                droplet.run(.sequence([
                    follow,
                    .run { [weak self] in
                        guard let self else { return }
                        // Surface contact: gentle slosh impulse when droplet enters liquid
                        destinationBottle.triggerSlosh(amplitude: 0.072, frequency: 17.0,
                                                       damping: 8.0, duration: 0.32)
                        self.haptics.fizzImpactOccurred(intensity: 0.30)
                    },
                    sink,
                    .removeFromParent()
                ]))
            }
        ]))
    }

    /// Pushes the session's carbonation levels onto the bottles.
    private func syncFizz() {
        for (index, bottle) in bottles.enumerated() where index < session.fizz.count {
            bottle.setFizz(session.fizz[index])
        }
    }

    /// Redraws every bottle from the session. Used after undo, where there is no
    /// pour to animate.
    func syncBoard() {
        if bottles.count > session.board.tubeCount {
            removeExtraBottle()
            return
        } else if bottles.count < session.board.tubeCount {
            insertNewBottle()
            return
        }

        for (index, bottle) in bottles.enumerated() where index < session.board.tubeCount {
            bottle.setContents(session.board[index].colors,
                               hiddenMask: session.hidden[index])
            bottle.setFizz(session.fizz[index], animated: false)
            bottle.setFrozen(session.frozenTubes.contains(index), animated: false)
        }

        if session.level.isHeroLevel {
            let allVesselsFilled = session.level.heroIndices.allSatisfy { idx in
                idx < bottles.count && bottles[idx].isFullyRevealedComplete
            }
            for bottle in bottles where !session.level.heroIndices.contains(bottle.index) {
                bottle.updateCapPermission(vesselFilled: allVesselsFilled)
            }
        }
    }
}
