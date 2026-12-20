//
//  HomeScene+LevelGrid.swift
//  Fizz sort
//

import SpriteKit
import UIKit

extension HomeScene {

    // MARK: - Worlds: chapter journey

    /// The level picker for one chapter: ten pages of twelve stages that the
    /// player drags through with a finger.
    ///
    /// The pages used to be reachable only through two small arrows parked on
    /// the board's bottom edge, while the horizontal drag they invite was being
    /// eaten by the main tab strip underneath. The board is now a real page
    /// strip — the same physical carousel the chapter chooser uses — with dots
    /// that say where in the chapter the player is.
    func buildChapterLevelGrid(in container: SKNode? = nil) {
        let target = container ?? contentLayer
        addTabArtwork(named: "worlds_lab_bright", to: target)

        let mode = selectedMode
        let accent = mode.accentColor
        // Current level is the next unlocked stage, keeping later levels locked.
        let currentLevel = ProgressStore.shared.unlockedLevel(forMode: mode)
        let progress = min(LevelGenerator.levelsPerChapter, currentLevel)
        let nextLevel = currentLevel <= LevelGenerator.levelsPerChapter ? currentLevel : nil
        currentWorld = max(1, min(Self.totalPages, currentWorld))

        let topY = safeTop
        let width = min(size.width * 0.90, 370)

        addLevelGridHeader(mode: mode, progress: progress, width: width, topY: topY, to: target)

        let dotsY = safeBottomMargin + tabBarHeight + 12
        let boardTop = topY - 112
        let boardBottom = dotsY + 26
        let boardSize = CGSize(width: width, height: boardTop - boardBottom)
        let boardCentre = CGPoint(x: size.width / 2, y: (boardTop + boardBottom) / 2)

        // Board: the same dark slab and accent keyline the chapter cards use,
        // rather than the red-to-ink gradient wash that used to sit here and
        // belong to no other screen.
        let bloom = SKShapeNode(rectOf: CGSize(width: boardSize.width + 8, height: boardSize.height + 8),
                                cornerRadius: 30)
        bloom.fillColor = .clear
        bloom.strokeColor = accent.withAlphaComponent(0.14)
        bloom.lineWidth = 7
        bloom.position = boardCentre
        bloom.zPosition = 1
        target.addChild(bloom)

        let board = SKShapeNode(rectOf: boardSize, cornerRadius: 26)
        board.fillColor = Theme.ink.withAlphaComponent(0.90)
        board.strokeColor = accent.withAlphaComponent(0.78)
        board.lineWidth = 2.5
        board.position = boardCentre
        board.zPosition = 2
        target.addChild(board)

        // The strip is clipped to the board, so a half-dragged page slides in
        // from behind its edge instead of over the artwork beside it.
        let viewport = SKCropNode()
        let mask = SKShapeNode(rectOf: boardSize, cornerRadius: 26)
        mask.fillColor = .white
        mask.strokeColor = .clear
        viewport.maskNode = mask
        viewport.position = boardCentre
        viewport.zPosition = 3
        target.addChild(viewport)

        let strip = SKNode()
        strip.name = "level_page_strip"
        strip.position = CGPoint(x: -CGFloat(currentWorld - 1) * boardSize.width, y: 0)
        viewport.addChild(strip)
        levelPageStrip = strip
        levelPageWidth = boardSize.width

        // Only the page in view and its two neighbours are built. Ten pages of
        // twelve glass tiles is well over a thousand shape nodes if they are
        // all made up front, and the drag can never reach further than one page
        // before it snaps.
        for page in max(1, currentWorld - 1)...min(Self.totalPages, currentWorld + 1) {
            let holder = SKNode()
            holder.position = CGPoint(x: CGFloat(page - 1) * boardSize.width, y: 0)
            strip.addChild(holder)
            addLevelPage(page, mode: mode, progress: progress, nextLevel: nextLevel,
                         boardSize: boardSize, to: holder)
        }

        addLevelPageDots(y: dotsY, accent: accent, to: target)
    }

