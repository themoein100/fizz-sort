//
//  GameScene+Pause.swift
//  Fizz sort
//

import SpriteKit
import UIKit

extension GameScene {

    // MARK: - Pause card

    /// The pack's parchment panel with the three things a paused player wants:
    /// carry on, start the level over, or go back to the map.
    func showPauseCard() {
        guard childNode(withName: "pauseOverlay") == nil else { return }

        let overlay = SKNode()
        overlay.name = "pauseOverlay"
        overlay.zPosition = 1100
        addChild(overlay)

        let dimmer = SKSpriteNode(color: SKColor(white: 0, alpha: 0.55), size: size)
        dimmer.position = CGPoint(x: size.width / 2, y: size.height / 2)
        overlay.addChild(dimmer)

        let panelWidth = min(size.width * 0.84, 320)
        let panelHeight = panelWidth
        let panel = SKSpriteNode(imageNamed: UIArt.panel)
        panel.name = "pauseCard"
        panel.size = CGSize(width: panelWidth, height: panelHeight)
        panel.position = CGPoint(x: size.width / 2, y: size.height / 2)
        overlay.addChild(panel)

        // Corner Close button
        let closeDiameter = min(panelWidth * 0.13, 38)
        let closeBtn = ButtonNode(face: .art(UIArt.close), diameter: closeDiameter) { [weak self] in
            self?.dismissPauseCard()
        }
        closeBtn.position = CGPoint(x: panelWidth * 0.37, y: panelHeight * 0.37)
        closeBtn.zPosition = 10
        panel.addChild(closeBtn)
        pauseButtons.append(closeBtn)

        let title = SKLabelNode(fontNamed: Theme.Font.display)
        title.text = "PAUSED"
        title.fontSize = min(26, panelWidth * 0.088)
        title.fontColor = UIArt.Ink.cream
        title.verticalAlignmentMode = .center
        title.position = CGPoint(x: 0, y: panelHeight * 0.27)
        title.zPosition = 1
        panel.addChild(title)

        let subtitle = SKLabelNode(fontNamed: Theme.Font.body)
        subtitle.text = "Level \(session.level.number) · \(session.totalMoves) moves"
        subtitle.fontSize = min(13, panelWidth * 0.042)
        subtitle.fontColor = UIArt.Ink.cream.withAlphaComponent(0.75)
        subtitle.verticalAlignmentMode = .center
        subtitle.position = CGPoint(x: 0, y: panelHeight * 0.17)
        subtitle.zPosition = 1
        panel.addChild(subtitle)

        let hapticsRow = makeQuickHapticsRow(width: panelWidth * 0.68)
        hapticsRow.position = CGPoint(x: 0, y: panelHeight * 0.035)
        hapticsRow.zPosition = 2
        panel.addChild(hapticsRow)

        let diameter = min(panelWidth * 0.17, 52)
        let specs: [(face: ButtonNode.Face, caption: String, action: () -> Void)] = [
            (.art(UIArt.play),           "RESUME",  { [weak self] in self?.dismissPauseCard() }),
            (.symbol("arrow.clockwise"), "RESTART", { [weak self] in
                self?.dismissPauseCard()
                self?.performRestart()
            }),
            (.art(UIArt.home),           "MAP",     { [weak self] in
                // showLevelMap owns the quit penalty so every route to the map
                // applies it exactly once.
                self?.childNode(withName: "pauseOverlay")?.removeFromParent()
                self?.showLevelMap()
            })
        ]

        let spacing = diameter * 1.38
        var x = -spacing
        let buttonY = -panelHeight * 0.22
        for spec in specs {
            let button = ButtonNode(face: spec.face, caption: spec.caption,
                                    diameter: diameter, action: spec.action)
            button.position = CGPoint(x: x, y: buttonY)
            // Above the panel it sits on: the view ignores sibling order, so a
            // button left at the panel's own z can be painted over by it.
            button.zPosition = 5
            panel.addChild(button)
            pauseButtons.append(button)
            x += spacing
        }

        overlay.alpha = 0
        panel.setScale(0.78)
        overlay.run(.fadeIn(withDuration: 0.18))
        panel.run(.scale(to: 1.0, duration: 0.22))
    }

