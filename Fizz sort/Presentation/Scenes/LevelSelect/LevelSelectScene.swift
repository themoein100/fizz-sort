//
//  LevelSelectScene.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

final class LevelSelectScene: SKScene {

    /// How far ahead of the player the map is drawn.
    private static let levelsShown = 120
    private static let columns = 4

    var gameMode: GameMode = .classic
    private let content = SKNode()
    private var tiles: [LevelTile] = []
    private var tileSize: CGFloat = 0
    private var contentHeight: CGFloat = 0

    /// Scrolling state.
    private var dragOrigin: CGPoint?
    private var dragStartOffset: CGFloat = 0
    private var didDrag = false
    private var scrollOffset: CGFloat = 0

    override func didMove(to view: SKView) {
        GameAnalytics.shared.screen("level_select")
        scaleMode = .resizeFill
        buildBackground()
        addChild(content)
        buildHeader()
        buildTiles()
        scrollToCurrentLevel()
    }

    // MARK: - Chrome

    private func buildBackground() {
        let palette = Theme.backdrop(forLevel: ProgressStore.shared.currentLevel)
        backgroundColor = palette.bottom

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 512))
        let image = renderer.image { context in
            let colors = [palette.bottom.cgColor, palette.top.cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                            colors: colors, locations: [0, 1]) else { return }
            context.cgContext.drawLinearGradient(gradient, start: .zero,
                                                 end: CGPoint(x: 0, y: 512), options: [])
        }
        let backdrop = SKSpriteNode(texture: SKTexture(image: image), size: size)
        backdrop.position = CGPoint(x: size.width / 2, y: size.height / 2)
        backdrop.zPosition = -100
        addChild(backdrop)
    }

    private var headerHeight: CGFloat {
        (view?.safeAreaInsets.top ?? 20) + 74
    }

    private func buildHeader() {
        let bar = SKSpriteNode(color: SKColor(white: 0, alpha: 0.28),
                               size: CGSize(width: size.width, height: headerHeight))
        bar.anchorPoint = CGPoint(x: 0, y: 1)
        bar.position = CGPoint(x: 0, y: size.height)
        bar.zPosition = 50
        addChild(bar)

        let title = SKLabelNode(fontNamed: Theme.Font.display)
        title.text = "Levels"
        title.fontSize = min(28, size.width * 0.065)
        title.fontColor = Theme.text
        title.verticalAlignmentMode = .center
        title.position = CGPoint(x: size.width / 2, y: size.height - headerHeight + 42)
        title.zPosition = 51
        addChild(title)

        let stars = SKLabelNode(fontNamed: Theme.Font.body)
        stars.text = "★ \(ProgressStore.shared.totalStars)"
        stars.fontSize = min(16, size.width * 0.040)
        stars.fontColor = Theme.star
        stars.verticalAlignmentMode = .center
        stars.position = CGPoint(x: size.width / 2, y: size.height - headerHeight + 18)
        stars.zPosition = 51
        addChild(stars)
    }

    // MARK: - Tiles

    private func buildTiles() {
        let columns = Self.columns
        let margin = size.width * 0.06
        let gap = size.width * 0.035
        tileSize = (size.width - margin * 2 - gap * CGFloat(columns - 1)) / CGFloat(columns)

        let unlockedThrough = ProgressStore.shared.currentLevel
        let topY = size.height - headerHeight - tileSize * 0.55

        var positions: [CGPoint] = []

        for number in 1...Self.levelsShown {
            let row = (number - 1) / columns
            let column = (number - 1) % columns

            let pos = CGPoint(x: margin + tileSize / 2 + CGFloat(column) * (tileSize + gap),
                              y: topY - CGFloat(row) * (tileSize + gap))
            positions.append(pos)
        }

        // Path between consecutive tiles.
        let pathContainer = SKNode()
        pathContainer.zPosition = 1
        for i in 0..<(positions.count - 1) {
            let linePath = CGMutablePath()
            linePath.move(to: positions[i])
            linePath.addLine(to: positions[i + 1])

            let lineNode = SKShapeNode(path: linePath)
            let isUnlockedPath = i + 1 < unlockedThrough
            lineNode.strokeColor = isUnlockedPath ? Theme.star.withAlphaComponent(0.6)
                                                  : SKColor(white: 1.0, alpha: 0.12)
            lineNode.lineWidth = isUnlockedPath ? 3.0 : 1.5
            pathContainer.addChild(lineNode)
        }
        content.addChild(pathContainer)

        for number in 1...Self.levelsShown {
            let tile = LevelTile(level: number,
                                 size: tileSize,
                                 stars: ProgressStore.shared.stars(forLevel: number),
                                 isLocked: number > unlockedThrough,
                                 isNext: number == unlockedThrough,
                                 gameMode: gameMode)
            tile.position = positions[number - 1]
            tile.zPosition = 2
            content.addChild(tile)
            tiles.append(tile)
        }

        let rows = (Self.levelsShown + columns - 1) / columns
        contentHeight = CGFloat(rows) * (tileSize + gap)
    }

    /// Opens the map near where the player has got to, not at level one.
    private func scrollToCurrentLevel() {
        let columns = Self.columns
        let row = (ProgressStore.shared.currentLevel - 1) / columns
        let gap = size.width * 0.035
        scrollOffset = max(0, CGFloat(row) * (tileSize + gap) - (size.height - headerHeight) * 0.4)
        clampScroll()
        content.position.y = scrollOffset
    }

    private func clampScroll() {
        let visible = size.height - headerHeight
        let maximum = max(0, contentHeight - visible + tileSize)
        scrollOffset = min(max(scrollOffset, 0), maximum)
    }

    // MARK: - Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        dragOrigin = touch.location(in: self)
        dragStartOffset = scrollOffset
        didDrag = false
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, let origin = dragOrigin else { return }
        let delta = touch.location(in: self).y - origin.y
        if abs(delta) > 8 { didDrag = true }
        scrollOffset = dragStartOffset + delta
        clampScroll()
        content.position.y = scrollOffset
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        defer { dragOrigin = nil }
        guard let touch = touches.first, !didDrag else { return }

        let point = touch.location(in: content)
        guard let tile = tiles.first(where: { $0.contains(localPoint: point) }) else { return }

        guard !tile.isLocked else {
            tile.playLocked()
            UINotificationFeedbackGenerator().fizzNotificationOccurred(.warning)
            return
        }
        open(level: tile.level)
    }

    private func open(level: Int) {
        ProgressStore.shared.setLastPlayedLevel(level, forMode: gameMode)
        UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred()
        SceneCoordinator.shared.presentGame(mode: gameMode, levelNumber: level,
                                            transition: .push(with: .left, duration: 0.28))
    }
}
