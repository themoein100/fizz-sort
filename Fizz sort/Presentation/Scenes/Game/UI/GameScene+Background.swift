//
//  GameScene+Background.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension GameScene {

    // MARK: - Background
    func buildBackground() {
        let backdrop = SKSpriteNode()
        backdrop.name = "backdrop"
        backdrop.zPosition = -100
        addChild(backdrop)

        // A wide, edgeless pool of light behind the board. Drawn as a radial
        // gradient rather than a filled circle, which showed as a hard rimmed
        // disc floating in the middle of the screen.
        let auraSide = min(size.width, size.height) * 1.5
        let aura = SKSpriteNode(texture: auraTexture(side: auraSide, color: .white),
                                size: CGSize(width: auraSide, height: auraSide))
        aura.name = "bgAura"
        aura.zPosition = -99
        aura.position = CGPoint(x: size.width / 2, y: size.height * 0.52)
        addChild(aura)

        let particles = SKEmitterNode()
        particles.name = "bgParticles"
        particles.particleTexture = BottleArt.discTexture()
        particles.particleBirthRate = 4
        particles.particleLifetime = 8.0
        particles.particleSize = CGSize(width: 8, height: 8)
        particles.particleScaleRange = 0.8
        particles.particleAlpha = 0.25
        particles.particleAlphaSpeed = -0.03
        particles.particleSpeed = 22
        particles.particleSpeedRange = 12
        particles.emissionAngle = .pi / 2
        particles.emissionAngleRange = 0.6
        particles.particleColor = .white
        particles.particlePositionRange = CGVector(dx: size.width, dy: size.height)
        particles.position = CGPoint(x: size.width / 2, y: size.height / 2)
        particles.zPosition = -98
        addChild(particles)

        // Alchemical laboratory workbench countertop across the bottom screen (above controls)
        let bottomInset = view?.safeAreaInsets.bottom ?? 34
        let benchH: CGFloat = 20.0
        let benchY = bottomInset + 82.0
        let workbench = SKSpriteNode(texture: ShelfArt.workbenchTexture(width: size.width, height: benchH),
                                     size: CGSize(width: size.width, height: benchH))
        workbench.name = "bgWorkbench"
        workbench.position = CGPoint(x: size.width / 2, y: benchY)
        workbench.zPosition = -95
        addChild(workbench)

        // Warm alchemical laboratory ambient lights in the upper background corners
        for (idx, side) in [-1.0, 1.0].enumerated() {
            let lamp = SKShapeNode(circleOfRadius: min(size.width * 0.16, 70))
            lamp.name = "bgLamp_\(idx)"
            lamp.fillColor = SKColor(red: 1.0, green: 0.82, blue: 0.40, alpha: 0.055)
            lamp.strokeColor = .clear
            lamp.position = CGPoint(x: size.width / 2 + CGFloat(side) * size.width * 0.40,
                                    y: size.height * 0.78)
            lamp.zPosition = -97
            let pulse = SKAction.sequence([
                .scale(to: 1.15, duration: 3.2 + Double(idx) * 0.5),
                .scale(to: 0.92, duration: 3.6 + Double(idx) * 0.5)
            ])
            lamp.run(.repeatForever(pulse))
            addChild(lamp)
        }

        let initialLevel = startingLevel ?? ProgressStore.shared.lastPlayedLevel
        applyBackdrop(forLevel: initialLevel)
    }

    /// Repainted per level, so progress shows in the room and not just the label.
    func applyBackdrop(forLevel level: Int) {
        guard let backdrop = childNode(withName: "backdrop") as? SKSpriteNode else { return }
        let palette = Theme.backdrop(forLevel: level)
        backdrop.texture = backgroundTexture(size: size,
                                             top: palette.top, bottom: palette.bottom)
        backgroundColor = palette.bottom

        if let aura = childNode(withName: "bgAura") as? SKSpriteNode {
            aura.texture = auraTexture(side: aura.size.width, color: palette.top)
        }

        layoutBackdrop()
    }

    func layoutBackdrop() {
        guard let backdrop = childNode(withName: "backdrop") as? SKSpriteNode else { return }
        backdrop.position = CGPoint(x: size.width / 2, y: size.height / 2)
        backdrop.size = size
        childNode(withName: "bgAura")?.position = CGPoint(x: size.width / 2, y: size.height * 0.52)

        let bottomInset = view?.safeAreaInsets.bottom ?? 34
        if let bench = childNode(withName: "bgWorkbench") as? SKSpriteNode {
            bench.position = CGPoint(x: size.width / 2, y: bottomInset + 82.0)
            bench.size = CGSize(width: size.width, height: 20.0)
        }
        for (idx, side) in [-1.0, 1.0].enumerated() {
            childNode(withName: "bgLamp_\(idx)")?.position = CGPoint(x: size.width / 2 + CGFloat(side) * size.width * 0.40,
                                                                    y: size.height * 0.78)
        }
    }

    /// A centre-bright glow that fades to fully transparent well before the
    /// sprite's edge, so no boundary is ever visible.
    private func auraTexture(side: CGFloat, color: SKColor) -> SKTexture {
        let canvas = CGSize(width: 256, height: 256)
        let renderer = UIGraphicsImageRenderer(size: canvas)
        let image = renderer.image { context in
            let colors = [color.withAlphaComponent(0.20).cgColor,
                          color.withAlphaComponent(0.10).cgColor,
                          color.withAlphaComponent(0).cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                            colors: colors,
                                            locations: [0, 0.45, 1]) else { return }
            let middle = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
            context.cgContext.drawRadialGradient(gradient,
                                                 startCenter: middle, startRadius: 0,
                                                 endCenter: middle, endRadius: canvas.width / 2,
                                                 options: [])
        }
        return SKTexture(image: image)
    }

    private func backgroundTexture(size: CGSize, top: SKColor, bottom: SKColor) -> SKTexture {
        let canvas = CGSize(width: max(320, size.width), height: max(640, size.height))
        let renderer = UIGraphicsImageRenderer(size: canvas)
        let image = renderer.image { context in
            let cg = context.cgContext
            let midColor = SKColor.blend(top: top, bottom: bottom, factor: 0.45)
            let colors = [bottom.cgColor, midColor.cgColor, top.cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                            colors: colors, locations: [0, 0.45, 1]) else { return }
            cg.drawLinearGradient(gradient,
                                  start: .zero,
                                  end: CGPoint(x: 0, y: canvas.height),
                                  options: [])

            // Subtle organic contour topography waves matching the reference aesthetic
            cg.saveGState()
            cg.setLineWidth(1.5)
            let waveCount = 5
            for i in 1...waveCount {
                let progress = CGFloat(i) / CGFloat(waveCount + 1)
                let baseY = canvas.height * progress
                let waveColor = UIColor(white: 1.0, alpha: 0.025 + CGFloat(i) * 0.005)
                cg.setStrokeColor(waveColor.cgColor)

                let path = UIBezierPath()
                let startX: CGFloat = -20
                let endX = canvas.width + 20
                path.move(to: CGPoint(x: startX, y: baseY))

                let cp1 = CGPoint(x: canvas.width * 0.25, y: baseY + (i.isMultiple(of: 2) ? 40 : -35))
                let cp2 = CGPoint(x: canvas.width * 0.75, y: baseY + (i.isMultiple(of: 2) ? -35 : 40))
                path.addCurve(to: CGPoint(x: endX, y: baseY + (i.isMultiple(of: 2) ? 15 : -15)),
                              controlPoint1: cp1,
                              controlPoint2: cp2)
                cg.addPath(path.cgPath)
                cg.strokePath()
            }
            cg.restoreGState()
        }
        return SKTexture(image: image)
    }
}
