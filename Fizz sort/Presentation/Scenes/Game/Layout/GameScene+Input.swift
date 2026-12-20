//
//  GameScene+Input.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension GameScene {

    // MARK: - Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }

        // The out-of-coins card is opened from the pause card's own layer and
        // sits above it, so it gets first refusal on the touch.
        if handleCoinCardTouch(touch) { return }

        // The pause card sits over everything, so it gets the touch first.
        if handlePauseTouch(touch) { return }

        // Deadlock recovery overlay: intercept taps before anything else.
        if let overlay = childNode(withName: "deadlockOverlay") {
            let pointInOverlay = touch.location(in: overlay)
            for i in 0...3 {
                if let btn = overlay.childNode(withName: "dlBtn_\(i)") as? SKShapeNode,
                   btn.contains(pointInOverlay) {
                    let scale = SKAction.sequence([
                        .scale(to: 0.88, duration: 0.08),
                        .scale(to: 1.0, duration: 0.08)
                    ])
                    btn.run(scale)
                    handleDeadlockTap(buttonIndex: i)
                    return
                }
            }
            return
        }

        // Blueprint zoom modal tap to dismiss
        if childNode(withName: "blueprintZoomModal") != nil {
            dismissBlueprintZoomModal()
            return
        }

        // Tap Target Blueprint card to zoom in!
        let touchPt = touch.location(in: self)
        let touchedNodes = nodes(at: touchPt)
        if touchedNodes.contains(where: {
            $0.name == Self.targetBlueprintNodeName ||
            $0.name == "blueprintCard" ||
            $0.parent?.name == Self.targetBlueprintNodeName ||
            $0.parent?.name == "blueprintCard"
        }) {
            showBlueprintZoomModal()
            return
        }

        // The win card owns its own buttons.
        if let celebration = childNode(withName: "winOverlay") as? WinCelebration {
            _ = celebration.handleTouch(touch)
            return
        }

        // Tutorial skip button
        if childNode(withName: "tutorialNode") != nil {
            let pt = touch.location(in: self)
            if nodes(at: pt).contains(where: { $0.name == "tutorialSkipButton" }) {
                haptics.fizzImpactOccurred()
                dismissTutorial()
                return
            }
        }

        let hudPoint = touch.location(in: hudLayer)

        // Corner buttons: back and pause.
        for name in ["backButton", "pauseButton"] {
            if let corner = hudLayer.childNode(withName: name) as? ButtonNode,
               corner.contains(scenePoint: hudPoint) {
                corner.flash()
                corner.action()
                return
            }
        }

        // The level title doubles as the way back to the map.
        if abs(hudPoint.x - levelLabel.position.x) < size.width * 0.34,
           abs(hudPoint.y - levelLabel.position.y) < levelLabel.fontSize * 0.9 {
            showLevelMap()
            return
        }

        for button in buttons where button.contains(scenePoint: hudPoint) {
            // Lock bottom buttons during Level 1 tutorial
            if session.level.number == 1 && isTutorialActive {
                haptics.fizzImpactOccurred()
                return
            }
            button.flash()
            button.action()
            return
        }

        // The board is built on a background queue, so for the frame or two a
        // cold level takes there is nothing on the shelves to tap yet. Back and
        // pause above still work.
        guard session != nil, !isAnimating else { return }
        guard let index = bottleIndex(at: touch.location(in: self)) else {
            deselect()
            return
        }
        handleTap(on: index)
    }

    /// Generous hit testing: tests in each bottle's oriented local space so tilted,
    /// oversized, and standard glassware register taps anywhere on the body or rim.
    private func bottleIndex(at point: CGPoint) -> Int? {
        var best: (index: Int, distance: CGFloat)?
        for bottle in bottles {
            let local = bottle.convert(point, from: self)
            let halfW = bottle.bottleWidth * 0.5
            let h = bottle.bottleHeight
            guard abs(local.x) <= halfW * 1.38,
                  local.y >= -16, local.y <= h + 16 else { continue }
            let dist = hypot(local.x, local.y - h * 0.5)
            if best == nil || dist < best!.distance {
                best = (bottle.index, dist)
            }
        }
        return best?.index
    }

    func handleTap(on index: Int) {
        Logger.shared.d("Tap", "tapped \(session.bottleDescription(index)) selected=\(selectedIndex.map(String.init) ?? "none") level=\(session.level.number) moves=\(session.moveCount)")

        // On level 1 every tap goes through the guided path while tutorial is active.
        if session.level.number == 1 && isTutorialActive {
            clearHint()
            handleTutorialTap(on: index)
            return
        }

        guard let source = selectedIndex else {
            if bottles[index].isFrozen {
                Logger.shared.d("Tap", "select refused: B\(index) is frozen")
                bottles[index].playFrozenShiver()
                AudioService.shared.play(.warning)
                notificationHaptics.fizzNotificationOccurred(.warning)
                showToast("🧊 Complete any bottle to thaw this one!")
                return
            }
            // The board rules are the sole authority for moves. Visual caps
            // can finish their animation one frame later than the board, so
            // using the node's lock state here could reject a valid same-color
            // pour even though `Board.canPour` accepts it.
            guard !session.board[index].isEmpty,
                  !session.moveRules.frozen.contains(index),
                  !session.board.receiveOnlyIndices(session.moveRules).contains(index) else {
                let why = session.board[index].isEmpty ? "bottle is empty"
                    : session.moveRules.frozen.contains(index) ? "bottle is frozen"
                    : "bottle is receive-only (hero/vessel)"
                Logger.shared.d("Tap", "select refused: \(why) — \(session.bottleDescription(index))")
                bottles[index].playRejected()
                AudioService.shared.play(.warning)
                haptics.fizzImpactOccurred(intensity: 0.5)
                return
            }
            Logger.shared.d("Tap", "selected \(session.bottleDescription(index))")
            select(index)
            AudioService.shared.play(.tap)
            haptics.fizzImpactOccurred(intensity: 0.6)
            return
        }

        if source == index {
            // A hint already lifted its source. Tapping that same bottle is a
            // confirmation, not a cancellation: keep it lifted and leave the
            // highlighted destination visible until the player completes the
            // suggested pour.
            if hintedSourceIndex == index { return }
            clearHint()
            deselect()
            return
        }

        if bottles[index].isFrozen {
            Logger.shared.d("Tap", "pour \(source)>\(index) refused: destination is frozen (node state)")
            clearHint()
            deselect()
            bottles[index].playFrozenShiver()
            notificationHaptics.fizzNotificationOccurred(.warning)
            showToast("🧊 Complete any bottle to thaw this one!")
            return
        }

        Logger.shared.d("Pour", "try \(source)>\(index): \(session.pourRejectionReason(from: source, to: index)) | from \(session.bottleDescription(source)) | to \(session.bottleDescription(index))")

        if session.canPour(from: source, to: index) {
            // The hint remains on screen right up to this successful move.
            clearHint()
            deselect()
            guard isCurrentBoardClearedForNextMove() else {
                Logger.shared.w("Pour", "legal pour \(source)>\(index) blocked: board not cleared for next move (solvability probe / rescue in progress)")
                return
            }
            performPour(from: source, to: index)
            return
        }

        // The pour will not go. Put down source bottle.
        clearHint()
        deselect()
        if session.board[index].isFull {
            bottles[index].playRejected()
            notificationHaptics.fizzNotificationOccurred(.warning)
        } else if session.board[index].isEmpty ||
                    session.moveRules.frozen.contains(index) ||
                    session.board.receiveOnlyIndices(session.moveRules).contains(index) {
            bottles[index].playRejected()
            notificationHaptics.fizzNotificationOccurred(.warning)
        } else {
            select(index)
        }
    }

    func select(_ index: Int) {
        selectedIndex = index
        bottles[index].zPosition = 50
        bottles[index].setSelected(true, liftHeight: bottles[index].bottleHeight * Self.selectionLift)
        haptics.fizzImpactOccurred()
        updateTutorialOverlay()
    }

    func deselect() {
        guard let index = selectedIndex, index < bottles.count else {
            selectedIndex = nil
            updateTutorialOverlay()
            return
        }
        selectedIndex = nil
        bottles[index].setSelected(false, liftHeight: 0)
        bottles[index].zPosition = 5
        updateTutorialOverlay()
    }
}
