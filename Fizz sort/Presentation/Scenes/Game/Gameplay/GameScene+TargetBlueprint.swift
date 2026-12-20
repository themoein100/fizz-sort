//
//  GameScene+TargetBlueprint.swift
//  Fizz sort
//
//  Created by Moein on 26/08/2026.
//

import SpriteKit
import UIKit

extension GameScene {

    // MARK: - Miniature Solved Board Screenshot Replica

    static let targetBlueprintNodeName = "targetBlueprintBar"

    struct TargetBlueprintMetrics {
        let plaqueW: CGFloat
        let plaqueH: CGFloat
        let plaqueCenterY: CGFloat
        let plaqueBottomY: CGFloat
        let rows: [Int]
        let miniW: CGFloat
        let miniH: CGFloat
        let rowTotalH: CGFloat
        let headerH: CGFloat
        let shelfH: CGFloat
        let spacingRatio: CGFloat
    }

    func computeTargetBlueprintMetrics() -> TargetBlueprintMetrics? {
        guard let targetPattern = session?.level.targetPattern, !targetPattern.isEmpty else {
            return nil
        }

        let recipeCount = targetPattern.count
        let rows: [Int]
        if recipeCount <= 5 {
            rows = [recipeCount]
        } else {
            let half = (recipeCount + 1) / 2
            rows = [half, recipeCount - half]
        }
        let rowCount = rows.count
        let maxRowBottles = rows.max() ?? 1

        let screenW = size.width
        let aspect = gameMode.bottleAspect

        // Compact, elegant plaque width
        let maxPlaqueW = min(screenW - 32.0, 320.0)

        let spacingRatio: CGFloat = 1.30
        let miniW: CGFloat
        if rowCount == 1 {
            let fitW = (maxPlaqueW - 28.0) / (CGFloat(max(1, maxRowBottles - 1)) * spacingRatio + 1.0)
            miniW = min(22.0, max(15.0, fitW))
        } else {
            let fitW = (maxPlaqueW - 28.0) / (CGFloat(max(1, maxRowBottles - 1)) * spacingRatio + 1.0)
            miniW = min(17.0, max(13.0, fitW))
        }
        let miniH = miniW * aspect

        let shelfH: CGFloat = 3.5
        let rowGap: CGFloat = 4.0
        let rowTotalH = miniH + shelfH + rowGap
        let headerH: CGFloat = 16.0
        let plaqueH: CGFloat = headerH + CGFloat(rowCount) * rowTotalH + 6.0

        let pitch = miniW * spacingRatio
        let contentW = CGFloat(maxRowBottles - 1) * pitch + miniW
        let plaqueW = min(maxPlaqueW, max(190.0, contentW + 32.0))

        // Position: MUST sit cleanly below the economy pills (🪙 & ❤️) and the moves counter
        let topInset = view?.safeAreaInsets.top ?? 20
        let safeTop = size.height - topInset - 24
        let cornerDiameter = min(screenW * 0.13, 48)
        let buttonY = safeTop - cornerDiameter * 0.4
        let buttonRadius = cornerDiameter / 2
        let pillGapFromBtn: CGFloat = 6
        let fs: CGFloat = min(13, screenW * 0.033)
        let pillH: CGFloat = fs + 12
        let pillBottomY = buttonY - (buttonRadius + pillGapFromBtn + pillH)

        let movesBottomY = movesLabel.position.y - movesLabel.fontSize

        let maxCardTopY = min(pillBottomY, movesBottomY) - 6.0
        let plaqueCenterY = maxCardTopY - plaqueH / 2.0
        let plaqueBottomY = plaqueCenterY - plaqueH / 2.0

        return TargetBlueprintMetrics(
            plaqueW: plaqueW,
            plaqueH: plaqueH,
            plaqueCenterY: plaqueCenterY,
            plaqueBottomY: plaqueBottomY,
            rows: rows,
            miniW: miniW,
            miniH: miniH,
            rowTotalH: rowTotalH,
            headerH: headerH,
            shelfH: shelfH,
            spacingRatio: spacingRatio
        )
    }

