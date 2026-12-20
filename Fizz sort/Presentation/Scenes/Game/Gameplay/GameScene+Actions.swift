//
//  GameScene+Actions.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension GameScene {

    // MARK: - Buttons

    func performUndo() {
        guard !isAnimating else { return }
        let cost = ActionCost.undo
        guard EconomyStore.shared.coins >= cost else {
            showNeedCoinsCard(for: .undo)
            return
        }
        guard EconomyStore.shared.spendCoins(cost) else { return }
        // Update the purse before the board animation so the deduction feels
        // immediate, including when the undo later needs to be refunded.
        refreshHUD()
        guard session.undo() else {
            // Coins already spent but action invalid — refund
            EconomyStore.shared.addCoins(cost)
            refreshHUD()
            return
        }
        GameAnalytics.shared.actionBought(.undo)
        deselect()
        clearHint()
        if bottles.count == session.board.tubeCount + 1 {
            removeExtraBottle()
        } else {
            syncBoard()
        }
        invalidateProactiveSolvabilityProbe()
        refreshHUD()
        haptics.fizzImpactOccurred()
        startProactiveSolvabilityProbe()
    }

    func performRestart() {
        guard !isAnimating else { return }
        deselect()
        clearHint()
        GameAnalytics.shared.levelRestarted(session: session)
        session.restart()
        invalidateProactiveSolvabilityProbe()
        rebuildBottles()
        refreshHUD()
        startProactiveSolvabilityProbe()
    }

    func performExtraBottle() {
        guard !isAnimating else { return }
        let cost = ActionCost.extraBottle
        guard EconomyStore.shared.coins >= cost else {
            showNeedCoinsCard(for: .extraBottle)
            return
        }
        guard EconomyStore.shared.spendCoins(cost) else { return }
        guard session.addExtraBottle() else {
            EconomyStore.shared.addCoins(cost)
            return
        }
        GameAnalytics.shared.actionBought(.extraBottle)
        refreshHUD()
        invalidateProactiveSolvabilityProbe()
        deselect()
        clearHint()
        insertNewBottle()
        refreshHUD()
        startProactiveSolvabilityProbe()
    }

    /// Picks up the source as if it had been tapped and rings the destination
    /// with a curved arrow, so one more tap finishes the move. Deliberately
    /// moves nothing: a `moveBy` here fights the pick-up animation on the same
    /// node and leaves the bottle at the wrong height.
    /// Picks up the source bottle and draws a clean, restrained arc to the
    /// destination bottle mouth, making the next move immediately obvious.
    func performHint() {
        guard !isAnimating else { return }
        let cost = ActionCost.hint
        guard EconomyStore.shared.coins >= cost else {
            showNeedCoinsCard(for: .hint)
            return
        }
        guard let move = session.hint() else {
            showToast("No moves available — try Undo or +Bottle!")
            return
        }
        guard EconomyStore.shared.spendCoins(cost) else { return }
        GameAnalytics.shared.actionBought(.hint)
        // The coin total changes as soon as the player buys the hint, not
        // after they eventually follow it.
        refreshHUD()
        deselect()
        clearHint()

        // Select and lift the source bottle so the player instantly sees what to pick up:
        select(move.from)

        bottles[move.from].setHintTarget(true)
        bottles[move.to].setHintTarget(true)
        hintedIndex = move.to
        hintedSourceIndex = move.from
        addChild(makeHintArrow(from: bottles[move.from], to: bottles[move.to]))
        AudioService.shared.play(.tap)
    }

    /// A clean, beautifully curved arrow from the source lip to the target mouth.
    /// Strictly bounded so it never overshoots into shelves above.
    private func makeHintArrow(from source: BottleNode, to target: BottleNode) -> SKNode {
        let container = SKNode()
        container.name = "hintArrow"
        container.zPosition = 60

        // Source mouth position (account for current bottle position / selection lift)
        let start = CGPoint(x: source.position.x,
                            y: source.position.y + source.bottleHeight * 1.04)
        // Target mouth position
        let end = CGPoint(x: target.restingPosition.x,
                          y: target.restingPosition.y + target.bottleHeight * 1.04)

        let dx = end.x - start.x
        let dy = end.y - start.y
        let dist = hypot(dx, dy)

        // Restrained lift: proportional to horizontal span, capped at 42pt so it
        // stays strictly within the lane between the two bottles and never
        // overshoots into upper or lower shelves.
        let arcLift: CGFloat
        if abs(dy) > source.bottleHeight * 0.5 {
            // Vertical / cross-shelf move: gentle sideways curve rather than vertical overshoot
            arcLift = min(32, max(18, dist * 0.12))
        } else {
            // Same shelf move: standard clean arc above the bottles
            arcLift = min(42, max(22, abs(dx) * 0.22))
        }

        let midX = (start.x + end.x) * 0.5
        let midY = max(start.y, end.y) + arcLift
        let control = CGPoint(x: midX, y: midY)

        let curve = CGMutablePath()
        curve.move(to: start)
        curve.addQuadCurve(to: end, control: control)

        // Outer glow
        let glow = SKShapeNode(path: curve)
        glow.strokeColor = Theme.hint.withAlphaComponent(0.40)
        glow.lineWidth = 6
        glow.lineCap = .round
        glow.fillColor = .clear
        container.addChild(glow)

        // Core bright line
        let line = SKShapeNode(path: curve)
        line.strokeColor = Theme.hint
        line.lineWidth = 2.8
        line.lineCap = .round
        line.fillColor = .clear
        container.addChild(line)

        // Arrowhead pointing along the tangent as the curve arrives at the target mouth
        let tangent = CGPoint(x: end.x - control.x, y: end.y - control.y)
        let angle = atan2(tangent.y, tangent.x)
        let headSize = max(10, min(16, source.bottleWidth * 0.22))
        let head = CGMutablePath()
        head.move(to: .zero)
        head.addLine(to: CGPoint(x: -headSize * 1.1, y: headSize * 0.55))
        head.addLine(to: CGPoint(x: -headSize * 0.7, y: 0))
        head.addLine(to: CGPoint(x: -headSize * 1.1, y: -headSize * 0.55))
        head.closeSubpath()

        let arrow = SKShapeNode(path: head)
        arrow.fillColor = Theme.hint
        arrow.strokeColor = .clear
        arrow.position = end
        arrow.zRotation = angle
        container.addChild(arrow)

        container.run(.repeatForever(.sequence([
            .fadeAlpha(to: 0.40, duration: 0.40),
            .fadeAlpha(to: 1.00, duration: 0.40)
        ])))
        return container
    }

    func clearHint() {
        childNode(withName: "hintArrow")?.removeFromParent()
        for index in [hintedIndex, hintedSourceIndex].compactMap({ $0 }) where index < bottles.count {
            bottles[index].setHintTarget(false)
        }
        hintedIndex = nil
        hintedSourceIndex = nil
    }
}
