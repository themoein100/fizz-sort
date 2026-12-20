//
//  HomeScene+MasterTab.swift
//  Fizz sort
//
//  Created by Moein on 26/08/2026.
//

import SpriteKit
import UIKit

extension HomeScene {

    // MARK: - Master Recipe Challenge Tab (Tab 4)

    struct MasterChapterMeta {
        let chapter: Int
        let title: String
        let subtitle: String
        let accentColor: SKColor
        let previewColors: [SodaColor]
        let badgeIcon: String
        let gameMode: GameMode
    }

    static let masterChapters: [MasterChapterMeta] = [
        MasterChapterMeta(
            chapter: 1,
            title: "MASTER ALCHEMIST",
            subtitle: "Synthesize complex target recipes · 60 Levels",
            accentColor: SKColor(red: 0.20, green: 0.82, blue: 0.50, alpha: 1),
            previewColors: [.lemon, .blueRaspberry, .cherry, .lime],
            badgeIcon: "⚗️",
            gameMode: .flask
        ),
        MasterChapterMeta(
            chapter: 2,
            title: "GRANDMASTER ABYSS",
            subtitle: "The Ultimate Nightmare Challenge · 60 Levels",
            accentColor: SKColor(red: 0.96, green: 0.26, blue: 0.38, alpha: 1),
            previewColors: [.charcoal, .bubblegum, .blueberry, .cherry, .orange],
            badgeIcon: "💀",
            gameMode: .decanter
        ),
        MasterChapterMeta(
            chapter: 3,
            title: "CLASSIC KEY QUEST",
            subtitle: "Uncover the submerged golden relic · 60 Levels",
            accentColor: SKColor(red: 0.22, green: 0.88, blue: 0.95, alpha: 1),
            previewColors: [.lemon, .blueRaspberry, .cherry, .mint],
            badgeIcon: "🍾",
            gameMode: .classic
        )
    ]

    // MARK: - Chapters Carousel Menu

    func buildMasterChaptersMenu(in container: SKNode? = nil) {
        let target = container ?? contentLayer
        addTabArtwork(named: "shop_lab_bright", to: target)
        let topY = safeTop
        currentMasterChapterIndex = max(0, min(Self.masterChapters.count - 1, currentMasterChapterIndex))

        let header = UIArt.caption("MASTER RECIPES", fontSize: min(24, size.width * 0.059))
        header.position = CGPoint(x: size.width / 2, y: topY - 4)
        header.zPosition = 3
        target.addChild(header)

        let subtitle = SKLabelNode(fontNamed: Theme.Font.body)
        subtitle.text = "BLUEPRINTS & RELIC QUESTS · 180 MASTER LEVELS"
        subtitle.fontSize = min(10.5, size.width * 0.027)
        subtitle.fontColor = UIArt.Ink.cream.withAlphaComponent(0.88)
        subtitle.position = CGPoint(x: size.width / 2, y: topY - 34)
        subtitle.zPosition = 3
        target.addChild(subtitle)

        let dotsY = tabBarHeight + 34
        let cardTop = topY - 60
        let cardBottom = dotsY + 32
        let cardW = min(size.width * 0.82, 342)
        let cardH = min(cardTop - cardBottom, cardW * 1.46)
        let cardCenterY = (cardTop + cardBottom) / 2
        masterCarouselCardCenterY = cardCenterY

        let carouselViewport = SKCropNode()
        let viewportMask = SKSpriteNode(color: .white, size: size)
        viewportMask.position = CGPoint(x: size.width / 2, y: size.height / 2)
        carouselViewport.maskNode = viewportMask
        carouselViewport.zPosition = 2
        target.addChild(carouselViewport)

        let carousel = SKNode()
        carousel.name = "master_carousel"
        carousel.position = CGPoint(x: -CGFloat(currentMasterChapterIndex) * size.width, y: 0)
        carouselViewport.addChild(carousel)
        masterCarousel = carousel

        let podium = SKShapeNode(ellipseOf: CGSize(width: cardW * 0.76, height: 34))
        podium.fillColor = Theme.ink.withAlphaComponent(0.52)
        podium.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.46)
        podium.lineWidth = 1.5
        podium.position = CGPoint(x: size.width / 2, y: cardBottom + 38)
        podium.zPosition = -1
        carouselViewport.addChild(podium)