    func updateTargetBlueprintDisplay() {
        hudLayer.childNode(withName: Self.targetBlueprintNodeName)?.removeFromParent()

        guard let targetPattern = session?.level.targetPattern, !targetPattern.isEmpty,
              let metrics = computeTargetBlueprintMetrics() else {
            return
        }

        let container = SKNode()
        container.name = Self.targetBlueprintNodeName
        container.zPosition = 5

        let plaqueW = metrics.plaqueW
        let plaqueH = metrics.plaqueH
        let plaqueCenterY = metrics.plaqueCenterY
        let rows = metrics.rows
        let rowCount = rows.count
        let capacity = session.board.tubes.first?.capacity ?? 4
        let screenW = size.width
        let sil = gameMode.silhouette
        let miniW = metrics.miniW
        let miniH = metrics.miniH
        let shelfH = metrics.shelfH
        let rowGap: CGFloat = 4.0
        let rowTotalH = metrics.rowTotalH
        let headerH = metrics.headerH
        let spacingRatio = metrics.spacingRatio

        // 1. Outer Bloom / Ambient Aqua Aura
        let bloom = SKShapeNode(rectOf: CGSize(width: plaqueW + 6, height: plaqueH + 6), cornerRadius: 16)
        bloom.fillColor = .clear
        bloom.strokeColor = Theme.aqua.withAlphaComponent(0.18)
        bloom.lineWidth = 4
        bloom.position = CGPoint(x: screenW / 2, y: plaqueCenterY)
        bloom.zPosition = 0
        container.addChild(bloom)

        // 2. Alchemical Tablet Plaque (Deep Aquatic Sapphire & Gold Trim)
        let plaque = SKShapeNode(rectOf: CGSize(width: plaqueW, height: plaqueH), cornerRadius: 14)
        plaque.name = "blueprintCard"
        plaque.fillColor = SKColor(red: 0.04, green: 0.16, blue: 0.25, alpha: 0.95)
        plaque.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.85)
        plaque.lineWidth = 1.6
        plaque.position = CGPoint(x: screenW / 2, y: plaqueCenterY)
        plaque.zPosition = 1
        container.addChild(plaque)

        // 3. Inner Blueprint Frame
        let innerW = plaqueW - 6
        let innerH = plaqueH - 6
        let innerFrame = SKShapeNode(rectOf: CGSize(width: innerW, height: innerH), cornerRadius: 11)
        innerFrame.fillColor = SKColor(red: 0.03, green: 0.12, blue: 0.20, alpha: 0.60)
        innerFrame.strokeColor = Theme.outline.withAlphaComponent(0.40)
        innerFrame.lineWidth = 0.8
        innerFrame.zPosition = 1
        plaque.addChild(innerFrame)

        // 4. Subtle Alchemical Blueprint Grid Lines
        let gridLayer = SKNode()
        gridLayer.zPosition = 1
        let gridStep: CGFloat = 16.0
        let halfW = innerW / 2 - 3
        let halfH = innerH / 2 - 3

        var gx = -halfW + gridStep
        while gx < halfW {
            let line = SKShapeNode(rectOf: CGSize(width: 0.6, height: innerH - 6))
            line.fillColor = Theme.aqua.withAlphaComponent(0.06)
            line.strokeColor = .clear
            line.position = CGPoint(x: gx, y: 0)
            gridLayer.addChild(line)
            gx += gridStep
        }

        var gy = -halfH + gridStep
        while gy < halfH {
            let line = SKShapeNode(rectOf: CGSize(width: innerW - 6, height: 0.6))
            line.fillColor = Theme.aqua.withAlphaComponent(0.06)
            line.strokeColor = .clear
            line.position = CGPoint(x: 0, y: gy)
            gridLayer.addChild(line)
            gy += gridStep
        }
        innerFrame.addChild(gridLayer)

        // 5. Ornate Brass Corner Rivets
        let rivetRadius: CGFloat = 2.0
        let rx = innerW / 2 - 4.5
        let ry = innerH / 2 - 4.5
        let cornerPositions = [
            CGPoint(x: -rx, y: ry),
            CGPoint(x: rx, y: ry),
            CGPoint(x: -rx, y: -ry),
            CGPoint(x: rx, y: -ry)
        ]
        for cpos in cornerPositions {
            let rivet = SKShapeNode(circleOfRadius: rivetRadius)
            rivet.fillColor = UIArt.Ink.gold
            rivet.strokeColor = Theme.ink.withAlphaComponent(0.70)
            rivet.lineWidth = 0.6
            rivet.position = cpos
            rivet.zPosition = 4
            innerFrame.addChild(rivet)
        }

