//
//  HomeScene+Background.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension HomeScene {

    // MARK: - Background

    func buildBackground() {
        childNode(withName: "home_backdrop")?.removeFromParent()

        let backdropLayer = SKNode()
        backdropLayer.name = "home_backdrop"
        backdropLayer.zPosition = -100
        addChild(backdropLayer)

        let palette = Theme.homeBackdrop(for: selectedMode)
        backgroundColor = palette.bottom

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 512))
        let image = renderer.image { context in
            let midColor = SKColor.blend(top: palette.top, bottom: palette.bottom, factor: 0.45)
            let colors = [palette.bottom.cgColor, midColor.cgColor, palette.top.cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                            colors: colors, locations: [0, 0.45, 1]) else { return }
            context.cgContext.drawLinearGradient(gradient, start: .zero,
                                                 end: CGPoint(x: 0, y: 512), options: [])
        }
        let backdrop = SKSpriteNode(texture: SKTexture(image: image), size: size)
        backdrop.position = CGPoint(x: size.width / 2, y: size.height / 2)
        backdrop.zPosition = 0
        backdropLayer.addChild(backdrop)

        let particles = SKEmitterNode()
        particles.particleTexture = BottleArt.discTexture()
        particles.particleBirthRate = 2
        particles.particleLifetime = 6.0
        particles.particleSize = CGSize(width: 6, height: 6)
        particles.particleScaleRange = 0.6
        particles.particleAlpha = 0.18
        particles.particleAlphaSpeed = -0.03
        particles.particleSpeed = 16
        particles.particleSpeedRange = 8
        particles.emissionAngle = .pi / 2
        particles.emissionAngleRange = 0.5
        particles.particleColor = .white
        particles.particlePositionRange = CGVector(dx: size.width, dy: size.height)
        particles.position = CGPoint(x: size.width / 2, y: size.height / 2)
        particles.zPosition = 2
        backdropLayer.addChild(particles)
    }

    private func addUnderwaterBottles(to layer: SKNode) {
        let bottleWidth = min(size.width * 0.20, 78)
        let bottleHeight = bottleWidth * 2.10
        // The chapter's own glassware leads, with three others behind it.
        let others = GameMode.allCases.filter { $0 != selectedMode }.map(\.silhouette)
        let silhouettes: [Silhouette] = [selectedMode.silhouette] + others.prefix(3)

        let fills: [[SodaColor]] = {
            switch selectedMode {
            case .classic:  return [[.blueRaspberry, .mint], [.lemon, .blueRaspberry], [.mint, .blueRaspberry], [.blueRaspberry, .lemon]]
            case .pitcher:  return [[.lime, .mint], [.lemon, .lime], [.mint, .lime], [.lime, .lemon]]
            case .goblet:   return [[.cherry, .orange], [.orange, .cherry], [.cherry, .lemon], [.orange, .cherry]]
            case .flask:    return [[.orange, .lemon], [.lemon, .orange], [.orange, .lime], [.lemon, .orange]]
            case .beaker:   return [[.lemon, .lime], [.lime, .lemon], [.lemon, .mint], [.lime, .lemon]]
            case .testTube: return [[.grape, .blueberry], [.blueberry, .grape], [.grape, .bubblegum], [.blueberry, .grape]]
            case .jug:      return [[.orange, .cola], [.cola, .orange], [.orange, .cream], [.cola, .orange]]
            case .decanter: return [[.bubblegum, .cherry], [.cherry, .bubblegum], [.bubblegum, .grape], [.cherry, .bubblegum]]
            }
        }()
        let placements: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0.10, 0.21, -0.18, 0.22),
            (0.83, 0.20, 0.17, -0.16),
            (0.08, 0.70, -0.12, -0.10),
            (0.86, 0.73, 0.14, 0.13)
        ]

        for index in silhouettes.indices {
            let bottle = BottleNode(index: index, capacity: 4, width: bottleWidth, height: bottleHeight,
                                    silhouette: silhouettes[index], allowsCaps: false)
            bottle.setContents(fills[index])
            bottle.alpha = 0.16
            bottle.zPosition = 1
            bottle.position = CGPoint(x: size.width * placements[index].0, y: size.height * placements[index].1)
            bottle.zRotation = placements[index].2
            bottle.setScale(placements[index].3 + 0.78)
            let drift = SKAction.sequence([
                .moveBy(x: 0, y: 14, duration: 2.6 + Double(index) * 0.22),
                .moveBy(x: 0, y: -14, duration: 2.6 + Double(index) * 0.22)
            ])
            bottle.run(.repeatForever(drift))
            layer.addChild(bottle)
        }
    }
}
