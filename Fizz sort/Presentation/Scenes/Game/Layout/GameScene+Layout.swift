//
//  GameScene+Layout.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension GameScene {

    /// Builds the node for one tube at the sizes the current layout wants.
    private func makeBottle(at index: Int, layout: BoardLayout) -> BottleNode {
        let isHeroVessel = session.level.heroIndices.contains(index)
        let isNoveltyBottle = session.level.noveltyIndices.contains(index)
        let size = isHeroVessel ? layout.vesselSize : layout.bottleSize

        let sil: Silhouette
        if isHeroVessel, LevelGenerator.usesNoveltyVessel(forLevel: session.level.number, mode: gameMode) {
            let heroSorted = session.level.heroIndices.sorted()
            let offset = (session.level.isDualHeroLevel && index == heroSorted.last) ? 1 : 0
            sil = .vessel(heroShape(ordinalOffset: offset))
        } else if isNoveltyBottle {
            let shape = VesselShapeCatalog.shape(forLevel: session.level.number,
                                                 mode: gameMode,
                                                 extras: IconShapeService.shared.downloaded,
                                                 ordinalOffset: index)
            sil = .vessel(shape)
        } else {
            sil = gameMode.silhouette
        }

        let bottle = BottleNode(index: index,
                                capacity: session.board[index].capacity,
                                width: size.width,
                                height: size.height,
                                silhouette: sil,
                                allowsCaps: !isHeroVessel && (session.level.targetPattern == nil) && !session.level.isKeyLevel,
                                isHeroVessel: isHeroVessel)
        bottle.setContents(session.board[index].colors,
                           hiddenMask: session.hidden[index])
        bottle.setFizz(session.fizz[index], animated: false)
        bottle.setFrozen(session.frozenTubes.contains(index), animated: false)
        bottle.zPosition = 5
        if session.level.keyBottleIndex == index, let depth = session.level.keyDepth {
            bottle.showSubmergedKey(at: depth)
        }
        return bottle
    }

    func rebuildBottles() {
        boardLayer.removeAllChildren()
        bottles = []

        let count = session.board.tubeCount
        let layout = boardLayout()

        for index in 0..<count {
            let bottle = makeBottle(at: index, layout: layout)
            boardLayer.addChild(bottle)
            bottles.append(bottle)
        }
        layoutBottles(skipShelves: true)

        // Put shelves down, with contact shadows fading in when each bottle drops in
        let container = SKNode()
        container.name = "shelves"
        container.zPosition = -1

        let rows = computeShelfRows(for: bottles, metrics: layout.bottleSize)
        for row in rows {
            let plank = SKSpriteNode(texture: ShelfArt.texture(width: row.plankWidth, height: row.plankHeight),
                                     size: CGSize(width: row.plankWidth, height: row.plankHeight))
            plank.position = row.plankPosition
            plank.zPosition = 0
            container.addChild(plank)



            for info in row.bottleInfos {
                let shadow = ShelfArt.contactShadow(width: info.width)
                shadow.position = CGPoint(x: info.x, y: row.baseY + 1)
                shadow.name = "shadow_\(info.index)"
                shadow.alpha = 0
                shadow.setScale(0.35)
                let delay = Double(info.index) * 0.035 + 0.16
                shadow.run(.sequence([
                    .wait(forDuration: delay),
                    .group([.fadeIn(withDuration: 0.18),
                            .scale(to: 1.0, duration: 0.18)])
                ]))
                container.addChild(shadow)
            }
        }
        boardLayer.addChild(container)

        // Bottles drop in from above so a new level has some life to it.
        for (order, bottle) in bottles.enumerated() {
            let destination = bottle.restingPosition
            bottle.zRotation = bottle.restingRotation
            bottle.position = CGPoint(x: destination.x, y: destination.y + size.height * 0.5)
            bottle.alpha = 0
            bottle.run(.sequence([
                .wait(forDuration: Double(order) * 0.035),
                .group([.fadeIn(withDuration: 0.16),
                        .move(to: destination, duration: 0.34)])
            ]))
        }
    }

    /// Adds the bottle the player just bought without tearing the board down.
    ///
    /// Rebuilding dropped every bottle in from off-screen again, which read as
    /// the level restarting. Here the board stays where it is: the bottles
    /// already on it shuffle across to open a gap, and the new one drops into
    /// it, the way you would push a bottle into a row on a shelf.
    func insertNewBottle() {
        let newIndex = session.board.tubeCount - 1
        guard bottles.count == newIndex else {
            rebuildBottles()
            return
        }

        // Where each bottle is standing right now, and how big it is. The
        // board has to make room, so everything ends up slightly narrower; the
        // glass textures are baked when a node is built, so the nodes are
        // remade and then animated from exactly where the old ones stood.
        let previousPositions = bottles.map(\.position)
        let previousWidth = bottles.first?.bottleWidth ?? 0
        let previousMetrics = boardLayout().bottleSize
        let oldShelfRows = computeShelfRows(for: bottles, metrics: previousMetrics)
        let oldShelves = boardLayer.childNode(withName: "shelves")

        boardLayer.removeAllChildren()
        bottles = []
        let layout = boardLayout()
        for index in 0...newIndex {
            let bottle = makeBottle(at: index, layout: layout)
            boardLayer.addChild(bottle)
            bottles.append(bottle)
        }
        layoutBottles(skipShelves: true)

        let shrink = previousWidth > 0 && layout.bottleSize.width > 0
            ? previousWidth / layout.bottleSize.width
            : 1

        for (index, bottle) in bottles.enumerated() {
            bottle.zRotation = bottle.restingRotation
            let destination = bottle.restingPosition

            guard index != newIndex else { continue }

            // Standing where it was, at the size it was, then easing over.
            bottle.position = previousPositions[index]
            if index != session.level.heroIndex { bottle.setScale(shrink) }

            let slide = SKAction.move(to: destination, duration: 0.36)
            slide.timingMode = .easeInEaseOut
            let settle = SKAction.scale(to: 1.0, duration: 0.36)
            settle.timingMode = .easeInEaseOut
            bottle.run(.sequence([
                .wait(forDuration: Double(index) * 0.012),
                .group([slide, settle])
            ]))
        }

        // The newcomer drops into the gap the others just opened.
        let newcomer = bottles[newIndex]
        let landing = newcomer.restingPosition
        newcomer.alpha = 0
        newcomer.position = CGPoint(x: landing.x, y: landing.y + newcomer.bottleHeight * 0.9)
        newcomer.setScale(0.86)
        newcomer.zPosition = 12

        let drop = SKAction.move(to: landing, duration: 0.32)
        drop.timingMode = .easeOut

        newcomer.run(.sequence([
            .wait(forDuration: 0.18),
            .group([.fadeIn(withDuration: 0.18),
                    .scale(to: 1.0, duration: 0.28),
                    drop]),
            .run { [weak self] in self?.haptics.fizzImpactOccurred(intensity: 0.8) },
            // A short squash on landing, so it reads as being set down.
            .scaleY(to: 0.93, duration: 0.07),
            .scaleY(to: 1.0, duration: 0.11),
            .run { newcomer.zPosition = 0 }
        ]))

        // Seamless shelf and shadow animations
        let newShelfRows = computeShelfRows(for: bottles, metrics: layout.bottleSize)
        if oldShelfRows.count == newShelfRows.count {
            let container = SKNode()
            container.name = "shelves"
            container.zPosition = -1

            for (rowIndex, newRow) in newShelfRows.enumerated() {
                let oldRow = oldShelfRows[rowIndex]
                let plank = SKSpriteNode(texture: ShelfArt.texture(width: newRow.plankWidth, height: newRow.plankHeight),
                                         size: CGSize(width: newRow.plankWidth, height: newRow.plankHeight))
                plank.position = oldRow.plankPosition
                let scaleX = oldRow.plankWidth > 0 && newRow.plankWidth > 0 ? oldRow.plankWidth / newRow.plankWidth : 1.0
                plank.xScale = scaleX
                plank.zPosition = 0

                let plankSlide = SKAction.move(to: newRow.plankPosition, duration: 0.36)
                plankSlide.timingMode = .easeInEaseOut
                let plankSettle = SKAction.scaleX(to: 1.0, duration: 0.36)
                plankSettle.timingMode = .easeInEaseOut
                plank.run(.group([plankSlide, plankSettle]))
                container.addChild(plank)

                for info in newRow.bottleInfos {
                    let shadow = ShelfArt.contactShadow(width: info.width)
                    shadow.name = "shadow_\(info.index)"

                    if info.index == newIndex {
                        shadow.position = CGPoint(x: info.x, y: newRow.baseY + 1)
                        shadow.alpha = 0
                        shadow.setScale(0.3)
                        shadow.run(.sequence([
                            .wait(forDuration: 0.18),
                            .group([
                                .fadeIn(withDuration: 0.28),
                                .scale(to: 1.0, duration: 0.28)
                            ]),
                            .scaleX(to: 1.10, duration: 0.07),
                            .scaleX(to: 1.0, duration: 0.11)
                        ]))
                    } else {
                        let oldX = previousPositions[info.index].x
                        shadow.position = CGPoint(x: oldX, y: oldRow.baseY + 1)
                        shadow.setScale(shrink)

                        let shadowSlide = SKAction.move(to: CGPoint(x: info.x, y: newRow.baseY + 1), duration: 0.36)
                        shadowSlide.timingMode = .easeInEaseOut
                        let shadowSettle = SKAction.scale(to: 1.0, duration: 0.36)
                        shadowSettle.timingMode = .easeInEaseOut
                        shadow.run(.sequence([
                            .wait(forDuration: Double(info.index) * 0.012),
                            .group([shadowSlide, shadowSettle])
                        ]))
                    }
                    container.addChild(shadow)
                }
            }
            boardLayer.addChild(container)
        } else {
            if let oldShelves = oldShelves {
                boardLayer.addChild(oldShelves)
                oldShelves.run(.sequence([
                    .fadeOut(withDuration: 0.26),
                    .removeFromParent()
                ]))
            }

            let container = SKNode()
            container.name = "shelves"
            container.zPosition = -1
            container.alpha = 0

            for newRow in newShelfRows {
                let plank = SKSpriteNode(texture: ShelfArt.texture(width: newRow.plankWidth, height: newRow.plankHeight),
                                         size: CGSize(width: newRow.plankWidth, height: newRow.plankHeight))
                plank.position = newRow.plankPosition
                plank.zPosition = 0
                container.addChild(plank)



                for info in newRow.bottleInfos {
                    let shadow = ShelfArt.contactShadow(width: info.width)
                    shadow.name = "shadow_\(info.index)"
                    if info.index == newIndex {
                        shadow.position = CGPoint(x: info.x, y: newRow.baseY + 1)
                        shadow.alpha = 0
                        shadow.setScale(0.3)
                        shadow.run(.sequence([
                            .wait(forDuration: 0.18),
                            .group([
                                .fadeIn(withDuration: 0.28),
                                .scale(to: 1.0, duration: 0.28)
                            ]),
                            .scaleX(to: 1.10, duration: 0.07),
                            .scaleX(to: 1.0, duration: 0.11)
                        ]))
                    } else {
                        shadow.position = CGPoint(x: info.x, y: newRow.baseY + 1)
                    }
                    container.addChild(shadow)
                }
            }
            container.run(.fadeIn(withDuration: 0.34))
            boardLayer.addChild(container)
        }
    }

    /// The visual counterpart to `insertNewBottle()`. Undoing a spare bottle
    /// smoothly animates that one bottle fading and lifting out upwards, while the
    /// remaining bottles glide back into their balanced positions with animated shelves.
    func removeExtraBottle() {
        guard let departing = bottles.last, bottles.count > session.board.tubeCount else {
            syncBoard()
            return
        }

        let previousPositions = bottles.map(\.position)
        let previousWidth = bottles.first?.bottleWidth ?? 0
        let oldShelfRows = computeShelfRows(for: bottles, metrics: boardLayout().bottleSize)
        let oldShelves = boardLayer.childNode(withName: "shelves")

        // Departing bottle lifts upwards, shrinks, and fades away smoothly (reverse of drop-in)
        departing.zPosition = 12
        let lift = SKAction.moveBy(x: 0, y: departing.bottleHeight * 0.90, duration: 0.32)
        lift.timingMode = .easeIn
        departing.run(.sequence([
            .group([
                lift,
                .fadeOut(withDuration: 0.28),
                .scale(to: 0.86, duration: 0.28)
            ]),
            .run { [weak self] in self?.haptics.fizzImpactOccurred(intensity: 0.5) },
            .removeFromParent()
        ]))

        // Remove the departing bottle from the tracking array
        bottles.removeLast()

        // Rebuild remaining bottle nodes for crisp resolution at their wider scale
        let layout = boardLayout()
        var newBottleNodes: [BottleNode] = []
        for index in 0..<session.board.tubeCount {
            let bottle = makeBottle(at: index, layout: layout)
            bottle.setContents(session.board[index].colors, hiddenMask: session.hidden[index])
            bottle.setFizz(session.fizz[index], animated: false)
            newBottleNodes.append(bottle)
        }

        // Remove previous static bottle nodes (except the departing one animating out)
        for b in bottles {
            b.removeFromParent()
        }
        bottles = newBottleNodes
        for b in bottles {
            boardLayer.addChild(b)
        }

        layoutBottles(skipShelves: true)

        let shrink = previousWidth > 0 && layout.bottleSize.width > 0
            ? previousWidth / layout.bottleSize.width
            : 1.0

        for (index, bottle) in bottles.enumerated() {
            bottle.zRotation = bottle.restingRotation
            let destination = bottle.restingPosition

            if index < previousPositions.count {
                bottle.position = previousPositions[index]
                if index != session.level.heroIndex { bottle.setScale(shrink) }
            }

            let slide = SKAction.move(to: destination, duration: 0.36)
            slide.timingMode = .easeInEaseOut
            let settle = SKAction.scale(to: 1.0, duration: 0.36)
            settle.timingMode = .easeInEaseOut
            bottle.run(.sequence([
                .wait(forDuration: Double(index) * 0.012),
                .group([slide, settle])
            ]))
        }

        // Seamless shelf and shadow animations mirroring insertNewBottle
        let newShelfRows = computeShelfRows(for: bottles, metrics: layout.bottleSize)
        if oldShelfRows.count == newShelfRows.count {
            if let oldShelves = oldShelves {
                oldShelves.removeFromParent()
            }

            let container = SKNode()
            container.name = "shelves"
            container.zPosition = -1

            for (rowIndex, newRow) in newShelfRows.enumerated() {
                let oldRow = rowIndex < oldShelfRows.count ? oldShelfRows[rowIndex] : newRow
                let plank = SKSpriteNode(texture: ShelfArt.texture(width: newRow.plankWidth, height: newRow.plankHeight),
                                         size: CGSize(width: newRow.plankWidth, height: newRow.plankHeight))
                plank.position = oldRow.plankPosition
                let scaleX = oldRow.plankWidth > 0 && newRow.plankWidth > 0 ? oldRow.plankWidth / newRow.plankWidth : 1.0
                plank.xScale = scaleX
                plank.zPosition = 0

                let plankSlide = SKAction.move(to: newRow.plankPosition, duration: 0.36)
                plankSlide.timingMode = .easeInEaseOut
                let plankSettle = SKAction.scaleX(to: 1.0, duration: 0.36)
                plankSettle.timingMode = .easeInEaseOut
                plank.run(.group([plankSlide, plankSettle]))
                container.addChild(plank)

                for info in newRow.bottleInfos {
                    let shadow = ShelfArt.contactShadow(width: info.width)
                    shadow.name = "shadow_\(info.index)"

                    if info.index < previousPositions.count {
                        let oldX = previousPositions[info.index].x
                        shadow.position = CGPoint(x: oldX, y: oldRow.baseY + 1)
                        shadow.setScale(shrink)

                        let shadowSlide = SKAction.move(to: CGPoint(x: info.x, y: newRow.baseY + 1), duration: 0.36)
                        shadowSlide.timingMode = .easeInEaseOut
                        let shadowSettle = SKAction.scale(to: 1.0, duration: 0.36)
                        shadowSettle.timingMode = .easeInEaseOut
                        shadow.run(.sequence([
                            .wait(forDuration: Double(info.index) * 0.012),
                            .group([shadowSlide, shadowSettle])
                        ]))
                    } else {
                        shadow.position = CGPoint(x: info.x, y: newRow.baseY + 1)
                    }
                    container.addChild(shadow)
                }
            }
            boardLayer.addChild(container)
        } else {
            if let oldShelves = oldShelves {
                oldShelves.run(.sequence([
                    .fadeOut(withDuration: 0.26),
                    .removeFromParent()
                ]))
            }

            let container = SKNode()
            container.name = "shelves"
            container.zPosition = -1
            container.alpha = 0

            for newRow in newShelfRows {
                let plank = SKSpriteNode(texture: ShelfArt.texture(width: newRow.plankWidth, height: newRow.plankHeight),
                                         size: CGSize(width: newRow.plankWidth, height: newRow.plankHeight))
                plank.position = newRow.plankPosition
                plank.zPosition = 0
                container.addChild(plank)



                for info in newRow.bottleInfos {
                    let shadow = ShelfArt.contactShadow(width: info.width)
                    shadow.name = "shadow_\(info.index)"
                    shadow.position = CGPoint(x: info.x, y: newRow.baseY + 1)
                    container.addChild(shadow)
                }
            }
            container.run(.fadeIn(withDuration: 0.34))
            boardLayer.addChild(container)
        }
    }

    /// Sizes and vertical extent of everything on the board.
    private struct BoardLayout {
        var bottleSize: CGSize
        var vesselSize: CGSize
        var bottlesTop: CGFloat
        var bottlesBottom: CGFloat
        var vesselBaseY: CGFloat
        var rows: [Int]
        var spacingFactor: CGFloat
        /// Columns per wing on a centerpiece board. One wing column reads best
        /// while the wings are short; a tall one splits in two.
        var wingColumns: Int = 1
    }

    /// Solves width and height separately and takes the tighter one, so the
    /// glassware keeps its proportions from an SE to an iPad.
    private func boardLayout() -> BoardLayout {
        let heroCount = session.level.heroIndices.count
        let hasVessel = heroCount > 0
        let pouringCount = session.board.tubeCount - heroCount
        let isMasterRecipe = session.level.isMasterLevel && (session.level.targetPattern != nil)
        let rows = Theme.rowSplit(for: pouringCount, style: session.level.style, isMaster: isMasterRecipe)
        let widest = max(1, rows.max() ?? 1)

        let topInset    = view?.safeAreaInsets.top    ?? 44
        let bottomInset = view?.safeAreaInsets.bottom ?? 34

        let baseTop = boardTopLimit > 0 ? boardTopLimit : size.height - (topInset + 72)
        let boardTop: CGFloat
        if isMasterRecipe, let geom = computeTargetBlueprintMetrics() {
            boardTop = min(baseTop, geom.plaqueBottomY - 18.0)
        } else {
            boardTop = baseTop
        }
        let boardBottom = boardBottomLimit > 0 ? boardBottomLimit : bottomInset + 80

        let availableH  = max(100, boardTop - boardBottom)
        let aspectRatio = gameMode.bottleAspect

        // Side margin that guarantees no bottle or shelf ever clips the screen edge
        let sideMargin: CGFloat = size.width < 380 ? 14.0 : 18.0
        let usableWidth = max(100, size.width - sideMargin * 2)

        // Dynamic spacing factor based on row density:
        let spacingFactor: CGFloat
        if widest >= 6 {
            spacingFactor = 1.20
        } else if widest == 5 {
            spacingFactor = 1.24
        } else if widest == 4 {
            spacingFactor = 1.28
        } else {
            spacingFactor = 1.34
        }

        // Flanked Arcade Laboratory Layout:
        if case .flankedLab(let placement, _) = session.level.style {
            let ordinaryCount = pouringCount
            let colCount: Int
            switch placement {
            case .center: colCount = 4
            case .left, .right: colCount = 4
            case .splitWings: colCount = ordinaryCount > 6 ? 4 : 3
            }
            let maxRows = max(2, (ordinaryCount + colCount - 2) / (colCount - 1))

            let usableW = size.width - 48
            let maxWFromCols = usableW / CGFloat(colCount + 1)
            let maxHFromRows = availableH / (1.0 + 1.28 * CGFloat(max(0, maxRows - 1)))
            let maxWFromRows = maxHFromRows / aspectRatio

            let bottleWidth = min(44.0, maxWFromCols, maxWFromRows)
            let bottleHeight = bottleWidth * aspectRatio
            let vesselSide = min(68.0, bottleWidth * 1.50)

            return BoardLayout(bottleSize: CGSize(width: bottleWidth, height: bottleHeight),
                               vesselSize: CGSize(width: vesselSide, height: vesselSide),
                               bottlesTop: boardTop,
                               bottlesBottom: boardBottom,
                               vesselBaseY: boardBottom,
                               rows: [],
                               spacingFactor: spacingFactor)
        }

        // Grand Centerpiece Layout:
        if session.level.style == .grandCenterpiece {
            let perWing = (pouringCount + 1) / 2

            // Split wings into 2 columns on each side when there are 3 or more bottles per wing
            // to fill the width evenly, creating a balanced 2-col left + center + 2-col right layout.
            let wingColumns = perWing >= 3 ? 2 : 1
            let wingRows = max(1, (perWing + wingColumns - 1) / wingColumns)

            let maxHFromRows = availableH / (CGFloat(wingRows) + 0.30 * CGFloat(wingRows - 1))
            let maxWFromRows = maxHFromRows / aspectRatio
            // Every wing column and the centerpiece between them has to fit
            // across the board. Centerpiece width is naturally 1.18x to 1.25x bottle width.
            let maxWFromCols = usableWidth / (CGFloat(wingColumns) * 2.0 + 1.8)
            let bottleWidth = min(54.0, maxWFromCols, maxWFromRows)
            let bottleHeight = bottleWidth * aspectRatio

            let heroCap = session.level.heroIndices.first.map { session.board[$0].capacity } ?? 6
            let nonHeroIdx = (0..<session.board.tubeCount).first { !session.level.heroIndices.contains($0) } ?? 0
            let regCap = max(1, session.board[nonHeroIdx].capacity)
            let capRatio = CGFloat(heroCap) / CGFloat(regCap)

            // Centerpiece dimensions:
            // Width: Natural, realistic bottle width — only 18% to 22% wider than wing bottles
            // so liquid layers have consistent physical thickness and volume!
            let grandWidth = bottleWidth * 1.20
            // Height: Proportional to hero capacity (e.g., 6 capacity vs 4 capacity = 1.5x height)
            let grandHeight = bottleHeight * max(1.15, min(1.65, capRatio))

            return BoardLayout(bottleSize: CGSize(width: bottleWidth, height: bottleHeight),
                               vesselSize: CGSize(width: grandWidth, height: grandHeight),
                               bottlesTop: boardTop,
                               bottlesBottom: boardBottom,
                               vesselBaseY: boardBottom,
                               rows: [],
                               spacingFactor: spacingFactor,
                               wingColumns: wingColumns)
        }

        // Novelty Animal Hero Levels (Single, Dual, or Triple Hero in Rows)
        let vesselSide: CGFloat
        if session.level.isTripleHeroLevel {
            vesselSide = min(size.width * 0.22, availableH * 0.20)
        } else if session.level.isDualHeroLevel {
            vesselSide = min(size.width * 0.26, availableH * 0.22)
        } else if hasVessel {
            vesselSide = min(size.width * 0.28, availableH * 0.24)
        } else {
            vesselSide = 0
        }

        let vesselGap: CGFloat = hasVessel ? 14.0 : 0
        let bottlesTop = hasVessel ? boardTop - vesselSide - vesselGap : boardTop
        let vesselBaseY = boardTop - vesselSide

        // Horizontal constraint:
        let widthFromColumns = usableWidth / (1.0 + spacingFactor * CGFloat(max(0, widest - 1)))

        // Vertical constraint:
        let gridBand = max(50, bottlesTop - boardBottom)
        let rowCount = max(1, rows.count)
        let rowSpacingFactor: CGFloat = rowCount >= 3 ? 1.22 : 1.26
        let heightFromRows = gridBand / (1.0 + rowSpacingFactor * CGFloat(max(0, rowCount - 1)))
        let widthFromRows = heightFromRows / aspectRatio

        // Bottle width is the largest size that physically fits the grid —
        // never artificially capped just because there are few bottles.
        // Hard ceiling: no wider than 38% of the screen so a 2-bottle board
        // doesn't produce comically oversized glassware.
        let hardMaxWidth: CGFloat = size.width * 0.38
        let bottleWidth = min(hardMaxWidth, widthFromColumns, widthFromRows)
        let bottleHeight = bottleWidth * aspectRatio

        return BoardLayout(bottleSize: CGSize(width: bottleWidth, height: bottleHeight),
                           vesselSize: CGSize(width: vesselSide, height: vesselSide),
                           bottlesTop: bottlesTop,
                           bottlesBottom: boardBottom,
                           vesselBaseY: vesselBaseY,
                           rows: rows,
                           spacingFactor: spacingFactor)
    }

    func layoutBottles(skipShelves: Bool = false) {
        guard !bottles.isEmpty else { return }

        let layout = boardLayout()
        let metrics = layout.bottleSize

        let ordinary = bottles.filter { !session.level.heroIndices.contains($0.index) }
        let heroSorted = session.level.heroIndices.sorted()

        // Handle Flanked Arcade Laboratory layouts:
        if case .flankedLab(let placement, _) = session.level.style {
            let topInset    = view?.safeAreaInsets.top    ?? 44
            let bottomInset = view?.safeAreaInsets.bottom ?? 34
            let topSafe    = boardTopLimit    > 0 ? boardTopLimit    : size.height - (topInset + 92.0)
            let bottomSafe = boardBottomLimit > 0 ? boardBottomLimit : bottomInset + 105.0

            // Pre-calculate column distribution to get EXACT maximum row count
            var columnPositions: [(x: CGFloat, bottles: [BottleNode])] = []

            switch placement {
            case .center:
                let leftTotal = (ordinary.count * 2 + 1) / 3
                let rightTotal = ordinary.count - leftTotal
                let useRight2 = rightTotal >= 3

                var left1: [BottleNode] = []
                var left2: [BottleNode] = []
                var right1: [BottleNode] = []
                var right2: [BottleNode] = []
                var centerHeroes: [BottleNode] = []

                for (i, bottle) in ordinary.enumerated() {
                    if i < leftTotal {
                        if i % 2 == 0 { left1.append(bottle) } else { left2.append(bottle) }
                    } else {
                        let rIndex = i - leftTotal
                        if useRight2 {
                            if rIndex % 2 == 0 { right1.append(bottle) } else { right2.append(bottle) }
                        } else {
                            right1.append(bottle)
                        }
                    }
                }
                for heroIdx in heroSorted where heroIdx < bottles.count {
                    centerHeroes.append(bottles[heroIdx])
                }

                let leftX1: CGFloat  = size.width * 0.13
                let leftX2: CGFloat  = size.width * 0.30
                let heroX: CGFloat   = size.width * 0.50
                let rightX1: CGFloat = useRight2 ? size.width * 0.70 : size.width * 0.84
                let rightX2: CGFloat = size.width * 0.87

                columnPositions.append((x: leftX1, bottles: left1))
                columnPositions.append((x: leftX2, bottles: left2))
                columnPositions.append((x: heroX, bottles: centerHeroes))
                columnPositions.append((x: rightX1, bottles: right1))
                if useRight2 { columnPositions.append((x: rightX2, bottles: right2)) }

            case .left:
                var heroCol: [BottleNode] = []
                for heroIdx in heroSorted where heroIdx < bottles.count { heroCol.append(bottles[heroIdx]) }
                var c1: [BottleNode] = []
                var c2: [BottleNode] = []
                var c3: [BottleNode] = []
                for (i, bottle) in ordinary.enumerated() {
                    if i % 3 == 0 { c1.append(bottle) }
                    else if i % 3 == 1 { c2.append(bottle) }
                    else { c3.append(bottle) }
                }
                columnPositions.append((x: size.width * 0.16, bottles: heroCol))
                columnPositions.append((x: size.width * 0.42, bottles: c1))
                columnPositions.append((x: size.width * 0.64, bottles: c2))
                columnPositions.append((x: size.width * 0.86, bottles: c3))

            case .right:
                var c1: [BottleNode] = []
                var c2: [BottleNode] = []
                var c3: [BottleNode] = []
                for (i, bottle) in ordinary.enumerated() {
                    if i % 3 == 0 { c1.append(bottle) }
                    else if i % 3 == 1 { c2.append(bottle) }
                    else { c3.append(bottle) }
                }
                var heroCol: [BottleNode] = []
                for heroIdx in heroSorted where heroIdx < bottles.count { heroCol.append(bottles[heroIdx]) }

                columnPositions.append((x: size.width * 0.14, bottles: c1))
                columnPositions.append((x: size.width * 0.36, bottles: c2))
                columnPositions.append((x: size.width * 0.58, bottles: c3))
                columnPositions.append((x: size.width * 0.84, bottles: heroCol))

            case .splitWings:
                var leftHeroCol: [BottleNode] = []
                var rightHeroCol: [BottleNode] = []
                if let h1 = heroSorted.first, h1 < bottles.count { leftHeroCol.append(bottles[h1]) }
                if heroSorted.count > 1 {
                    let h2 = heroSorted[1]
                    if h2 < bottles.count { rightHeroCol.append(bottles[h2]) }
                }

                // Generous 2-column center layout for splitWings (guarantees spacious 50pt+ breathing room!)
                var c1: [BottleNode] = []
                var c2: [BottleNode] = []
                for (i, b) in ordinary.enumerated() {
                    if i % 2 == 0 { c1.append(b) } else { c2.append(b) }
                }
                columnPositions.append((x: size.width * 0.15, bottles: leftHeroCol))
                columnPositions.append((x: size.width * 0.38, bottles: c1))
                columnPositions.append((x: size.width * 0.62, bottles: c2))
                columnPositions.append((x: size.width * 0.85, bottles: rightHeroCol))
            }

            // EXACT max rows across all columns:
            let actualMaxRows = max(1, columnPositions.map { $0.bottles.count }.max() ?? 1)

            // Strictly bounded bottle scaling so ALL rows fit inside safe area:
            let availableH = max(100, topSafe - bottomSafe)
            let maxBottleH = availableH / (1.0 + 1.28 * CGFloat(max(0, actualMaxRows - 1)))
            let bottleWidth = min(metrics.width, maxBottleH / gameMode.bottleAspect)
            let bottleHeight = bottleWidth * gameMode.bottleAspect

            let rowStep = actualMaxRows > 1 ? min(bottleHeight * 1.30, (availableH - bottleHeight) / CGFloat(actualMaxRows - 1)) : 0
            let totalBlockH = bottleHeight + CGFloat(actualMaxRows - 1) * rowStep
            let startBottomY = (bottomSafe + topSafe) / 2 - totalBlockH / 2

            func rowY(_ r: Int) -> CGFloat {
                startBottomY + CGFloat(r) * rowStep
            }

            // Position each bottle in its column at rowY(r)
            for col in columnPositions {
                for (r, bottle) in col.bottles.enumerated() {
                    bottle.restingPosition = CGPoint(x: col.x, y: rowY(r))
                    bottle.restingRotation = 0
                    if !isAnimating && bottle.index != selectedIndex {
                        bottle.position = bottle.restingPosition
                        bottle.zRotation = 0
                    }
                    bottle.settleLiquid(lean: 0)
                }
            }

            if !skipShelves { layoutShelves(metrics: CGSize(width: bottleWidth, height: bottleHeight)) }
            return
        }

        // Grand Centerpiece layout:
        if session.level.style == .grandCenterpiece {
            let topInset    = view?.safeAreaInsets.top    ?? 44
            let bottomInset = view?.safeAreaInsets.bottom ?? 34
            let topSafe    = boardTopLimit    > 0 ? boardTopLimit    : size.height - (topInset + 92.0)
            let bottomSafe = boardBottomLimit > 0 ? boardBottomLimit : bottomInset + 105.0

            let availableH = max(100, topSafe - bottomSafe)
            let centerY = (topSafe + bottomSafe) / 2

            // Divide ordinary bottles evenly into a left wing and a right wing,
            // each stood up in one or two columns depending on how tall it is.
            let leftCount = (ordinary.count + 1) / 2
            let leftBottles = Array(ordinary.prefix(leftCount))
            let rightBottles = Array(ordinary.suffix(from: leftCount))
            let wingColumns = max(1, layout.wingColumns)
            let maxWingRows = max(1, (max(leftBottles.count, rightBottles.count) + wingColumns - 1) / wingColumns)

            let wingRowStep = maxWingRows > 1
                ? min(metrics.height * 1.34, (availableH - metrics.height) / CGFloat(maxWingRows - 1))
                : 0
            let totalWingBlockH = metrics.height + CGFloat(maxWingRows - 1) * wingRowStep
            let startWingBottomY = centerY - totalWingBlockH / 2

            // Column centres are measured out from the widths actually in play
            // rather than fixed fractions of the screen, so the wings sit as
            // close to the centerpiece as they can without touching it.
            //
            // Only the gaps *between* columns are spaced out, and the finished
            // row is then centred as a block. Adding an outer gap at the start
            // as well is what tipped the whole board a gap's width to the
            // right: the margins have to be whatever is left over, equally, or
            // the board is not symmetrical however even the inner gaps look.
            let sideMargin: CGFloat = size.width < 380 ? 14.0 : 18.0
            let usable = size.width - sideMargin * 2
            let heroWidth = layout.vesselSize.width
            let columnTotal = wingColumns * 2
            let content = CGFloat(columnTotal) * metrics.width + heroWidth
            let rawGap = (usable - content) / CGFloat(columnTotal + (wingColumns == 1 ? 2 : 0))
            let maxGap: CGFloat = wingColumns == 1 ? 40.0 : 24.0
            let gap = max(16.0, min(maxGap, rawGap))
            let blockWidth = content + gap * CGFloat(columnTotal)

            var columnX: [CGFloat] = []
            var cursor = (size.width - blockWidth) / 2
            var centerX = size.width / 2
            for column in 0..<(columnTotal + 1) {
                // The centrepiece takes the middle slot.
                if column == wingColumns {
                    centerX = cursor + heroWidth / 2
                    cursor += heroWidth + gap
                    continue
                }
                columnX.append(cursor + metrics.width / 2)
                cursor += metrics.width + gap
            }

            // Bottles fill a wing column by column, bottom to top, so a wing
            // with an odd count leaves its gap at the top of the inner column
            // rather than a hole in the middle of the board.
            func place(_ wing: [BottleNode], columns xs: [CGFloat]) {
                let rows = max(1, (wing.count + xs.count - 1) / xs.count)
                for (i, bottle) in wing.enumerated() {
                    let column = min(i / rows, xs.count - 1)
                    let row = i % rows
                    bottle.restingPosition = CGPoint(x: xs[column],
                                                     y: startWingBottomY + CGFloat(row) * wingRowStep)
                    bottle.restingRotation = 0
                    if !isAnimating && bottle.index != selectedIndex {
                        bottle.position = bottle.restingPosition
                        bottle.zRotation = 0
                    }
                    bottle.settleLiquid(lean: 0)
                }
            }

            // The left wing fills from the outside in and the right from the
            // inside out, so the two mirror each other.
            place(leftBottles, columns: Array(columnX[0..<wingColumns]))
            place(rightBottles, columns: Array(columnX[wingColumns...]))

            // Position center giant mega-bottle
            if let heroIndex = session.level.heroIndex, heroIndex < bottles.count {
                let heroBottle = bottles[heroIndex]
                let heroBaseY = centerY - layout.vesselSize.height / 2
                heroBottle.restingPosition = CGPoint(x: centerX, y: heroBaseY)
                heroBottle.restingRotation = 0
                if !isAnimating && selectedIndex != heroIndex {
                    heroBottle.position = heroBottle.restingPosition
                    heroBottle.zRotation = 0
                }
                heroBottle.settleLiquid(lean: 0)
            }

            if !skipShelves { layoutShelves(metrics: layout.bottleSize) }
            return
        }

        // Position Hero Vessels for standard row layouts:
        if session.level.isTripleHeroLevel {
            let leftX = size.width * 0.20
            let midX = size.width * 0.50
            let rightX = size.width * 0.80
            let xs = [leftX, midX, rightX]
            for (idx, heroIdx) in heroSorted.enumerated() where heroIdx < bottles.count && idx < xs.count {
                let vessel = bottles[heroIdx]
                vessel.restingPosition = CGPoint(x: xs[idx], y: layout.vesselBaseY)
                vessel.restingRotation = 0
                if !isAnimating && selectedIndex != heroIdx {
                    vessel.position = vessel.restingPosition
                    vessel.zRotation = 0
                }
                vessel.settleLiquid(lean: 0)
            }
        } else if session.level.isDualHeroLevel {
            let leftX = size.width * 0.30
            let rightX = size.width * 0.70
            for (idx, heroIdx) in heroSorted.enumerated() where heroIdx < bottles.count {
                let vessel = bottles[heroIdx]
                vessel.restingPosition = CGPoint(x: idx == 0 ? leftX : rightX, y: layout.vesselBaseY)
                vessel.restingRotation = 0
                if !isAnimating && selectedIndex != heroIdx {
                    vessel.position = vessel.restingPosition
                    vessel.zRotation = 0
                }
                vessel.settleLiquid(lean: 0)
            }
        } else if let heroIndex = session.level.heroIndex, heroIndex < bottles.count {
            let vessel = bottles[heroIndex]
            vessel.restingPosition = CGPoint(x: size.width / 2, y: layout.vesselBaseY)
            vessel.restingRotation = 0
            if !isAnimating && selectedIndex != heroIndex {
                vessel.position = vessel.restingPosition
                vessel.zRotation = 0
            }
            vessel.settleLiquid(lean: 0)
        }

        // Position Regular Bottles in balanced horizontal rows:
        if layout.rows.count == 1 {
            placeSingleRow(ordinary, lifts: Array(repeating: 0, count: ordinary.count),
                           metrics: metrics, layout: layout)
        } else {
            let availableGrid = layout.bottlesTop - layout.bottlesBottom
            let maxSpacing = (availableGrid - metrics.height) / CGFloat(max(1, layout.rows.count - 1))
            let idealSpacing = metrics.height * (layout.rows.count >= 3 ? 1.25 : 1.45)
            let actualRowSpacing = min(maxSpacing, max(metrics.height * 1.22, idealSpacing))

            let blockHeight = metrics.height + CGFloat(layout.rows.count - 1) * actualRowSpacing
            let blockBottomY = (layout.bottlesTop + layout.bottlesBottom) / 2 - blockHeight / 2
            var y = blockBottomY + CGFloat(layout.rows.count - 1) * actualRowSpacing
            var cursor = 0
            for rowCount in layout.rows {
                let spacing = metrics.width * layout.spacingFactor
                let rowWidth = CGFloat(rowCount - 1) * spacing + metrics.width
                var x = size.width / 2 - rowWidth / 2 + metrics.width / 2
                for _ in 0..<rowCount where cursor < ordinary.count {
                    let bottle = ordinary[cursor]
                    bottle.restingPosition = CGPoint(x: x, y: y)
                    if !isAnimating && bottle.index != selectedIndex {
                        bottle.position = bottle.restingPosition
                    }
                    x += spacing
                    cursor += 1
                }
                y -= actualRowSpacing
            }
        }

        if !skipShelves { layoutShelves(metrics: metrics) }
    }

    private struct ShelfRowLayout {
        var baseY: CGFloat
        var minX: CGFloat
        var maxX: CGFloat
        var plankWidth: CGFloat
        var plankHeight: CGFloat
        var plankPosition: CGPoint
        var bottleInfos: [(index: Int, x: CGFloat, width: CGFloat)]
    }

    private func computeShelfRows(for bottleNodes: [BottleNode], metrics: CGSize) -> [ShelfRowLayout] {
        // Group bottles by discrete horizontal row level (within 18pt of each other)
        var rowGroups: [[BottleNode]] = []
        let sortedByY = bottleNodes.sorted { $0.restingPosition.y < $1.restingPosition.y }

        for bottle in sortedByY {
            if let index = rowGroups.firstIndex(where: { group in
                guard let first = group.first else { return false }
                return abs(first.restingPosition.y - bottle.restingPosition.y) < 18.0
            }) {
                rowGroups[index].append(bottle)
            } else {
                rowGroups.append([bottle])
            }
        }

        let plankHeight: CGFloat = max(11.0, min(14.0, metrics.height * 0.08))
        var clusters: [[BottleNode]] = []

        for group in rowGroups {
            let sortedX = group.sorted { $0.restingPosition.x < $1.restingPosition.x }
            var currentCluster: [BottleNode] = []

            for bottle in sortedX {
                if let previous = currentCluster.last {
                    let prevRight = previous.restingPosition.x + previous.bottleWidth / 2
                    let currLeft = bottle.restingPosition.x - bottle.bottleWidth / 2
                    let gap = currLeft - prevRight
                    // A centerpiece vessel is half again as wide as the wing
                    // bottles beside it and stands on its own pedestal, so it
                    // never shares a plank however close the two end up.
                    let widths = [previous.bottleWidth, bottle.bottleWidth]
                    let mismatched = (widths.max() ?? 0) > (widths.min() ?? 1) * 1.3
                    // If gap between bottle edges is greater than 16pt, separate into distinct shelf planks
                    if gap > 16.0 || mismatched {
                        clusters.append(currentCluster)
                        currentCluster = []
                    }
                }
                currentCluster.append(bottle)
            }
            if !currentCluster.isEmpty {
                clusters.append(currentCluster)
            }
        }

        var result: [ShelfRowLayout] = []
        for row in clusters {
            guard let first = row.first else { continue }
            let baseY = row.map(\.restingPosition.y).min() ?? first.restingPosition.y
            let widest = row.map(\.bottleWidth).max() ?? metrics.width
            let minX = row.map { $0.restingPosition.x - $0.bottleWidth / 2 }.min() ?? 0
            let maxX = row.map { $0.restingPosition.x + $0.bottleWidth / 2 }.max() ?? size.width

            // Clean overhang on sides of a shelf, clamped strictly within screen bounds
            let overhang: CGFloat = max(10.0, min(20.0, widest * 0.22))
            var plankLeft = max(6.0, minX - overhang)
            var plankRight = min(size.width - 6.0, maxX + overhang)

            // A plank must not run across a bottle that is not standing on it.
            // On the centerpiece boards the wings come close enough that the
            // overhang would otherwise slide behind the neighbouring glassware.
            for other in bottleNodes where !row.contains(where: { $0.index == other.index }) {
                let crossesBody = baseY > other.restingPosition.y - 2.0
                    && baseY < other.restingPosition.y + other.bottleHeight
                guard crossesBody else { continue }
                let otherLeft = other.restingPosition.x - other.bottleWidth / 2
                let otherRight = other.restingPosition.x + other.bottleWidth / 2
                // Never pulled in past the bottles standing on the plank —
                // a shelf narrower than its own bottle looks worse than a
                // tight gap.
                if otherRight <= minX { plankLeft = min(minX, max(plankLeft, otherRight + 10.0)) }
                if otherLeft >= maxX { plankRight = max(maxX, min(plankRight, otherLeft - 10.0)) }
            }

            let plankWidth = max(20.0, plankRight - plankLeft)
            let plankPosition = CGPoint(x: (plankLeft + plankRight) / 2, y: baseY - plankHeight / 2 + 1)

            let bottleInfos = row.map { (index: $0.index, x: $0.restingPosition.x, width: $0.bottleWidth) }
            result.append(ShelfRowLayout(baseY: baseY,
                                         minX: plankLeft,
                                         maxX: plankRight,
                                         plankWidth: plankWidth,
                                         plankHeight: plankHeight,
                                         plankPosition: plankPosition,
                                         bottleInfos: bottleInfos))
        }

        // Post-pass collision resolution: strictly enforce minimum 10pt gap between any two shelves in same row band
        if result.count > 1 {
            for i in 0..<result.count {
                for j in (i + 1)..<result.count {
                    if abs(result[i].baseY - result[j].baseY) < 18.0 {
                        let leftIdx = result[i].minX < result[j].minX ? i : j
                        let rightIdx = leftIdx == i ? j : i
                        let overlap = result[leftIdx].maxX - result[rightIdx].minX
                        if overlap > -10.0 {
                            let mid = (result[leftIdx].maxX + result[rightIdx].minX) / 2
                            result[leftIdx].maxX = mid - 5.0
                            result[leftIdx].plankWidth = max(20, result[leftIdx].maxX - result[leftIdx].minX)
                            result[leftIdx].plankPosition.x = (result[leftIdx].minX + result[leftIdx].maxX) / 2

                            result[rightIdx].minX = mid + 5.0
                            result[rightIdx].plankWidth = max(20, result[rightIdx].maxX - result[rightIdx].minX)
                            result[rightIdx].plankPosition.x = (result[rightIdx].minX + result[rightIdx].maxX) / 2
                        }
                    }
                }
            }
        }

        return result.sorted { $0.baseY > $1.baseY }
    }

    /// Puts a plank under every row of bottles, sized from where the bottles
    /// actually ended up rather than from the layout maths, so it fits the
    /// grid, a single row and the ring around a leaning vessel alike.
    private func layoutShelves(metrics: CGSize) {
        boardLayer.childNode(withName: "shelves")?.removeFromParent()

        let container = SKNode()
        container.name = "shelves"
        container.zPosition = -1

        let rows = computeShelfRows(for: bottles, metrics: metrics)
        for row in rows {
            let plank = SKSpriteNode(texture: ShelfArt.texture(width: row.plankWidth, height: row.plankHeight),
                                     size: CGSize(width: row.plankWidth, height: row.plankHeight))
            plank.position = row.plankPosition
            plank.zPosition = 0
            container.addChild(plank)



            for info in row.bottleInfos {
                let shadow = ShelfArt.contactShadow(width: info.width)
                shadow.position = CGPoint(x: info.x, y: row.baseY + 1)
                shadow.name = "shadow_\(info.index)"
                container.addChild(shadow)
            }
        }

        boardLayer.addChild(container)
    }

    /// How far a tapped bottle rises, as a share of its height. Layouts leave
    /// room for it so a selected bottle never lands on top of its neighbour.
    static let selectionLift: CGFloat = 0.14

    /// Lays out one row whose bottles are raised by `lifts`, keeping the
    /// formation as a whole centred in the band. The lifts are scaled down if
    /// the shape they describe would not fit, so a wide V can never push its
    /// outer bottles up into the HUD.
    private func placeSingleRow(_ row: [BottleNode], lifts: [CGFloat],
                                metrics: CGSize, layout: BoardLayout) {
        let center = (layout.bottlesTop + layout.bottlesBottom) / 2
        let halfBand = (layout.bottlesTop - layout.bottlesBottom) / 2

        let maxLift = lifts.max() ?? 0
        // The formation occupies metrics.height + maxLift; centring it leaves
        // half of that on each side of the band's middle.
        let headroom = max(0, halfBand - metrics.height / 2)
        let scale = maxLift > headroom * 2 ? (headroom * 2) / maxLift : 1
        let scaledLifts = lifts.map { $0 * scale }
        let baseY = center - metrics.height / 2 - (maxLift * scale) / 2

        let spacing = metrics.width * layout.spacingFactor
        let rowWidth = CGFloat(row.count - 1) * spacing + metrics.width
        var x = size.width / 2 - rowWidth / 2 + metrics.width / 2

        for (idx, bottle) in row.enumerated() {
            bottle.restingPosition = CGPoint(x: x, y: baseY + scaledLifts[idx])
            if !isAnimating && bottle.index != selectedIndex {
                bottle.position = bottle.restingPosition
            }
            x += spacing
        }
    }

    /// The novelty silhouette this level shows, drawn from the built-in
    /// catalogue plus anything downloaded so far.
    private func heroShape(ordinalOffset: Int = 0) -> VesselShape {
        VesselShapeCatalog.shape(forLevel: session.level.number,
                                 mode: gameMode,
                                 extras: IconShapeService.shared.downloaded,
                                 ordinalOffset: ordinalOffset)
    }
}