        // 6. Target Snapshot Header Ribbon
        let ribbonW: CGFloat = min(200, innerW * 0.80)
        let ribbonH: CGFloat = 15.0
        let ribbon = SKShapeNode(rectOf: CGSize(width: ribbonW, height: ribbonH), cornerRadius: ribbonH / 2)
        ribbon.fillColor = Theme.tabBarSelected.withAlphaComponent(0.92)
        ribbon.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.65)
        ribbon.lineWidth = 0.8
        ribbon.position = CGPoint(x: 0, y: plaqueH / 2 - 10.5)
        ribbon.zPosition = 5
        plaque.addChild(ribbon)

        let headerBanner = SKLabelNode(fontNamed: Theme.Font.display)
        headerBanner.text = "🎯 TARGET BLUEPRINT · TAP TO ZOOM 🔍"
        headerBanner.fontSize = min(8.5, screenW * 0.024)
        headerBanner.fontColor = UIArt.Ink.cream
        headerBanner.verticalAlignmentMode = .center
        headerBanner.horizontalAlignmentMode = .center
        headerBanner.position = CGPoint(x: 0, y: 0)
        headerBanner.zPosition = 1
        ribbon.addChild(headerBanner)

        // 7. Match evaluation: which target recipes are currently achieved on board
        var tubeMatched = [Bool](repeating: false, count: targetPattern.count)
        var remainingTargetIndices = Array(0..<targetPattern.count)
        for tube in session.board.tubes where !tube.isEmpty {
            if let matchIdx = remainingTargetIndices.firstIndex(where: { targetPattern[$0] == tube.colors }) {
                let targetId = remainingTargetIndices[matchIdx]
                tubeMatched[targetId] = true
                remainingTargetIndices.remove(at: matchIdx)
            }
        }

        // 8. Render the exact miniature solved board with real BottleNodes & real ShelfArt
        var tubeCursor = 0
        let contentAreaH = plaqueH - headerH - 6.0
        let totalGridH = CGFloat(rowCount) * rowTotalH - rowGap
        let topOffset = max(0, (contentAreaH - totalGridH) / 2.0)
        let startY = (plaqueH / 2 - headerH - 3.0) - topOffset

        for (r, countInRow) in rows.enumerated() {
            let rowBaseY = startY - CGFloat(r) * rowTotalH - miniH
            let pitch = miniW * spacingRatio
            let rowWidth = CGFloat(countInRow - 1) * pitch + miniW
            let rowStartX = -rowWidth / 2 + miniW / 2

            // Wooden Shelf Plank under mini bottles
            let plankW = rowWidth + miniW * 0.8
            let plank = SKSpriteNode(
                texture: ShelfArt.texture(width: plankW, height: shelfH),
                size: CGSize(width: plankW, height: shelfH)
            )
            plank.position = CGPoint(x: 0, y: rowBaseY - shelfH / 2 + 0.5)
            plank.zPosition = 2
            plaque.addChild(plank)

            for col in 0..<countInRow where tubeCursor < targetPattern.count {
                let tubeIdx = tubeCursor
                tubeCursor += 1

                let targetColors = targetPattern[tubeIdx]
                let isMatched = (tubeIdx < tubeMatched.count) ? tubeMatched[tubeIdx] : false

                let miniX = rowStartX + CGFloat(col) * pitch
                let miniHolder = SKNode()
                miniHolder.position = CGPoint(x: miniX, y: rowBaseY)
                miniHolder.zPosition = 3
                plaque.addChild(miniHolder)

                // Miniature BottleNode
                let miniBottle = BottleNode(
                    index: tubeIdx,
                    capacity: capacity,
                    width: miniW,
                    height: miniH,
                    silhouette: sil,
                    allowsCaps: false,
                    isHeroVessel: false
                )
                miniBottle.setContents(targetColors)
                miniBottle.position = .zero
                miniBottle.zPosition = 2
                miniHolder.addChild(miniBottle)

                // Solved Aura & Green Checkmark badge when matched on board
                if isMatched {
                    let aura = SKShapeNode(rectOf: CGSize(width: miniW + 4, height: miniH + 4), cornerRadius: 6)
                    aura.fillColor = UIArt.Ink.gold.withAlphaComponent(0.22)
                    aura.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.92)
                    aura.lineWidth = 1.2
                    aura.position = CGPoint(x: 0, y: miniH / 2)
                    aura.zPosition = 1
                    miniHolder.addChild(aura)

                    let checkBadge = SKShapeNode(circleOfRadius: 6.5)
                    checkBadge.fillColor = SKColor(red: 0.15, green: 0.72, blue: 0.40, alpha: 0.98)
                    checkBadge.strokeColor = .white
                    checkBadge.lineWidth = 0.8
                    checkBadge.position = CGPoint(x: miniW / 2 - 1, y: miniH - 1)
                    checkBadge.zPosition = 10
                    miniHolder.addChild(checkBadge)

                    let checkmark = SKLabelNode(fontNamed: Theme.Font.body)
                    checkmark.text = "✓"
                    checkmark.fontSize = 8.5
                    checkmark.fontColor = .white
                    checkmark.verticalAlignmentMode = .center
                    checkmark.horizontalAlignmentMode = .center
                    checkmark.position = .zero
                    checkBadge.addChild(checkmark)
                }
            }
        }

        hudLayer.addChild(container)
    }

    // MARK: - Tap to Zoom Full-Screen Modal

    func showBlueprintZoomModal() {
        guard childNode(withName: "blueprintZoomModal") == nil,
              let targetPattern = session?.level.targetPattern,
              !targetPattern.isEmpty else { return }

        haptics.fizzImpactOccurred()

        let modal = SKNode()
        modal.name = "blueprintZoomModal"
        modal.zPosition = 1400

        // 1. Dark Blur Scrim
        let scrim = SKShapeNode(rectOf: size)
        scrim.fillColor = SKColor.black.withAlphaComponent(0.80)
        scrim.strokeColor = .clear
        scrim.position = CGPoint(x: size.width / 2, y: size.height / 2)
        scrim.zPosition = 0
        modal.addChild(scrim)

        // 2. Large Alchemical Plaque
        let modalW = min(size.width - 24, 370)
        let recipeCount = targetPattern.count
        let rows: [Int] = recipeCount <= 4 ? [recipeCount] : [(recipeCount + 1) / 2, recipeCount - (recipeCount + 1) / 2]
        let maxRow = rows.max() ?? 1
        let zoomMiniW = min(36.0, (modalW - 44) / (CGFloat(max(0, maxRow - 1)) * 1.38 + 1.0))
        let zoomMiniH = zoomMiniW * gameMode.bottleAspect
        let zoomRowTotalH = zoomMiniH + 6.0 + 10.0
        let modalH = 88.0 + CGFloat(rows.count) * zoomRowTotalH + 36.0

        let card = SKShapeNode(rectOf: CGSize(width: modalW, height: modalH), cornerRadius: 20)
        card.fillColor = SKColor(red: 0.04, green: 0.14, blue: 0.22, alpha: 0.98)
        card.strokeColor = UIArt.Ink.gold
        card.lineWidth = 2.4
        card.position = CGPoint(x: size.width / 2, y: size.height / 2)
        card.zPosition = 1
        modal.addChild(card)

        // Title
        let titleLabel = SKLabelNode(fontNamed: Theme.Font.display)
        titleLabel.text = "🎯 TARGET BLUEPRINT"
        titleLabel.fontSize = min(16, size.width * 0.044)
        titleLabel.fontColor = UIArt.Ink.gold
        titleLabel.position = CGPoint(x: 0, y: modalH / 2 - 32)
        card.addChild(titleLabel)

        let subtitleLabel = SKLabelNode(fontNamed: Theme.Font.body)
        subtitleLabel.text = "Tap anywhere to close"
        subtitleLabel.fontSize = 11.5
        subtitleLabel.fontColor = UIArt.Ink.cream.withAlphaComponent(0.70)
        subtitleLabel.position = CGPoint(x: 0, y: modalH / 2 - 48)
        card.addChild(subtitleLabel)

        // Matched calculation
        var tubeMatched = [Bool](repeating: false, count: targetPattern.count)
        var remaining = Array(0..<targetPattern.count)
        if let currentSession = session {
            for tube in currentSession.board.tubes where !tube.isEmpty {
                if let idx = remaining.firstIndex(where: { targetPattern[$0] == tube.colors }) {
                    tubeMatched[remaining[idx]] = true
                    remaining.remove(at: idx)
                }
            }
        }

        // Draw big bottles
        let startY = modalH / 2 - 68.0
        var cursor = 0
        for (r, countInRow) in rows.enumerated() {
            let rowBaseY = startY - CGFloat(r) * zoomRowTotalH - zoomMiniH
            let pitch = zoomMiniW * 1.38
            let rowWidth = CGFloat(countInRow - 1) * pitch + zoomMiniW
            let rowStartX = -rowWidth / 2 + zoomMiniW / 2

            let plankW = rowWidth + zoomMiniW * 0.8
            let plank = SKSpriteNode(
                texture: ShelfArt.texture(width: plankW, height: 5.5),
                size: CGSize(width: plankW, height: 5.5)
            )
            plank.position = CGPoint(x: 0, y: rowBaseY - 2.5)
            plank.zPosition = 2
            card.addChild(plank)

            for col in 0..<countInRow where cursor < targetPattern.count {
                let idx = cursor
                cursor += 1
                let colors = targetPattern[idx]
                let isMatched = tubeMatched[idx]

                let bx = rowStartX + CGFloat(col) * pitch
                let bHolder = SKNode()
                bHolder.position = CGPoint(x: bx, y: rowBaseY)
                bHolder.zPosition = 3
                card.addChild(bHolder)

                let bNode = BottleNode(
                    index: idx,
                    capacity: session?.board.tubes.first?.capacity ?? 4,
                    width: zoomMiniW,
                    height: zoomMiniH,
                    silhouette: gameMode.silhouette,
                    allowsCaps: false,
                    isHeroVessel: false
                )
                bNode.setContents(colors)
                bNode.zPosition = 2
                bHolder.addChild(bNode)

                if isMatched {
                    let checkBadge = SKShapeNode(circleOfRadius: 9)
                    checkBadge.fillColor = SKColor(red: 0.15, green: 0.72, blue: 0.40, alpha: 0.98)
                    checkBadge.strokeColor = .white
                    checkBadge.lineWidth = 1.0
                    checkBadge.position = CGPoint(x: zoomMiniW / 2 - 1, y: zoomMiniH - 2)
                    checkBadge.zPosition = 10
                    bHolder.addChild(checkBadge)

                    let checkmark = SKLabelNode(fontNamed: Theme.Font.body)
                    checkmark.text = "✓"
                    checkmark.fontSize = 11
                    checkmark.fontColor = .white
                    checkmark.verticalAlignmentMode = .center
                    checkmark.horizontalAlignmentMode = .center
                    checkmark.position = .zero
                    checkBadge.addChild(checkmark)
                }
            }
        }

        // Tap to dismiss button
        let closeBtn = SKShapeNode(rectOf: CGSize(width: 140, height: 28), cornerRadius: 14)
        closeBtn.fillColor = Theme.aqua.withAlphaComponent(0.22)
        closeBtn.strokeColor = Theme.aqua.withAlphaComponent(0.85)
        closeBtn.lineWidth = 1.0
        closeBtn.position = CGPoint(x: 0, y: -modalH / 2 + 22)
        closeBtn.zPosition = 5
        card.addChild(closeBtn)

        let closeLabel = SKLabelNode(fontNamed: Theme.Font.display)
        closeLabel.text = "CLOSE"
        closeLabel.fontSize = 11.0
        closeLabel.fontColor = UIArt.Ink.cream
        closeLabel.verticalAlignmentMode = .center
        closeLabel.horizontalAlignmentMode = .center
        closeBtn.addChild(closeLabel)

        modal.alpha = 0
        addChild(modal)
        modal.run(.fadeIn(withDuration: 0.20))
    }

    func dismissBlueprintZoomModal() {
        guard let modal = childNode(withName: "blueprintZoomModal") else { return }
        modal.name = nil
        modal.run(.sequence([
            .fadeOut(withDuration: 0.16),
            .removeFromParent()
        ]))
    }
}