        let innerGlow = SKShapeNode(ellipseOf: CGSize(width: cardW * 0.54, height: 16))
        innerGlow.fillColor = Self.masterChapters[currentMasterChapterIndex].accentColor.withAlphaComponent(0.20)
        innerGlow.strokeColor = .clear
        innerGlow.zPosition = 1
        podium.addChild(innerGlow)

        for (index, ch) in Self.masterChapters.enumerated() {
            let card = makeMasterChapterCard(meta: ch, index: index,
                                             size: CGSize(width: cardW, height: cardH))
            card.position = CGPoint(x: CGFloat(index) * size.width + size.width / 2,
                                    y: cardCenterY)
            carousel.addChild(card)
        }

        updateMasterCarouselPresentation(progress: CGFloat(currentMasterChapterIndex))
        addMasterChapterDots(y: dotsY, activeIndex: currentMasterChapterIndex, to: target)
    }

    private func addMasterChapterDots(y: CGFloat, activeIndex: Int, to target: SKNode) {
        let count = Self.masterChapters.count
        let spacing: CGFloat = 24
        let startX = size.width / 2 - CGFloat(count - 1) * spacing / 2

        for index in 0..<count {
            let hitTarget = SKShapeNode(circleOfRadius: 14)
            hitTarget.name = "master_page_dot_\(index)"
            hitTarget.fillColor = .clear
            hitTarget.strokeColor = .clear
            hitTarget.position = CGPoint(x: startX + CGFloat(index) * spacing, y: y)
            hitTarget.zPosition = 3

            let isActive = index == activeIndex
            let dot = SKShapeNode(circleOfRadius: isActive ? 6 : 4)
            dot.fillColor = isActive ? Self.masterChapters[index].accentColor : UIArt.Ink.cream.withAlphaComponent(0.42)
            dot.strokeColor = isActive ? UIArt.Ink.gold.withAlphaComponent(0.88) : .clear
            dot.lineWidth = isActive ? 1.5 : 0
            dot.zPosition = 1
            hitTarget.addChild(dot)
            target.addChild(hitTarget)
        }
    }

    func updateMasterCarouselPresentation(progress: CGFloat) {
        guard let carousel = masterCarousel else { return }

        for index in Self.masterChapters.indices {
            guard let card = carousel.childNode(withName: "master_card_\(index)") else { continue }
            let distance = abs(CGFloat(index) - progress)
            let closeness = max(0, 1 - min(distance, 1))

            card.position.y = masterCarouselCardCenterY + closeness * 34
            let scale = 0.80 + closeness * 0.20
            card.setScale(scale)
            card.alpha = 0.42 + closeness * 0.58
            card.zPosition = 2 + closeness * 10
        }
    }

    private func makeMasterChapterCard(meta: MasterChapterMeta, index: Int, size cardSize: CGSize) -> SKNode {
        let cardW = cardSize.width
        let cardH = cardSize.height
        let accent = meta.accentColor

        let card = SKNode()
        card.name = "master_card_\(index)"

        let groundShadow = SKShapeNode(ellipseOf: CGSize(width: cardW * 0.58, height: 22))
        groundShadow.fillColor = .black.withAlphaComponent(0.30)
        groundShadow.strokeColor = .clear
        groundShadow.position = CGPoint(x: 0, y: -cardH / 2 + 16)
        groundShadow.zPosition = -2
        card.addChild(groundShadow)

        let pad = cardW * 0.055
        let innerW = cardW - pad * 2
        let headerH = cardH * 0.165
        let footerH = cardH * 0.150
        let gap = cardH * 0.022
        let stageH = cardH - pad * 2 - headerH - footerH - gap * 2
        let top = cardH / 2 - pad

        let bloom = SKShapeNode(rectOf: CGSize(width: cardW + 8, height: cardH + 8), cornerRadius: 32)
        bloom.fillColor = .clear
        bloom.strokeColor = accent.withAlphaComponent(0.16)
        bloom.lineWidth = 7
        bloom.zPosition = -1
        card.addChild(bloom)

        let body = SKShapeNode(rectOf: cardSize, cornerRadius: 28)
        body.fillColor = Theme.ink.withAlphaComponent(0.92)
        body.strokeColor = accent.withAlphaComponent(0.82)
        body.lineWidth = 2.5
        body.zPosition = 0
        card.addChild(body)

        // Header
        let header = SKShapeNode(rectOf: CGSize(width: innerW, height: headerH), cornerRadius: headerH * 0.34)
        header.fillColor = accent.withAlphaComponent(0.22)
        header.strokeColor = accent.withAlphaComponent(0.50)
        header.lineWidth = 1.2
        header.position = CGPoint(x: 0, y: top - headerH / 2)
        header.zPosition = 1
        card.addChild(header)

        let name = SKLabelNode(fontNamed: Theme.Font.display)
        name.text = meta.title
        name.fontSize = min(19, cardW * 0.060)
        name.fontColor = UIArt.Ink.cream
        name.verticalAlignmentMode = .center
        name.position = CGPoint(x: 0, y: headerH * 0.16)
        name.zPosition = 1
        header.addChild(name)

        let blurb = SKLabelNode(fontNamed: Theme.Font.body)
        blurb.text = meta.subtitle
        blurb.fontSize = min(10.5, cardW * 0.031)
        blurb.fontColor = UIArt.Ink.cream.withAlphaComponent(0.82)
        blurb.verticalAlignmentMode = .center
        blurb.position = CGPoint(x: 0, y: -headerH * 0.22)
        blurb.zPosition = 1
        header.addChild(blurb)

        // Stage Showcase
        let stageY = top - headerH - gap - stageH / 2
        let stage = SKShapeNode(rectOf: CGSize(width: innerW, height: stageH), cornerRadius: 20)
        stage.fillColor = SKColor(white: 0, alpha: 0.32)
        stage.strokeColor = SKColor(white: 1, alpha: 0.10)
        stage.lineWidth = 1
        stage.position = CGPoint(x: 0, y: stageY)
        stage.zPosition = 1
        card.addChild(stage)

        let halo = SKShapeNode(circleOfRadius: min(innerW, stageH) * 0.34)
        halo.fillColor = accent.withAlphaComponent(0.20)
        halo.strokeColor = .clear
        halo.position = .zero
        halo.zPosition = 1
        stage.addChild(halo)

        let vesselHeight = stageH * 0.68
        let vesselWidth = min(innerW * 0.44, vesselHeight / meta.gameMode.bottleAspect)
        let vessel = BottleNode(index: index, capacity: meta.gameMode.bottleCapacity,
                                width: vesselWidth, height: vesselHeight,
                                silhouette: meta.gameMode.silhouette, allowsCaps: false)
        vessel.setContents(meta.previewColors)
        vessel.position = CGPoint(x: 0, y: -vesselHeight / 2)
        vessel.zPosition = 2
        stage.addChild(vessel)

        let bob = SKAction.sequence([
            .moveBy(x: 0, y: 4, duration: 1.6),
            .moveBy(x: 0, y: -4, duration: 1.6)
        ])
        bob.timingMode = .easeInEaseOut
        vessel.run(.repeatForever(bob))

        if meta.chapter == 3 {
            // User request: Poster features a key lodged/stuck inside the glass opening!
            let keyPoster = BottleArt.createGoldenKeyNode(size: CGSize(width: vesselWidth * 0.46, height: vesselWidth * 0.82))
            keyPoster.position = CGPoint(x: 2, y: vesselHeight - 6)
            keyPoster.zRotation = .pi * 0.14 // Wedged in the mouth rim!
            keyPoster.zPosition = 10
            vessel.addChild(keyPoster)

            let mouthSpark = SKShapeNode(circleOfRadius: vesselWidth * 0.28)
            mouthSpark.fillColor = SKColor(red: 1.0, green: 0.88, blue: 0.35, alpha: 0.35)
            mouthSpark.strokeColor = .clear
            mouthSpark.position = CGPoint(x: 0, y: vesselHeight - 6)
            mouthSpark.zPosition = 9
            vessel.addChild(mouthSpark)
            let shimmer = SKAction.sequence([
                .scale(to: 1.25, duration: 0.8),
                .scale(to: 0.90, duration: 0.8)
            ])
            shimmer.timingMode = .easeInEaseOut
            mouthSpark.run(.repeatForever(shimmer))

            let badgeLabel = SKLabelNode(fontNamed: Theme.Font.display)
            badgeLabel.text = "🍾 CLASSIC RELIC"
            badgeLabel.fontSize = min(9.5, cardW * 0.029)
            badgeLabel.fontColor = UIArt.Ink.cream
            badgeLabel.verticalAlignmentMode = .center
            badgeLabel.zPosition = 1

            let chip = SKShapeNode(rectOf: CGSize(width: badgeLabel.frame.width + 18, height: 20), cornerRadius: 10)
            chip.fillColor = accent.withAlphaComponent(0.35)
            chip.strokeColor = accent.withAlphaComponent(0.60)
            chip.lineWidth = 1
            chip.position = CGPoint(x: innerW / 2 - badgeLabel.frame.width / 2 - 18, y: stageH / 2 - 18)
            chip.zPosition = 3
            chip.addChild(badgeLabel)
            stage.addChild(chip)
        } else {
            let badgeLabel = SKLabelNode(fontNamed: Theme.Font.display)
            badgeLabel.text = "RECIPE TARGET"
            badgeLabel.fontSize = min(9.5, cardW * 0.029)
            badgeLabel.fontColor = UIArt.Ink.cream
            badgeLabel.verticalAlignmentMode = .center
            badgeLabel.zPosition = 1

            let chip = SKShapeNode(rectOf: CGSize(width: badgeLabel.frame.width + 18, height: 20), cornerRadius: 10)
            chip.fillColor = accent.withAlphaComponent(0.35)
            chip.strokeColor = accent.withAlphaComponent(0.60)
            chip.lineWidth = 1
            chip.position = CGPoint(x: innerW / 2 - badgeLabel.frame.width / 2 - 18, y: stageH / 2 - 18)
            chip.zPosition = 3
            chip.addChild(badgeLabel)
            stage.addChild(chip)
        }

        // Footer Progress
        let unlocked = ProgressStore.shared.unlockedMasterLevel(chapter: meta.chapter)
        let isLocked = unlocked == 0
        let stars = (1...MasterLevelGenerator.levelsPerChapter).reduce(0) {
            $0 + ProgressStore.shared.masterStars(forLevel: $1, chapter: meta.chapter)
        }
        let footerY = top - headerH - gap - stageH - gap - footerH / 2

        let trackH: CGFloat = 10
        let track = SKShapeNode(rectOf: CGSize(width: innerW, height: trackH), cornerRadius: trackH / 2)
        track.fillColor = Theme.ink.withAlphaComponent(0.85)
        track.strokeColor = accent.withAlphaComponent(0.40)
        track.lineWidth = 1
        track.position = CGPoint(x: 0, y: footerY + footerH * 0.24)
        track.zPosition = 1
        card.addChild(track)

        let filled = CGFloat(max(0, unlocked - 1)) / CGFloat(MasterLevelGenerator.levelsPerChapter - 1)
        if filled > 0 && !isLocked {
            let crop = SKCropNode()
            let mask = SKShapeNode(rectOf: CGSize(width: innerW, height: trackH), cornerRadius: trackH / 2)
            mask.fillColor = .white
            mask.strokeColor = .clear
            crop.maskNode = mask
            crop.zPosition = 0

            let fillW = innerW * filled
            let fill = SKShapeNode(rectOf: CGSize(width: fillW, height: trackH))
            fill.fillColor = accent.withAlphaComponent(0.85)
            fill.strokeColor = .clear
            fill.position = CGPoint(x: (fillW - innerW) / 2, y: 0)
            crop.addChild(fill)
            track.addChild(crop)
        }

        let progress = SKLabelNode(fontNamed: Theme.Font.display)
        progress.text = isLocked ? "🔒 UNLOCKS AT 40 ★" : "LEVEL \(min(MasterLevelGenerator.levelsPerChapter, max(1, unlocked))) / \(MasterLevelGenerator.levelsPerChapter)"
        progress.fontSize = min(11.5, cardW * 0.036)
        progress.fontColor = isLocked ? Theme.coral : UIArt.Ink.cream.withAlphaComponent(0.92)
        progress.horizontalAlignmentMode = .left
        progress.verticalAlignmentMode = .center
        progress.position = CGPoint(x: -innerW / 2, y: footerY - footerH * 0.24)
        progress.zPosition = 1
        card.addChild(progress)

        let starCount = SKLabelNode(fontNamed: Theme.Font.display)
        starCount.text = "★ \(stars)"
        starCount.fontSize = min(11.5, cardW * 0.036)
        starCount.fontColor = Theme.star
        starCount.horizontalAlignmentMode = .right
        starCount.verticalAlignmentMode = .center
        starCount.position = CGPoint(x: innerW / 2, y: footerY - footerH * 0.24)
        starCount.zPosition = 1
        card.addChild(starCount)

        return card
    }

    // MARK: - Master Level Grid (Identical to Worlds Level Grid Architecture)

    func buildMasterLevelGrid(in container: SKNode? = nil) {
        let target = container ?? contentLayer
        addTabArtwork(named: "shop_lab_bright", to: target)

        let chapterIdx = currentMasterChapterIndex
        let meta = Self.masterChapters[chapterIdx]
        let accent = meta.accentColor
        let unlocked = ProgressStore.shared.unlockedMasterLevel(chapter: meta.chapter)
        let progress = min(MasterLevelGenerator.levelsPerChapter, max(1, unlocked))
        let nextLevel = unlocked <= MasterLevelGenerator.levelsPerChapter ? unlocked : nil
        let totalPages = (MasterLevelGenerator.levelsPerChapter + Self.levelsPerPage - 1) / Self.levelsPerPage
        currentWorld = max(1, min(totalPages, currentWorld))

        let topY = safeTop
        let width = min(size.width * 0.90, 370)

        addMasterLevelGridHeader(meta: meta, progress: progress, width: width, topY: topY, to: target)

        let dotsY = safeBottomMargin + tabBarHeight + 12
        let boardTop = topY - 112
        let boardBottom = dotsY + 26
        let boardSize = CGSize(width: width, height: boardTop - boardBottom)
        let boardCentre = CGPoint(x: size.width / 2, y: (boardTop + boardBottom) / 2)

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

        let viewport = SKCropNode()
        let mask = SKShapeNode(rectOf: boardSize, cornerRadius: 26)
        mask.fillColor = .white
        mask.strokeColor = .clear
        viewport.maskNode = mask
        viewport.position = boardCentre
        viewport.zPosition = 3
        target.addChild(viewport)

        let strip = SKNode()
        strip.name = "master_level_page_strip"
        strip.position = CGPoint(x: -CGFloat(currentWorld - 1) * boardSize.width, y: 0)
        viewport.addChild(strip)
        masterLevelPageStrip = strip
        masterLevelPageWidth = boardSize.width

        for page in max(1, currentWorld - 1)...min(totalPages, currentWorld + 1) {
            let holder = SKNode()
            holder.position = CGPoint(x: CGFloat(page - 1) * boardSize.width, y: 0)
            strip.addChild(holder)
            addMasterLevelPage(page, chapter: meta.chapter, progress: progress, nextLevel: nextLevel,
                               boardSize: boardSize, to: holder)
        }

        addMasterLevelPageDots(totalPages: totalPages, y: dotsY, accent: accent, to: target)
    }

    private func addMasterLevelGridHeader(meta: MasterChapterMeta, progress: Int, width: CGFloat,
                                          topY: CGFloat, to target: SKNode) {
        let startLevel = (currentWorld - 1) * Self.levelsPerPage + 1
        let endLevel = min(MasterLevelGenerator.levelsPerChapter, startLevel + Self.levelsPerPage - 1)

        let back = SKShapeNode(rectOf: CGSize(width: 40, height: 40), cornerRadius: 14)
        back.name = "back_to_master_chapters"
        back.fillColor = Theme.ink.withAlphaComponent(0.88)
        back.strokeColor = meta.accentColor.withAlphaComponent(0.75)
        back.lineWidth = 1.6
        back.position = CGPoint(x: size.width / 2 - width / 2 + 20, y: topY - 70)
        back.zPosition = 4
        let backGlyph = UIArt.sprite(UIArt.arrowLeft, side: 20)
        backGlyph.zPosition = 1
        back.addChild(backGlyph)
        target.addChild(back)

        let eyebrow = UIArt.caption("\(meta.title) CHAPTER", fontSize: 11, color: meta.accentColor)
        eyebrow.position = CGPoint(x: size.width / 2, y: topY + 8)
        eyebrow.zPosition = 3
        target.addChild(eyebrow)

        let title = UIArt.caption("LEVELS \(startLevel)—\(endLevel)", fontSize: min(25, size.width * 0.064))
        title.position = CGPoint(x: size.width / 2, y: topY - 26)
        title.zPosition = 3
        target.addChild(title)

        let summaryH: CGFloat = 36
        let summary = SKShapeNode(rectOf: CGSize(width: width * 0.70, height: summaryH),
                                  cornerRadius: summaryH / 2)
        summary.fillColor = Theme.ink.withAlphaComponent(0.82)
        summary.strokeColor = meta.accentColor.withAlphaComponent(0.55)
        summary.lineWidth = 1.2
        summary.position = CGPoint(x: size.width / 2, y: topY - 70)
        summary.zPosition = 3
        let summaryText = SKLabelNode(fontNamed: Theme.Font.display)
        summaryText.text = "\(progress) / \(MasterLevelGenerator.levelsPerChapter) COMPLETE"
        summaryText.fontSize = min(12, width * 0.034)
        summaryText.fontColor = UIArt.Ink.cream
        summaryText.verticalAlignmentMode = .center
        summary.addChild(summaryText)
        target.addChild(summary)
    }

    private func addMasterLevelPage(_ page: Int, chapter: Int, progress: Int, nextLevel: Int?,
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

        let mode: GameMode = (chapter == 1) ? .flask : (chapter == 2 ? .decanter : .classic)

        for index in 0..<Self.levelsPerPage {
            let level = startLevel + index
            guard level <= MasterLevelGenerator.levelsPerChapter else { break }
            let row = index / columns
            let column = index % columns
            let tile = LevelTile(level: level,
                                 size: tileWidth,
                                 stars: ProgressStore.shared.masterStars(forLevel: level, chapter: chapter),
                                 isLocked: level > progress,
                                 isNext: level == nextLevel,
                                 gameMode: mode)
            tile.name = "tile_master_\(chapter)_\(level)"
            tile.position = CGPoint(
                x: -boardSize.width / 2 + padX + cellW * (CGFloat(column) + 0.5),
                y: boardSize.height / 2 - padY - cellH * (CGFloat(row) + 0.5))
            tile.zPosition = 3
            holder.addChild(tile)
        }
    }

    private func addMasterLevelPageDots(totalPages: Int, y: CGFloat, accent: SKColor, to target: SKNode) {
        let count = totalPages
        let spacing = min(20, (size.width * 0.8) / CGFloat(max(1, count)))
        let startX = size.width / 2 - CGFloat(count - 1) * spacing / 2

        for index in 0..<count {
            let hitTarget = SKShapeNode(circleOfRadius: spacing / 2)
            hitTarget.name = "master_level_page_dot_\(index + 1)"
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

    func openMaster(chapter: Int, level: Int) {
        guard !isOpeningGame else { return }
        isOpeningGame = true
        UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred()
        let mode: GameMode = (chapter == 1) ? .flask : (chapter == 2 ? .decanter : .classic)
        SceneCoordinator.shared.presentGame(mode: mode, levelNumber: level,
                                            masterChapter: chapter, masterLevel: level,
                                            transition: .push(with: .left, duration: 0.16))
    }
}
