//
//  HomeScene+WorldsTab.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension HomeScene {

    // MARK: - Tab 1: Worlds

    /// Two-tone fill shown in each chapter's preview vessel, drawn from that
    /// chapter's own palette so the grid reads as eight different drinks.
    private static func previewFill(for mode: GameMode) -> [SodaColor] {
        switch mode {
        case .classic:  return [.lemon, .blueRaspberry]
        case .pitcher:  return [.mint, .lime]
        case .goblet:   return [.orange, .cherry]
        case .flask:    return [.lime, .mint]
        case .beaker:   return [.orange, .lemon]
        case .testTube: return [.blueberry, .grape]
        case .jug:      return [.cola, .orange]
        case .decanter: return [.cherry, .bubblegum]
        }
    }

    /// A home-screen style chapter carousel: one generous chapter card per
    /// page, with a row of dots that makes all eight destinations discoverable
    /// without shrinking any one of them into a grid tile.
    func buildVerticalChaptersMenu(in container: SKNode? = nil) {
        let target = container ?? contentLayer
        addTabArtwork(named: "worlds_lab_bright", to: target)
        let topY = safeTop
        currentChapterIndex = max(0, min(GameMode.allCases.count - 1, currentChapterIndex))

        let header = UIArt.caption("CHOOSE A CHAPTER", fontSize: min(24, size.width * 0.059))
        header.position = CGPoint(x: size.width / 2, y: topY - 4)
        header.zPosition = 3
        target.addChild(header)

        let subtitle = SKLabelNode(fontNamed: Theme.Font.body)
        subtitle.text = "SWIPE TO BROWSE · TAP A CARD TO PLAY"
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
        chapterCarouselCardCenterY = cardCenterY
        // The viewport keeps the next/previous chapter inside the Worlds tab
        // while it slides under the finger; it must never spill over the
        // neighbouring main tabs in the outer page strip.
        let carouselViewport = SKCropNode()
        let viewportMask = SKSpriteNode(color: .white, size: size)
        viewportMask.position = CGPoint(x: size.width / 2, y: size.height / 2)
        carouselViewport.maskNode = viewportMask
        carouselViewport.zPosition = 2
        target.addChild(carouselViewport)

        let carousel = SKNode()
        carousel.name = "chapter_carousel"
        carousel.position = CGPoint(x: -CGFloat(currentChapterIndex) * size.width, y: 0)
        carouselViewport.addChild(carousel)
        chapterCarousel = carousel

        // The centred chapter rests on a small magical podium. Its card lifts
        // over this ellipse as it approaches the middle of the carousel,
        // giving the horizontal drag a little depth instead of a flat pager.
        let podium = SKShapeNode(ellipseOf: CGSize(width: cardW * 0.76, height: 34))
        podium.fillColor = Theme.ink.withAlphaComponent(0.52)
        podium.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.46)
        podium.lineWidth = 1.5
        podium.position = CGPoint(x: size.width / 2, y: cardBottom + 38)
        podium.zPosition = -1
        carouselViewport.addChild(podium)

        let innerGlow = SKShapeNode(ellipseOf: CGSize(width: cardW * 0.54, height: 16))
        innerGlow.fillColor = GameMode.allCases[currentChapterIndex].accentColor.withAlphaComponent(0.20)
        innerGlow.strokeColor = .clear
        innerGlow.zPosition = 1
        podium.addChild(innerGlow)

        for (index, mode) in GameMode.allCases.enumerated() {
            let card = makeChapterCard(mode: mode, index: index,
                                       size: CGSize(width: cardW, height: cardH))
            card.position = CGPoint(x: CGFloat(index) * size.width + size.width / 2,
                                    y: cardCenterY)
            carousel.addChild(card)
        }

        updateChapterCarouselPresentation(progress: CGFloat(currentChapterIndex))

        addChapterDots(y: dotsY, activeIndex: currentChapterIndex, to: target)
    }

    private func addChapterDots(y: CGFloat, activeIndex: Int, to target: SKNode) {
        let count = GameMode.allCases.count
        let spacing: CGFloat = 20
        let startX = size.width / 2 - CGFloat(count - 1) * spacing / 2

        for index in 0..<count {
            let hitTarget = SKShapeNode(circleOfRadius: 12)
            hitTarget.name = "chapter_page_dot_\(index)"
            hitTarget.fillColor = .clear
            hitTarget.strokeColor = .clear
            hitTarget.position = CGPoint(x: startX + CGFloat(index) * spacing, y: y)
            hitTarget.zPosition = 3

            let isActive = index == activeIndex
            let dot = SKShapeNode(circleOfRadius: isActive ? 5 : 3.5)
            dot.fillColor = isActive ? GameMode.allCases[index].accentColor : UIArt.Ink.cream.withAlphaComponent(0.42)
            dot.strokeColor = isActive ? UIArt.Ink.gold.withAlphaComponent(0.88) : .clear
            dot.lineWidth = isActive ? 1 : 0
            dot.zPosition = 1
            hitTarget.addChild(dot)
            target.addChild(hitTarget)
        }
    }

    /// Gives the page strip a carousel feel: the nearest chapter becomes the
    /// foreground card, rises onto the podium and stays fully bright, while
    /// neighbouring chapters sit lower, smaller and behind it.
    func updateChapterCarouselPresentation(progress: CGFloat) {
        guard let carousel = chapterCarousel else { return }

        for index in GameMode.allCases.indices {
            guard let card = carousel.childNode(withName: "mode_card_\(index)") else { continue }
            let distance = abs(CGFloat(index) - progress)
            let closeness = max(0, 1 - min(distance, 1))

            card.position.y = chapterCarouselCardCenterY + closeness * 34
            let scale = 0.80 + closeness * 0.20
            card.setScale(scale)
            card.alpha = 0.42 + closeness * 0.58
            card.zPosition = 2 + closeness * 10
        }
    }

    /// One chapter card.
    ///
    /// Drawn in code rather than stamped on the pack's panel: over the bright
    /// aquatic backdrop a pale panel has no edge to speak of, and the pack's
    /// mushroom plaque and potion belonged to a fantasy platformer rather than
    /// to a chapter of this game. The card is a dark slab carrying the
    /// chapter's accent, split into three bands — who it is, what its glass
    /// looks like, how far the player has got — so every card reads the same
    /// way and only the accent and the glassware change between them.
    private func makeChapterCard(mode: GameMode, index: Int, size cardSize: CGSize) -> SKNode {
        let cardW = cardSize.width
        let cardH = cardSize.height
        let accent = mode.accentColor

        let card = SKNode()
        card.name = "mode_card_\(index)"

        // A soft ground-shadow belongs to the card so it rises with it during
        // a swipe and reads as a physical object hovering over the podium.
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

        // A wide, faint stroke outside the body stands in for a glow: SpriteKit
        // has no cheap blur, and a second filled shape would darken the artwork
        // showing through the card's own edge.
        let bloom = SKShapeNode(rectOf: CGSize(width: cardW + 8, height: cardH + 8), cornerRadius: 32)
        bloom.fillColor = .clear
        bloom.strokeColor = accent.withAlphaComponent(0.14)
        bloom.lineWidth = 7
        bloom.zPosition = -1
        card.addChild(bloom)

        let body = SKShapeNode(rectOf: cardSize, cornerRadius: 28)
        body.fillColor = Theme.ink.withAlphaComponent(0.90)
        body.strokeColor = accent.withAlphaComponent(0.78)
        body.lineWidth = 2.5
        body.zPosition = 0
        card.addChild(body)

        // MARK: Header — the chapter's name and what makes it different.

        let header = SKShapeNode(rectOf: CGSize(width: innerW, height: headerH), cornerRadius: headerH * 0.34)
        header.fillColor = accent.withAlphaComponent(0.20)
        header.strokeColor = accent.withAlphaComponent(0.45)
        header.lineWidth = 1.2
        header.position = CGPoint(x: 0, y: top - headerH / 2)
        header.zPosition = 1
        card.addChild(header)

        let name = SKLabelNode(fontNamed: Theme.Font.display)
        name.text = mode.displayName.uppercased()
        name.fontSize = min(21, cardW * 0.065)
        name.fontColor = UIArt.Ink.cream
        name.verticalAlignmentMode = .center
        name.position = CGPoint(x: 0, y: headerH * 0.16)
        name.zPosition = 1
        header.addChild(name)

        let blurb = SKLabelNode(fontNamed: Theme.Font.body)
        blurb.text = mode.subtitle
        blurb.fontSize = min(11, cardW * 0.033)
        blurb.fontColor = UIArt.Ink.cream.withAlphaComponent(0.70)
        blurb.verticalAlignmentMode = .center
        blurb.position = CGPoint(x: 0, y: -headerH * 0.22)
        blurb.zPosition = 1
        header.addChild(blurb)

        // MARK: Stage — the chapter's real glassware, filled and lit as in play.

        let stageY = top - headerH - gap - stageH / 2
        let stage = SKShapeNode(rectOf: CGSize(width: innerW, height: stageH), cornerRadius: 20)
        stage.fillColor = Theme.surface.withAlphaComponent(0.40)
        stage.strokeColor = accent.withAlphaComponent(0.22)
        stage.lineWidth = 1
        stage.position = CGPoint(x: 0, y: stageY)
        stage.zPosition = 1
        card.addChild(stage)

        // Stacked discs stand in for a radial gradient. A single flat circle
        // reads as a coloured coin sitting behind the glass; nine faint ones
        // fade out towards the edge the way a light source would.
        for step in 0..<9 {
            let disc = SKShapeNode(circleOfRadius: stageH * (0.38 - CGFloat(step) * 0.032))
            disc.fillColor = accent.withAlphaComponent(0.028)
            disc.strokeColor = .clear
            disc.zPosition = 0
            stage.addChild(disc)
        }

        let vesselHeight = stageH * 0.74
        let vesselWidth = min(innerW * 0.46, vesselHeight / mode.bottleAspect)
        let vessel = BottleNode(index: index, capacity: mode.bottleCapacity,
                                width: vesselWidth, height: vesselHeight,
                                silhouette: mode.silhouette, allowsCaps: false)
        vessel.setContents(Self.previewFill(for: mode))
        vessel.position = CGPoint(x: 0, y: -vesselHeight / 2)
        vessel.zPosition = 2
        stage.addChild(vessel)

        let bob = SKAction.sequence([
            .moveBy(x: 0, y: 3, duration: 1.5 + Double(index) * 0.09),
            .moveBy(x: 0, y: -3, duration: 1.5 + Double(index) * 0.09)
        ])
        bob.timingMode = .easeInEaseOut
        vessel.run(.repeatForever(bob))

        // How deep this chapter's glass is, which is the thing that actually
        // changes how it plays.
        // The glass deepens partway through a chapter, so the card shows the
        // range rather than claiming the shallow figure all the way to 120.
        let depth = SKLabelNode(fontNamed: Theme.Font.display)
        let shallow = mode.bottleCapacity
        let deep = LevelGenerator.capacity(forLevel: LevelGenerator.levelsPerChapter, mode: mode)
        depth.text = deep > shallow ? "\(shallow)–\(deep) LAYERS" : "\(shallow) LAYERS"
        depth.fontSize = min(9.5, cardW * 0.029)
        depth.fontColor = UIArt.Ink.cream.withAlphaComponent(0.9)
        depth.verticalAlignmentMode = .center
        depth.zPosition = 1

        let chip = SKShapeNode(rectOf: CGSize(width: depth.frame.width + 18, height: 20), cornerRadius: 10)
        chip.fillColor = accent.withAlphaComponent(0.30)
        chip.strokeColor = accent.withAlphaComponent(0.55)
        chip.lineWidth = 1
        chip.position = CGPoint(x: innerW / 2 - depth.frame.width / 2 - 19, y: stageH / 2 - 18)
        chip.zPosition = 3
        chip.addChild(depth)
        stage.addChild(chip)

        // MARK: Footer — progress through the chapter or unlock button.

        let isUnlocked = ProgressStore.shared.isChapterUnlocked(mode: mode)
        let footerY = top - headerH - gap - stageH - gap - footerH / 2

        if !isUnlocked {
            // Lock overlay on stage
            let lockScrim = SKShapeNode(rectOf: CGSize(width: innerW, height: stageH), cornerRadius: 20)
            lockScrim.fillColor = SKColor.black.withAlphaComponent(0.65)
            lockScrim.strokeColor = .clear
            lockScrim.zPosition = 10
            stage.addChild(lockScrim)

            let lockIcon = SKLabelNode(fontNamed: Theme.Font.display)
            lockIcon.text = "🔒"
            lockIcon.fontSize = 32
            lockIcon.verticalAlignmentMode = .center
            lockIcon.position = .zero
            lockIcon.zPosition = 11
            stage.addChild(lockIcon)

            // Unlock Button
            let unlockBtnH = footerH * 0.78
            let unlockBtn = SKShapeNode(rectOf: CGSize(width: innerW, height: unlockBtnH), cornerRadius: unlockBtnH / 2)
            unlockBtn.name = "unlock_btn_\(index)"
            unlockBtn.fillColor = SKColor(red: 0.08, green: 0.38, blue: 0.26, alpha: 0.95)
            unlockBtn.strokeColor = UIArt.Ink.gold
            unlockBtn.lineWidth = 1.8
            unlockBtn.position = CGPoint(x: 0, y: footerY)
            unlockBtn.zPosition = 2
            card.addChild(unlockBtn)

            let unlockLabel = SKLabelNode(fontNamed: Theme.Font.display)
            let cost = ProgressStore.chapterUnlockCoinCost(for: mode)
            unlockLabel.text = "UNLOCK  🪙 \(cost)"
            unlockLabel.fontSize = min(12.5, cardW * 0.040)
            unlockLabel.fontColor = UIArt.Ink.gold
            unlockLabel.verticalAlignmentMode = .center
            unlockLabel.position = .zero
            unlockLabel.zPosition = 1
            unlockBtn.addChild(unlockLabel)
        } else {
            let level = min(LevelGenerator.levelsPerChapter, ProgressStore.shared.unlockedLevel(forMode: mode))
            let stars = (1...LevelGenerator.levelsPerChapter).reduce(0) { $0 + ProgressStore.shared.stars(forLevel: $1, mode: mode) }

            let trackH: CGFloat = 10
            let track = SKShapeNode(rectOf: CGSize(width: innerW, height: trackH), cornerRadius: trackH / 2)
            track.fillColor = Theme.ink.withAlphaComponent(0.85)
            track.strokeColor = accent.withAlphaComponent(0.40)
            track.lineWidth = 1
            track.position = CGPoint(x: 0, y: footerY + footerH * 0.24)
            track.zPosition = 1
            card.addChild(track)

            let filled = CGFloat(level - 1) / CGFloat(LevelGenerator.levelsPerChapter - 1)
            if filled > 0 {
                // Cropped to the track rather than drawn as its own rounded pill:
                // one level in, a pill is a lone dot floating at the left end.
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
            progress.text = "LEVEL \(level) / \(LevelGenerator.levelsPerChapter)"
            progress.fontSize = min(11.5, cardW * 0.036)
            progress.fontColor = UIArt.Ink.cream.withAlphaComponent(0.92)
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
        }

        return card
    }
}
