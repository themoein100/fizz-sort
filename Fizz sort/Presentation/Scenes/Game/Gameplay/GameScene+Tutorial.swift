//
//  GameScene+Tutorial.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension GameScene {

    // MARK: - Tutorial Overlay & Guidance

    func updateTutorialOverlay() {
        // Only active when tutorial mode is on and not currently animating a pour
        guard isTutorialActive && !isAnimating else {
            return
        }

        guard let solution = session.level.knownSolution, !solution.isEmpty else {
            dismissTutorial()
            return
        }

        let stepIndex = session.moveCount
        guard stepIndex < solution.count else {
            dismissTutorial()
            return
        }

        let nextMove = solution[stepIndex]

        // Target bottle for this phase
        let highlightIndex: Int
        let promptText: String
        let isDestinationPhase = (selectedIndex != nil)

        if session.level.isMasterLevel {
            if session.level.isKeyLevel {
                if isDestinationPhase {
                    highlightIndex = nextMove.to
                    if stepIndex == solution.count - 1 {
                        promptText = "Pour to free the Golden Key! 🗝️"
                    } else {
                        promptText = "Pour to clear liquid above the key 💧"
                    }
                } else {
                    highlightIndex = nextMove.from
                    if stepIndex == 0 {
                        promptText = "Tap this bottle to begin sorting 🍾"
                    } else if stepIndex == solution.count - 1 {
                        promptText = "Tap the key bottle to empty it! 🗝️"
                    } else {
                        promptText = "Tap the next bottle to uncover 🗝️"
                    }
                }
            } else {
                if isDestinationPhase {
                    highlightIndex = nextMove.to
                    if stepIndex == solution.count - 1 {
                        promptText = "Pour to complete the blueprint! 🎉"
                    } else {
                        promptText = "Pour to complete this recipe layer! 🎯"
                    }
                } else {
                    highlightIndex = nextMove.from
                    if stepIndex == 0 {
                        promptText = "Tap to start the recipe chain 🧪"
                    } else if stepIndex == solution.count - 1 {
                        promptText = "Tap the buffer bottle to finish 🧪"
                    } else {
                        promptText = "Tap the next ingredient bottle 🧪"
                    }
                }
            }
        } else {
            if isDestinationPhase {
                highlightIndex = nextMove.to
                if stepIndex == 0 {
                    promptText = "Tap an empty bottle to pour"
                } else if stepIndex == solution.count - 1 {
                    promptText = "Pour to finish the level! 🎉"
                } else {
                    promptText = "Pour matching colors together 💧"
                }
            } else {
                highlightIndex = nextMove.from
                promptText = "Tap this bottle to pick it up"
            }
        }

        guard bottles.indices.contains(highlightIndex) else {
            // A stale tutorial solution must never index into a rebuilt board.
            dismissTutorial()
            return
        }

        let b = bottles[highlightIndex]
        let pos = convert(b.restingPosition, from: boardLayer)
        let handTargetPos = CGPoint(x: pos.x + b.bottleWidth * 0.40, y: pos.y + b.bottleHeight * 0.36)

        // Get or create root tutorial node
        let tutNode: SKNode
        if let existing = childNode(withName: "tutorialNode") {
            tutNode = existing
        } else {
            tutNode = SKNode()
            tutNode.name = "tutorialNode"
            tutNode.zPosition = 180
            addChild(tutNode)
        }

        // 1. Warm Glowing Pedestal on Shelf
        tutNode.childNode(withName: "tutorialPedestal")?.removeFromParent()
        let pedestal = SKShapeNode(ellipseOf: CGSize(width: b.bottleWidth * 1.08, height: 16))
        pedestal.name = "tutorialPedestal"
        pedestal.position = CGPoint(x: pos.x, y: pos.y + 4)
        pedestal.fillColor = Theme.star.withAlphaComponent(0.24)
        pedestal.strokeColor = Theme.star.withAlphaComponent(0.65)
        pedestal.lineWidth = 1.2

        let glowPulse = SKAction.repeatForever(.sequence([
            .group([
                .scale(to: 1.14, duration: 0.65),
                .fadeAlpha(to: 1.0, duration: 0.65)
            ]),
            .group([
                .scale(to: 0.94, duration: 0.65),
                .fadeAlpha(to: 0.45, duration: 0.65)
            ])
        ]))
        glowPulse.timingMode = .easeInEaseOut
        pedestal.run(glowPulse)
        tutNode.addChild(pedestal)

        // 2. Realistic Hand with Curved Arc Flight & Step-Aside (Always Visible)
        let handNode: SKNode
        let isExistingHand: Bool
        if let existingHand = tutNode.childNode(withName: "tutorialHand") {
            handNode = existingHand
            isExistingHand = true
        } else {
            handNode = makeHandNode()
            tutNode.addChild(handNode)
            isExistingHand = false
        }

        handNode.removeAllActions()
        handNode.alpha = 1.0
        handNode.zRotation = 0.0

        if isExistingHand {
            // Smooth natural curved arc flight from current position to new bottle
            let startPos = handNode.position
            let destPos = handTargetPos
            let dx = destPos.x - startPos.x
            let dy = destPos.y - startPos.y
            let dist = hypot(dx, dy)

            if dist > 14 {
                let duration = max(0.36, min(0.52, Double(dist) / 460.0))
                let midX = (startPos.x + destPos.x) * 0.5
                let midY = max(startPos.y, destPos.y) + 36.0
                let arcPath = CGMutablePath()
                arcPath.move(to: startPos)
                arcPath.addQuadCurve(to: destPos, control: CGPoint(x: midX, y: midY))

                let followArc = SKAction.follow(arcPath, asOffset: false, orientToPath: false, duration: duration)
                followArc.timingMode = .easeInEaseOut

                let tiltAngle: CGFloat = dx > 0 ? -0.14 : 0.14
                let tilt = SKAction.sequence([
                    .rotate(toAngle: tiltAngle, duration: duration * 0.5),
                    .rotate(toAngle: 0.0, duration: duration * 0.5)
                ])
                tilt.timingMode = .easeInEaseOut

                let flight = SKAction.group([followArc, tilt])

                if isDestinationPhase {
                    // Arrive at destination bottle, tap once, then STEP ASIDE slightly
                    let sequence = SKAction.sequence([
                        flight,
                        makeSingleTapAction(),
                        makeStepAsideAction()
                    ])
                    handNode.run(sequence)
                } else {
                    let sequence = SKAction.sequence([
                        flight,
                        makeContinuousTapAction()
                    ])
                    handNode.run(sequence)
                }
            } else {
                if isDestinationPhase {
                    handNode.run(.sequence([makeSingleTapAction(), makeStepAsideAction()]))
                } else {
                    handNode.run(makeContinuousTapAction())
                }
            }
        } else {
            // First entry: start slightly below and rise naturally
            let enterStartPos = CGPoint(x: handTargetPos.x + 20, y: handTargetPos.y - 45)
            handNode.position = enterStartPos
            handNode.alpha = 1.0
            let riseUp = SKAction.move(to: handTargetPos, duration: 0.35)
            riseUp.timingMode = .easeOut

            if isDestinationPhase {
                handNode.run(.sequence([riseUp, makeSingleTapAction(), makeStepAsideAction()]))
            } else {
                handNode.run(.sequence([riseUp, makeContinuousTapAction()]))
            }
        }

        // 3. Ultra-Clean Floating Top Pill
        tutNode.childNode(withName: "tutorialPill")?.removeFromParent()
        let bannerY = movesLabel.position.y - 28
        let pillWidth = min(size.width - 48, 270)
        let pillHeight: CGFloat = 34

        let pill = SKShapeNode(rectOf: CGSize(width: pillWidth, height: pillHeight), cornerRadius: 17)
        pill.name = "tutorialPill"
        pill.position = CGPoint(x: size.width / 2, y: bannerY)
        pill.fillColor = SKColor(white: 0.0, alpha: 0.55)
        pill.strokeColor = Theme.star.withAlphaComponent(0.35)
        pill.lineWidth = 1.0

        let label = SKLabelNode(fontNamed: Theme.Font.display)
        label.text = promptText
        label.fontSize = min(12.5, pillWidth * 0.048)
        label.fontColor = .white
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.position = CGPoint.zero
        pill.addChild(label)

        // Subtle SKIP button
        let skipLabel = SKLabelNode(fontNamed: Theme.Font.body)
        skipLabel.name = "tutorialSkipButton"
        skipLabel.text = "SKIP"
        skipLabel.fontSize = 9.5
        skipLabel.fontColor = Theme.star.withAlphaComponent(0.85)
        skipLabel.verticalAlignmentMode = .center
        skipLabel.horizontalAlignmentMode = .center
        skipLabel.position = CGPoint(x: pillWidth * 0.5 - 24, y: 0)
        pill.addChild(skipLabel)

        pill.alpha = 0
        pill.run(.fadeIn(withDuration: 0.20))
        tutNode.addChild(pill)
    }

    // MARK: - Hand Construction & Motion Helpers

    private func makeHandNode() -> SKNode {
        let container = SKNode()
        container.name = "tutorialHand"

        // Soft depth shadow below hand
        let shadow = SKShapeNode(ellipseOf: CGSize(width: 26, height: 13))
        shadow.fillColor = SKColor(white: 0, alpha: 0.28)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 4, y: -15)
        shadow.zPosition = 8
        container.addChild(shadow)

        // Stylized hand glyph via UIArt
        let handGlyph = UIArt.glyph(symbol: "hand.point.up.left.fill", side: 44)
        handGlyph.zPosition = 10
        handGlyph.name = "handGlyph"
        container.addChild(handGlyph)

        // Soft golden touch ripple at fingertip
        let ripple = SKShapeNode(circleOfRadius: 9)
        ripple.name = "tapRipple"
        ripple.position = CGPoint(x: -14, y: 14)
        ripple.strokeColor = Theme.star.withAlphaComponent(0.85)
        ripple.fillColor = Theme.star.withAlphaComponent(0.20)
        ripple.lineWidth = 1.5
        ripple.zPosition = 9
        ripple.run(.repeatForever(.sequence([
            .group([
                .scale(to: 2.3, duration: 0.85),
                .fadeOut(withDuration: 0.85)
            ]),
            .group([
                .scale(to: 0.8, duration: 0.01),
                .fadeAlpha(to: 0.85, duration: 0.01)
            ])
        ])))
        container.addChild(ripple)

        return container
    }

    private func makeSingleTapAction() -> SKAction {
        let tapDown = SKAction.group([
            .moveBy(x: -6, y: 6, duration: 0.18),
            .scale(to: 0.90, duration: 0.18)
        ])
        let tapUp = SKAction.group([
            .moveBy(x: 6, y: -6, duration: 0.22),
            .scale(to: 1.0, duration: 0.22)
        ])
        return .sequence([tapDown, tapUp, .wait(forDuration: 0.10)])
    }

    private func makeStepAsideAction() -> SKAction {
        // Steps slightly aside (only ~26pt right, ~14pt down) so bottle is clear to tap
        let slideAside = SKAction.moveBy(x: 26, y: -14, duration: 0.30)
        slideAside.timingMode = .easeOut

        let gentleIdle = SKAction.repeatForever(.sequence([
            .moveBy(x: 0, y: 2.5, duration: 0.85),
            .moveBy(x: 0, y: -2.5, duration: 0.85)
        ]))
        gentleIdle.timingMode = .easeInEaseOut

        return .sequence([slideAside, gentleIdle])
    }

    private func makeContinuousTapAction() -> SKAction {
        let tap = SKAction.repeatForever(.sequence([
            .group([
                .moveBy(x: -6, y: 6, duration: 0.22),
                .scale(to: 0.90, duration: 0.22)
            ]),
            .group([
                .moveBy(x: 6, y: -6, duration: 0.28),
                .scale(to: 1.0, duration: 0.28)
            ]),
            .wait(forDuration: 0.38)
        ]))
        tap.timingMode = .easeInEaseOut
        return tap
    }

    /// When pouring starts: hand lowers down slightly near the coaster, staying fully visible!
    func hideTutorialOverlay() {
        guard let tutNode = childNode(withName: "tutorialNode") else { return }

        // Remove top pill and pedestal glow during the pour
        tutNode.childNode(withName: "tutorialPill")?.run(.sequence([
            .fadeOut(withDuration: 0.15),
            .removeFromParent()
        ]))
        tutNode.childNode(withName: "tutorialPedestal")?.run(.sequence([
            .fadeOut(withDuration: 0.15),
            .removeFromParent()
        ]))

        // Hand lowers down just a little bit (only ~45pt), staying completely in view!
        if let hand = tutNode.childNode(withName: "tutorialHand") {
            hand.removeAllActions()
            let dip = SKAction.moveBy(x: 10, y: -45, duration: 0.25)
            dip.timingMode = .easeOut
            let gentleBreathe = SKAction.repeatForever(.sequence([
                .moveBy(x: 0, y: 2.0, duration: 0.90),
                .moveBy(x: 0, y: -2.0, duration: 0.90)
            ]))
            gentleBreathe.timingMode = .easeInEaseOut
            hand.run(.sequence([dip, gentleBreathe]))
        }
    }

    /// Dismisses the tutorial completely
    func dismissTutorial() {
        if isTutorialActive {
            let steps = session.level.knownSolution?.count ?? 0
            GameAnalytics.shared.tutorialEnded(
                completed: session.isSolved || (steps > 0 && session.moveCount >= steps))
        }
        isTutorialActive = false
        if let ch = masterChapter {
            ProgressStore.shared.setHasSeenMasterTutorial(true, chapter: ch)
        } else {
            ProgressStore.shared.hasSeenTutorial = true
        }
        if let tutNode = childNode(withName: "tutorialNode") {
            tutNode.name = nil
            tutNode.run(.sequence([
                .group([
                    .moveBy(x: 0, y: -30, duration: 0.22),
                    .fadeOut(withDuration: 0.22)
                ]),
                .removeFromParent()
            ]))
        }
    }

    /// Handles taps during tutorial mode: strictly allows ONLY the guided move sequence.
    func handleTutorialTap(on index: Int) {
        guard bottles.indices.contains(index) else { return }
        guard isTutorialActive,
              let solution = session.level.knownSolution,
              session.moveCount < solution.count else {
            dismissTutorial()
            handleTap(on: index)
            return
        }

        let nextMove = solution[session.moveCount]

        // Phase 1: No bottle selected yet. ONLY the exact source bottle is permitted.
        if selectedIndex == nil {
            if index == nextMove.from {
                select(index)
            } else {
                // Any other bottle is strictly locked
                if index < bottles.count { bottles[index].playRejected() }
                haptics.fizzImpactOccurred()
            }
            return
        }

        // Phase 2: Source is selected.
        guard let source = selectedIndex else { return }

        // Tapping the same source bottle deselects it
        if source == index {
            deselect()
            return
        }

        // ONLY the exact destination bottle is permitted for pouring.
        if index == nextMove.to && session.canPour(from: source, to: index) {
            deselect()
            performPour(from: source, to: index)
        } else {
            // Any other bottle is strictly locked
            if index < bottles.count { bottles[index].playRejected() }
            haptics.fizzImpactOccurred()
        }
    }
}