    private func makeQuickHapticsRow(width: CGFloat) -> SKNode {
        let row = SKNode()
        row.name = "hapticsToggleRow"

        let bg = SKShapeNode(rectOf: CGSize(width: width, height: 34), cornerRadius: 17)
        bg.fillColor = SKColor(red: 0.04, green: 0.22, blue: 0.29, alpha: 0.85)
        bg.strokeColor = Theme.outline.withAlphaComponent(0.40)
        bg.lineWidth = 1.2
        row.addChild(bg)

        let icon = UIArt.glyph(symbol: "wave.3.right", side: 20)
        icon.position = CGPoint(x: -width / 2 + 22, y: 0)
        icon.zPosition = 1
        row.addChild(icon)

        let label = SKLabelNode(fontNamed: Theme.Font.display)
        label.text = "HAPTICS"
        label.fontSize = 11
        label.fontColor = UIArt.Ink.cream
        label.horizontalAlignmentMode = .left
        label.verticalAlignmentMode = .center
        label.position = CGPoint(x: -width / 2 + 40, y: 0)
        label.zPosition = 1
        row.addChild(label)

        let toggle = makeMiniToggle(isOn: ProgressStore.shared.hapticsEnabled)
        toggle.name = "miniToggle"
        toggle.position = CGPoint(x: width / 2 - 28, y: 0)
        toggle.zPosition = 1
        row.addChild(toggle)

        return row
    }

    private func makeMiniToggle(isOn: Bool) -> SKNode {
        let toggle = SKNode()
        let track = SKShapeNode(rectOf: CGSize(width: 38, height: 20), cornerRadius: 10)
        track.name = "track"
        track.fillColor = isOn ? Theme.aqua.withAlphaComponent(0.85) : Theme.ink.withAlphaComponent(0.9)
        track.strokeColor = isOn ? Theme.aqua : Theme.outline.withAlphaComponent(0.4)
        track.lineWidth = 1.2
        toggle.addChild(track)

        let thumb = SKShapeNode(circleOfRadius: 7)
        thumb.name = "thumb"
        thumb.fillColor = UIArt.Ink.cream
        thumb.strokeColor = .clear
        thumb.position = CGPoint(x: isOn ? 9 : -9, y: 0)
        thumb.zPosition = 1
        toggle.addChild(thumb)

        return toggle
    }

    private func updateHapticsToggleVisual(in row: SKNode, isOn: Bool) {
        guard let toggle = row.childNode(withName: "miniToggle") else { return }
        if let track = toggle.childNode(withName: "track") as? SKShapeNode {
            track.fillColor = isOn ? Theme.aqua.withAlphaComponent(0.85) : Theme.ink.withAlphaComponent(0.9)
            track.strokeColor = isOn ? Theme.aqua : Theme.outline.withAlphaComponent(0.4)
        }
        if let thumb = toggle.childNode(withName: "thumb") {
            thumb.run(.move(to: CGPoint(x: isOn ? 9 : -9, y: 0), duration: 0.15))
        }
    }

    func dismissPauseCard() {
        pauseButtons = []
        guard let overlay = childNode(withName: "pauseOverlay") else { return }
        overlay.run(.sequence([.fadeOut(withDuration: 0.15), .removeFromParent()]))
    }

    /// Routes a touch inside the pause card. Returns false when the card is not
    /// open, so the caller can carry on with the board.
    func handlePauseTouch(_ touch: UITouch) -> Bool {
        guard let overlay = childNode(withName: "pauseOverlay"),
              let panel = overlay.childNode(withName: "pauseCard")
        else { return false }

        let point = touch.location(in: panel)
        for button in pauseButtons where button.contains(scenePoint: point) {
            button.flash()
            button.action()
            return true
        }

        if let hapticsRow = panel.childNode(withName: "hapticsToggleRow") {
            let local = touch.location(in: hapticsRow)
            let panelWidth = (panel as? SKSpriteNode)?.size.width ?? min(size.width * 0.84, 320)
            let rowWidth = panelWidth * 0.68
            if abs(local.x) <= rowWidth / 2 && abs(local.y) <= 20 {
                let enabled = !ProgressStore.shared.hapticsEnabled
                ProgressStore.shared.hapticsEnabled = enabled
                GameAnalytics.shared.settingChanged("haptics", isOn: enabled)
                updateHapticsToggleVisual(in: hapticsRow, isOn: enabled)
                if enabled { haptics.fizzImpactOccurred() }
                return true
            }
        }

        // A tap anywhere else on the dimmed screen closes the card.
        dismissPauseCard()
        return true
    }
}