    private func addLevelGridHeader(mode: GameMode, progress: Int, width: CGFloat,
                                    topY: CGFloat, to target: SKNode) {
        let startLevel = (currentWorld - 1) * Self.levelsPerPage + 1
        let endLevel = min(LevelGenerator.levelsPerChapter, startLevel + Self.levelsPerPage - 1)

        let back = SKShapeNode(rectOf: CGSize(width: 40, height: 40), cornerRadius: 14)
        back.name = "back_to_chapters"
        back.fillColor = Theme.ink.withAlphaComponent(0.88)
        back.strokeColor = mode.accentColor.withAlphaComponent(0.75)
        back.lineWidth = 1.6
        // Level with the progress pill rather than the title: up beside the
        // title it landed on the artwork's own potion bottle.
        back.position = CGPoint(x: size.width / 2 - width / 2 + 20, y: topY - 70)
        back.zPosition = 4
        let backGlyph = UIArt.sprite(UIArt.arrowLeft, side: 20)
        backGlyph.zPosition = 1
        back.addChild(backGlyph)
        target.addChild(back)

        let eyebrow = UIArt.caption("\(mode.displayName.uppercased()) CHAPTER",
                                    fontSize: 11, color: mode.accentColor)
        eyebrow.position = CGPoint(x: size.width / 2, y: topY + 8)
        eyebrow.zPosition = 3
        target.addChild(eyebrow)

        // Cream on a dark keyline: the plain white title used to disappear into
        // the pale top half of the chapter artwork behind it.
        let title = UIArt.caption("LEVELS \(startLevel)—\(endLevel)", fontSize: min(25, size.width * 0.064))
        title.position = CGPoint(x: size.width / 2, y: topY - 26)
        title.zPosition = 3
        target.addChild(title)

        // Narrow enough to clear the back button on its left: at 0.78 of the
        // board width the two were touching, which is what made the header
        // read as one crowded lump.
        let summaryH: CGFloat = 36
        let summary = SKShapeNode(rectOf: CGSize(width: width * 0.70, height: summaryH),
                                  cornerRadius: summaryH / 2)
        summary.fillColor = Theme.ink.withAlphaComponent(0.82)
        summary.strokeColor = mode.accentColor.withAlphaComponent(0.55)
        summary.lineWidth = 1.2
        summary.position = CGPoint(x: size.width / 2, y: topY - 70)
        summary.zPosition = 3
        let summaryText = SKLabelNode(fontNamed: Theme.Font.display)
        summaryText.text = "\(progress) / \(LevelGenerator.levelsPerChapter) COMPLETE"
        summaryText.fontSize = min(12, width * 0.034)
        summaryText.fontColor = UIArt.Ink.cream
        summaryText.verticalAlignmentMode = .center
        summary.addChild(summaryText)
        target.addChild(summary)
    }

    /// Fills one page of the strip. Safe to call twice for the same page.
    func addLevelPage(_ page: Int, mode: GameMode, progress: Int, nextLevel: Int?,
                      boardSize: CGSize, to holder: SKNode) {
        guard holder.children.isEmpty else { return }

        let startLevel = (page - 1) * Self.levelsPerPage + 1

        let columns = 3
        let rows = 4
        let padX = boardSize.width * 0.055
        let padY: CGFloat = 16
        let cellW = (boardSize.width - padX * 2) / CGFloat(columns)
        let cellH = (boardSize.height - padY * 2) / CGFloat(rows)
        let tileWidth = min(cellW * 0.94, cellH * 0.94)

        for index in 0..<Self.levelsPerPage {
            let level = startLevel + index
            guard level <= LevelGenerator.levelsPerChapter else { break }
            let row = index / columns
            let column = index % columns
            let tile = LevelTile(level: level,
                                 size: tileWidth,
                                 stars: ProgressStore.shared.stars(forLevel: level, mode: mode),
                                 isLocked: level > progress,
                                 isNext: level == nextLevel,
                                 gameMode: mode)
            tile.name = "tile_\(level)"
            tile.position = CGPoint(
                x: -boardSize.width / 2 + padX + cellW * (CGFloat(column) + 0.5),
                y: boardSize.height / 2 - padY - cellH * (CGFloat(row) + 0.5))
            tile.zPosition = 3
            holder.addChild(tile)
        }
    }

    private func addLevelPageDots(y: CGFloat, accent: SKColor, to target: SKNode) {
        let count = Self.totalPages
        let spacing = min(20, (size.width * 0.8) / CGFloat(max(1, count)))
        let startX = size.width / 2 - CGFloat(count - 1) * spacing / 2

        for index in 0..<count {
            let hitTarget = SKShapeNode(circleOfRadius: spacing / 2)
            hitTarget.name = "level_page_dot_\(index + 1)"
            hitTarget.fillColor = .clear
            hitTarget.strokeColor = .clear
            hitTarget.position = CGPoint(x: startX + CGFloat(index) * spacing, y: y)
            hitTarget.zPosition = 4

            let isActive = index + 1 == currentWorld
            let dot = SKShapeNode(circleOfRadius: isActive ? 5 : 3.5)
            dot.fillColor = isActive ? accent : UIArt.Ink.cream.withAlphaComponent(0.42)
            dot.strokeColor = isActive ? UIArt.Ink.gold.withAlphaComponent(0.88) : .clear
            dot.lineWidth = isActive ? 1 : 0
            dot.zPosition = 1
            hitTarget.addChild(dot)
            target.addChild(hitTarget)
        }
    }
}
