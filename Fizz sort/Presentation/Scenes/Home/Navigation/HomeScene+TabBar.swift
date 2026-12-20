//
//  HomeScene+TabBar.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension HomeScene {

    // MARK: - Tab bar

    private var tabDomeCornerRadius: CGFloat { 16 }

    private func makeGoldTrimPath(targetX: CGFloat, domeHeight: CGFloat = 24, domeWidth: CGFloat) -> CGPath {
        let screenW = size.width
        let safeBottom = view?.safeAreaInsets.bottom ?? 20
        let baseBarH = 62 + safeBottom
        // This path follows the same vertical sides and corner radius as the
        // selected card below. Keeping both geometries identical makes the
        // gold trim meet the card tangentially at every tab position.
        let cornerRadius = min(tabDomeCornerRadius, domeHeight)
        let domeTop = baseBarH + domeHeight

        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: baseBarH))

        let domeLeftX = targetX - domeWidth / 2
        let domeRightX = targetX + domeWidth / 2

        path.addLine(to: CGPoint(x: domeLeftX, y: baseBarH))
        path.addLine(to: CGPoint(x: domeLeftX, y: domeTop - cornerRadius))
        path.addArc(center: CGPoint(x: domeLeftX + cornerRadius, y: domeTop - cornerRadius),
                    radius: cornerRadius,
                    startAngle: .pi,
                    endAngle: .pi / 2,
                    clockwise: true)

        path.addLine(to: CGPoint(x: domeRightX - cornerRadius, y: domeTop))
        path.addArc(center: CGPoint(x: domeRightX - cornerRadius, y: domeTop - cornerRadius),
                    radius: cornerRadius,
                    startAngle: .pi / 2,
                    endAngle: 0,
                    clockwise: true)
        path.addLine(to: CGPoint(x: domeRightX, y: baseBarH))

        path.addLine(to: CGPoint(x: screenW, y: baseBarH))

        return path
    }

    private func makeGoldTrimPath(selectedIndex: Int) -> CGPath {
        let screenW = size.width
        let itemW = screenW / 5.0
        let targetX = CGFloat(selectedIndex) * itemW + itemW / 2
        return makeGoldTrimPath(targetX: targetX, domeWidth: tabDomeWidth(for: CGFloat(selectedIndex), itemWidth: itemW))
    }

    /// The outer tabs grow to the screen edge, so their corner is never left
    /// with a sliver of the base bar showing beside it.
    private func tabDomeWidth(for progress: CGFloat, itemWidth: CGFloat) -> CGFloat {
        let distanceToEdge = min(progress, 4 - progress)
        let edgeBlend = max(0, 1 - min(distanceToEdge, 1))
        return itemWidth * (0.90 + 0.10 * edgeBlend)
    }

    /// The selected tab is a flush card: its base is perfectly flat against the
    /// bar, while its two upper corners use the exact same geometry as the
    /// travelling thread.
    private func makeTabDomeCardPath(width: CGFloat, baseBarHeight: CGFloat, domeHeight: CGFloat) -> CGPath {
        let halfWidth = width / 2
        let topY = baseBarHeight + domeHeight
        let cornerRadius = min(tabDomeCornerRadius, domeHeight)
        let path = CGMutablePath()

        path.move(to: CGPoint(x: -halfWidth, y: 0))
        path.addLine(to: CGPoint(x: -halfWidth, y: topY - cornerRadius))
        path.addArc(center: CGPoint(x: -halfWidth + cornerRadius, y: topY - cornerRadius),
                    radius: cornerRadius,
                    startAngle: .pi,
                    endAngle: .pi / 2,
                    clockwise: true)
        path.addLine(to: CGPoint(x: halfWidth - cornerRadius, y: topY))
        path.addArc(center: CGPoint(x: halfWidth - cornerRadius, y: topY - cornerRadius),
                    radius: cornerRadius,
                    startAngle: .pi / 2,
                    endAngle: 0,
                    clockwise: true)
        path.addLine(to: CGPoint(x: halfWidth, y: 0))
        path.closeSubpath()
        return path
    }

    /// The bar carries icons only. The name belongs to the tab you are on, and
    /// appears under its raised icon; five captions at once turned the bar into
    /// a wall of text competing with the artwork above it.
    var tabLabelY: CGFloat {
        (view?.safeAreaInsets.bottom ?? 20) + 12
    }

    /// Dead centre of the bar, home indicator included, which is where an icon
    /// with no caption under it belongs. Hanging it off the label's position
    /// left every idle icon sitting high with a band of empty bar beneath it.
    var tabIconY: CGFloat {
        (62 + (view?.safeAreaInsets.bottom ?? 20)) / 2
    }

    func buildFloatingTabBar() {
        tabLayer.removeAllChildren()
        tabButtons = []

        let screenW = size.width
        let safeBottom = view?.safeAreaInsets.bottom ?? 20
        let baseBarH = 62 + safeBottom
        let totalBarH = baseBarH + 24
        let itemW = screenW / 5.0

        // Base bar, flush at y = 0.
        let barRect = CGRect(x: 0, y: 0, width: screenW, height: baseBarH)
        let barNode = SKShapeNode(rect: barRect)
        barNode.fillColor = Theme.tabBar
        barNode.strokeColor = .clear
        barNode.zPosition = 80
        tabLayer.addChild(barNode)

        // Segment dividers.
        for i in 1...4 {
            let divX = CGFloat(i) * itemW
            let divider = SKShapeNode(rectOf: CGSize(width: 1.5, height: baseBarH * 0.48))
            divider.fillColor = SKColor(white: 1, alpha: 0.12)
            divider.strokeColor = .clear
            divider.position = CGPoint(x: divX, y: baseBarH * 0.45)
            divider.zPosition = 81
            tabLayer.addChild(divider)
        }

        // The thin thread along the top.
        let trim = SKShapeNode(path: makeGoldTrimPath(selectedIndex: selectedTab.rawValue))
        trim.strokeColor = Theme.tabBarThread
        trim.lineWidth = 1.5
        trim.fillColor = .clear
        trim.zPosition = 85
        tabLayer.addChild(trim)
        goldTrimLine = trim

        // Raised dome behind the selected tab.
        let domeW = tabDomeWidth(for: CGFloat(selectedTab.rawValue), itemWidth: itemW)
        let domeH: CGFloat = 24
        let domeNode = SKNode()
        domeNode.zPosition = 82

        // Card body: flat along the bar's bottom edge, rounded only on top.
        let domeCard = SKShapeNode(path: makeTabDomeCardPath(width: domeW, baseBarHeight: baseBarH, domeHeight: domeH))
        domeCard.name = "selected_dome_card"
        domeCard.fillColor = Theme.tabBarSelected
        domeCard.strokeColor = .clear
        domeCard.lineWidth = 0
        domeCard.zPosition = 0
        domeNode.addChild(domeCard)

        // Badge.
        let selectedBadgeContainer = SKNode()
        selectedBadgeContainer.name = "selected_badge_container"
        selectedBadgeContainer.position = CGPoint(x: 0, y: tabLabelY + 36)
        selectedBadgeContainer.zPosition = 1
        domeNode.addChild(selectedBadgeContainer)

        // Label.
        let textLabel = SKLabelNode(fontNamed: Theme.Font.display)
        textLabel.fontSize = 11
        textLabel.fontColor = UIArt.Ink.cream
        textLabel.verticalAlignmentMode = .center
        textLabel.position = CGPoint(x: 0, y: tabLabelY)
        textLabel.zPosition = 1
        domeNode.addChild(textLabel)
        activeTabTextLabel = textLabel

        tabLayer.addChild(domeNode)
        activeTabDome = domeNode

        // Touch areas and the unselected icons.
        for index in 0..<5 {
            let btnX = CGFloat(index) * itemW + itemW / 2
            let btn = SKShapeNode(rectOf: CGSize(width: itemW, height: totalBarH), cornerRadius: 0)
            btn.name = "tab_\(index)"
            btn.fillColor = .clear
            btn.strokeColor = .clear
            btn.position = CGPoint(x: btnX, y: totalBarH / 2)
            btn.zPosition = 84

            let badgeNode = makeTabBadgeNode(for: index, isSelected: false)
            badgeNode.name = "unselected_badge"
            badgeNode.position = CGPoint(x: 0, y: tabIconY - totalBarH / 2)
            btn.addChild(badgeNode)

            tabLayer.addChild(btn)
            tabButtons.append(btn)
        }

        updateTabHighlights(animated: false)
    }

    private func animateThreadToTab(targetIndex: Int, duration: TimeInterval = 0.26) {
        goldTrimLine?.removeAction(forKey: "thread_snap_anim")
        activeTabDome?.removeAction(forKey: "tab_dome_snap_anim")

        let screenW = size.width
        let itemW = screenW / 5.0
        let currentX = activeTabDome?.position.x ?? (CGFloat(selectedTab.rawValue) * itemW + itemW / 2)
        let startProgress = max(0, min(4, (currentX - itemW / 2) / itemW))
        let endProgress = CGFloat(targetIndex)
        let targetX = endProgress * itemW + itemW / 2

        // The card and the trim share the same start/end positions and easing.
        // Keeping the card on its own SpriteKit action prevents it from lagging
        // behind when the trim path is redrawn every animation frame.
        let domeMove = SKAction.moveTo(x: targetX, duration: duration)
        domeMove.timingMode = .easeInEaseOut
        activeTabDome?.run(domeMove, withKey: "tab_dome_snap_anim")

        let action = SKAction.customAction(withDuration: duration) { [weak self] _, elapsedTime in
            guard let self = self else { return }
            let t = CGFloat(elapsedTime / CGFloat(duration))
            // Smooth easeInEaseOut curve
            let easeT = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
            let currentP = startProgress + (endProgress - startProgress) * easeT
            self.updateTabHighlightsForProgress(currentP, movesDome: false)
        }

        let finish = SKAction.run { [weak self] in
            self?.updateTabHighlightsForProgress(endProgress)
        }
        goldTrimLine?.run(.sequence([action, finish]), withKey: "thread_snap_anim")
    }

    func updateTabHighlights(animated: Bool = true) {
        let selectedIdx = selectedTab.rawValue
        if animated {
            animateThreadToTab(targetIndex: selectedIdx, duration: 0.26)
        } else {
            updateTabHighlightsForProgress(CGFloat(selectedIdx))
        }
    }

    func updateTabHighlightsForProgress(_ progress: CGFloat, movesDome: Bool = true) {
        let screenW = size.width
        let itemW = screenW / 5.0
        let clampedProgress = max(0, min(4, progress))
        let targetX = clampedProgress * itemW + itemW / 2

        let nearestIdx = Int(round(clampedProgress))

        let centerDist = abs(clampedProgress - CGFloat(nearestIdx))
        let dynamicDomeH = 24.0 - centerDist * 12.0

        // Crossfade and bounce when the active tab changes.
        if nearestIdx != lastActiveTabIdx {
            lastActiveTabIdx = nearestIdx

            if let badgeContainer = activeTabDome?.childNode(withName: "selected_badge_container") {
                badgeContainer.removeAllActions()
                let fadeOut = SKAction.group([
                    SKAction.scale(to: 0.65, duration: 0.07),
                    SKAction.fadeAlpha(to: 0.0, duration: 0.07)
                ])
                let updateContent = SKAction.run { [weak self] in
                    guard let self = self else { return }
                    badgeContainer.removeAllChildren()
                    badgeContainer.addChild(self.makeTabBadgeNode(for: nearestIdx, isSelected: true))
                }
                let fadeIn = SKAction.group([
                    SKAction.scale(to: 1.0, duration: 0.12),
                    SKAction.fadeAlpha(to: 1.0, duration: 0.12)
                ])
                fadeIn.timingMode = .easeOut
                badgeContainer.run(SKAction.sequence([fadeOut, updateContent, fadeIn]))
            }

            if let label = activeTabTextLabel {
                label.removeAllActions()
                let fadeOut = SKAction.fadeAlpha(to: 0.0, duration: 0.07)
                let updateText = SKAction.run {
                    label.text = Self.tabTitles[nearestIdx]
                }
                let fadeIn = SKAction.fadeAlpha(to: 1.0, duration: 0.12)
                fadeIn.timingMode = .easeOut
                label.run(SKAction.sequence([fadeOut, updateText, fadeIn]))
            }
        }

        // Redraw the gold line for the new selection.
        let domeW = tabDomeWidth(for: clampedProgress, itemWidth: itemW)
        goldTrimLine?.path = makeGoldTrimPath(targetX: targetX, domeHeight: dynamicDomeH, domeWidth: domeW)
        let safeBottom = view?.safeAreaInsets.bottom ?? 20
        let baseBarH = 62 + safeBottom
        (activeTabDome?.childNode(withName: "selected_dome_card") as? SKShapeNode)?.path =
            makeTabDomeCardPath(width: domeW, baseBarHeight: baseBarH, domeHeight: dynamicDomeH)
        if movesDome {
            activeTabDome?.removeAction(forKey: "tab_dome_snap_anim")
            activeTabDome?.position = CGPoint(x: targetX, y: 0)
        }

        // The selected tab's own icon lives on the dome, so hide the idle one.
        for (index, btn) in tabButtons.enumerated() {
            btn.childNode(withName: "unselected_badge")?.isHidden = index == nearestIdx
        }
    }
}
