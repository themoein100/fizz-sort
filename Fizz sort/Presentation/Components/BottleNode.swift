//
//  BottleNode.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit

final class BottleNode: SKNode {

    var index: Int
    let bottleWidth: CGFloat
    let bottleHeight: CGFloat
    let capacity: Int
    let silhouette: Silhouette
    var allowsCaps: Bool
    /// A large target bottle can share a chapter's silhouette while keeping
    /// the one-way rules of a hero vessel.
    private let isHeroVessel: Bool

    private let liquidCrop = SKCropNode()
    /// One child per run of same-coloured liquid, bottom first.
    private let runsLayer = SKNode()
    /// The meniscus and foam, kept apart so rebuilding one never disturbs the other.
    private let surfaceLayer = SKNode()

    /// The inside of the glass, for working out where the liquid sits.
    let geometry: LiquidGeometry
    /// How far the bottle is leaning, as far as the liquid is concerned.
    private(set) var lean: CGFloat = 0
    /// Real-time slosh angle for fluid physics simulation (taps, lifts, drops, shakes, inertia).
    private(set) var sloshLean: CGFloat = 0
    /// Units of liquid drawn right now. Fractional while a pour is running.
    private(set) var filledUnits: CGFloat = 0
    /// Area of one unit of liquid.
    let unitArea: CGFloat
    /// Drawn layers, reused across redraws.
    private var liquidLayers: [LiquidLayer] = []
    /// Highlight along the surface of the topmost layer.
    private let gloss = SKShapeNode()
    /// Meniscus and foam rim along the liquid top surface.
    private let meniscusLine = SKShapeNode()
    /// 3D isometric elliptical top liquid disc.
    private let topDisc = SKShapeNode()
    private let topDiscHighlight = SKShapeNode()

    private let overlay: SKSpriteNode
    private var bubbles: SKEmitterNode?
    private(set) var cap: SKSpriteNode?
    /// The buried half of a cork, drawn behind the glass so the lip crosses in
    /// front of it. It moves with the cap but cannot be its child: a child is
    /// always drawn above its parent, and this has to sit under the overlay.
    private var capShank: SKSpriteNode?

    /// What is currently drawn, bottom to top, one entry per unit.
    private(set) var colors: [SodaColor] = []

    private let liquidBottom: CGFloat
    private let unitHeight: CGFloat

    var isComplete: Bool {
        colors.count == capacity && Set(colors).count == 1
    }

    /// Complete and fully revealed. Capping a bottle with hidden slots left
    /// would lock the player out before they know what is in it.
    var isFullyRevealedComplete: Bool {
        isComplete && hiddenMask == 0
    }

    var isCapped: Bool {
        allowsCaps && isFullyRevealedComplete && !silhouette.isVessel
    }

    /// True for the oversized vessels, which are the target of their level.
    var isSpecialVessel: Bool {
        if isHeroVessel { return true }
        if case .vessel = silhouette { return true }
        if case .longTube = silhouette { return true }
        if case .spoutTube = silhouette { return true }
        return false
    }

    /// Frost overlay node covering the bottle when encased in ice
    private let frostOverlay: SKSpriteNode
    private(set) var isFrozen: Bool = false

    /// Nothing pours *out* of a special vessel, capped bottle, or frozen bottle.
    var isSourceLocked: Bool {
        isSpecialVessel || isCapped || isFrozen
    }

    /// A vessel stops accepting once it is full; an ordinary bottle once capped or frozen.
    var isDestinationLocked: Bool {
        if isFrozen { return true }
        if isSpecialVessel { return isComplete || colors.count == capacity }
        return isCapped
    }

    /// A bottle is locked from player interactions if it is capped, frozen, or a completed hero vessel.
    var isLockedFromTaps: Bool {
        isFrozen || (isSourceLocked && isDestinationLocked)
    }

    // MARK: - Construction

    init(index: Int, capacity: Int, width: CGFloat, height: CGFloat,
         silhouette: Silhouette = .bottle, allowsCaps: Bool = true,
         isHeroVessel: Bool = false) {
        self.index = index
        self.capacity = capacity
        self.bottleWidth = width
        self.bottleHeight = height
        self.silhouette = silhouette
        self.allowsCaps = allowsCaps
        self.isHeroVessel = isHeroVessel

        let range = BottleArt.liquidRange(silhouette, width: width, height: height)
        self.liquidBottom = range.bottom
        self.unitHeight = (range.top - range.bottom) / CGFloat(capacity)

        self.geometry = Self.makeGeometry(silhouette: silhouette, width: width, height: height)
        self.unitArea = geometry.capacityArea / CGFloat(capacity)

        let glass = SKSpriteNode(texture: BottleArt.texture(.glass, silhouette: silhouette,
                                                            width: width, height: height),
                                 size: CGSize(width: width, height: height))
        glass.anchorPoint = CGPoint(x: 0.5, y: 0)

        overlay = SKSpriteNode(texture: BottleArt.texture(.overlay, silhouette: silhouette,
                                                          width: width, height: height),
                               size: CGSize(width: width, height: height))
        overlay.anchorPoint = CGPoint(x: 0.5, y: 0)

        frostOverlay = SKSpriteNode(texture: BottleArt.texture(.frost, silhouette: silhouette,
                                                              width: width, height: height),
                                    size: CGSize(width: width, height: height))
        frostOverlay.anchorPoint = CGPoint(x: 0.5, y: 0)
        frostOverlay.zPosition = 3
        frostOverlay.isHidden = true

        super.init()

        let maskSprite = SKSpriteNode(texture: BottleArt.texture(.mask, silhouette: silhouette,
                                                                 width: width, height: height),
                                      size: CGSize(width: width, height: height))
        maskSprite.anchorPoint = CGPoint(x: 0.5, y: 0)
        liquidCrop.maskNode = maskSprite
        gloss.strokeColor = .clear
        gloss.fillColor = SKColor(white: 1, alpha: 0.20)
        gloss.zPosition = 1
        runsLayer.addChild(gloss)

        meniscusLine.strokeColor = .clear
        meniscusLine.lineWidth = 2.0
        meniscusLine.lineCap = .round
        meniscusLine.zPosition = 2
        surfaceLayer.addChild(meniscusLine)

        topDisc.strokeColor = .clear
        topDisc.zPosition = 3
        topDiscHighlight.strokeColor = .clear
        topDiscHighlight.zPosition = 4
        topDisc.addChild(topDiscHighlight)
        surfaceLayer.addChild(topDisc)

        liquidCrop.addChild(runsLayer)
        liquidCrop.addChild(surfaceLayer)

        // Stated rather than implied: a cork's shank goes in between the
        // liquid and the glass drawn over it.
        overlay.zPosition = 1
        addChild(glass)
        addChild(liquidCrop)
        addChild(overlay)
        addChild(frostOverlay)
    }

    required init?(coder: NSCoder) {
        fatalError("BottleNode is created in code")
    }

    /// The inside of the glass, moved into the node's own space.
    ///
    /// The art is authored with x running 0...width — that is what the textures
    /// want — while the node draws about its own centre. Without the shift the
    /// liquid sits half a bottle to the right of the glass holding it.
    private static func makeGeometry(silhouette: Silhouette,
                                     width: CGFloat, height: CGFloat) -> LiquidGeometry {
        var centring = CGAffineTransform(translationX: -width / 2, y: 0)
        let interior = BottleArt.liquidMaskPath(silhouette, width: width, height: height)
        let centred = interior.copy(using: &centring) ?? interior
        let rim = BottleArt.mouthRim(silhouette, width: width, height: height)?
            .map { $0.applying(centring) }
        let fillTop = BottleArt.liquidRange(silhouette, width: width, height: height).top
        return LiquidGeometry(interior: centred, fillTop: fillTop, rimOverride: rim)
    }

    // MARK: - Contents

    /// One bit per slot, bit 0 the bottom: set means the player has not seen
    /// that unit yet and it draws as "?".
    private var hiddenMask: UInt8 = 0

    /// Redraws the liquid immediately. Used when a level loads and on undo,
    /// anywhere the contents change without a pour to animate.
    func setContents(_ newColors: [SodaColor], hiddenMask: UInt8 = 0, deferCap: Bool = false) {
        let previousMask = self.hiddenMask
        colors = newColors
        self.hiddenMask = hiddenMask
        filledUnits = CGFloat(newColors.count)
        rebuildLiquid(deferCap: deferCap)

        // If new mystery slots were revealed, play the sparkle effect over the
        // deepest slot that just came into view.
        let justRevealed = previousMask & ~hiddenMask
        if justRevealed != 0 {
            playMysteryRevealEffect(atSlot: justRevealed.trailingZeroBitCount)
        }

        // If the bottle just became fully revealed and complete, the cap that
        // rebuildLiquid placed was non-animated. Upgrade it with a drop-in
        // animation so the reveal feels rewarding (unless deferred during a pour).
        if !deferCap && hiddenMask == 0 && previousMask > 0 && isFullyRevealedComplete {
            removeCap()
            refreshCap(animated: true)
        }
    }

    // MARK: - Levelling

    /// Settles the liquid for a bottle standing still at this lean.
    func settleLiquid(lean: CGFloat) {
        setLiquid(lean: lean, filledUnits: CGFloat(colors.count))
    }

    /// The rescue swap: the top drop lifts out, changes, and drops back, so
    /// the player can see exactly what the game altered on their board.
    func playRescueSwapEffect(newColors: [SodaColor], hiddenMask: UInt8) {
        let ring = SKShapeNode(circleOfRadius: bottleWidth * 0.62)
        ring.position = CGPoint(x: 0, y: bottleHeight * 0.5)
        ring.strokeColor = SKColor(red: 1.0, green: 0.86, blue: 0.35, alpha: 0.9)
        ring.lineWidth = 3
        ring.fillColor = .clear
        ring.zPosition = 9
        addChild(ring)
        ring.run(.sequence([
            .group([.scale(to: 1.7, duration: 0.42), .fadeOut(withDuration: 0.42)]),
            .removeFromParent()
        ]))

        let sparkle = SKEmitterNode()
        sparkle.particleTexture = BottleArt.discTexture()
        sparkle.numParticlesToEmit = 14
        sparkle.particleBirthRate = 220
        sparkle.particleLifetime = 0.45
        sparkle.particleSize = CGSize(width: bottleWidth * 0.11, height: bottleWidth * 0.11)
        sparkle.particleAlpha = 0.95
        sparkle.particleAlphaSpeed = -2.0
        sparkle.particleSpeed = bottleWidth * 1.3
        sparkle.particleSpeedRange = bottleWidth * 0.6
        sparkle.emissionAngleRange = .pi * 2
        sparkle.particleColor = SKColor(red: 1.0, green: 0.88, blue: 0.40, alpha: 1)
        sparkle.particleColorBlendFactor = 1
        sparkle.position = CGPoint(x: 0, y: bottleHeight * 0.62)
        sparkle.zPosition = 10
        addChild(sparkle)
        sparkle.run(.sequence([.wait(forDuration: 0.8), .removeFromParent()]))

        // A quick dip, and the new contents are in place at the bottom of it.
        let dip = SKAction.moveBy(x: 0, y: bottleHeight * 0.07, duration: 0.14)
        dip.timingMode = .easeOut
        let settle = SKAction.moveBy(x: 0, y: -bottleHeight * 0.07, duration: 0.20)
        settle.timingMode = .easeIn

        run(.sequence([
            dip,
            .run { [weak self] in
                self?.setContents(newColors, hiddenMask: hiddenMask)
            },
            settle
        ]))
    }

    /// Triggers a sparkle effect when a hidden mystery slot ('?') is revealed.
    private func playMysteryRevealEffect(atSlot slot: Int) {
        let stars = SKEmitterNode()
        stars.particleTexture = BottleArt.discTexture()
        stars.numParticlesToEmit = 12
        stars.particleBirthRate = 200
        stars.particleLifetime = 0.4
        stars.particleSize = CGSize(width: bottleWidth * 0.08, height: bottleWidth * 0.08)
        stars.particleAlpha = 0.95
        stars.particleAlphaSpeed = -2.0
        stars.particleSpeed = bottleWidth * 1.2
        stars.particleSpeedRange = bottleWidth * 0.5
        stars.emissionAngleRange = .pi * 2
        stars.particleColor = .yellow
        stars.particleColorBlendFactor = 1
        stars.position = CGPoint(x: 0, y: liquidBottom + (CGFloat(max(0, slot)) + 0.5) * unitHeight)
        stars.zPosition = 8
        addChild(stars)
        stars.run(.sequence([.wait(forDuration: 0.6), .removeFromParent()]))
    }

    /// Triggers a magic transformation animation when a deadlock auto-reshuffles liquid colors.
    func playMagicTransformEffect(newColors: [SodaColor], hiddenMask: UInt8) {
        let sparkle = SKEmitterNode()
        sparkle.particleTexture = BottleArt.discTexture()
        sparkle.numParticlesToEmit = 18
        sparkle.particleBirthRate = 250
        sparkle.particleLifetime = 0.5
        sparkle.particleSize = CGSize(width: bottleWidth * 0.12, height: bottleWidth * 0.12)
        sparkle.particleAlpha = 0.95
        sparkle.particleAlphaSpeed = -1.8
        sparkle.particleSpeed = bottleWidth * 1.5
        sparkle.particleSpeedRange = bottleWidth * 0.8
        sparkle.emissionAngleRange = .pi * 2
        sparkle.particleColor = SKColor(red: 0.95, green: 0.80, blue: 0.25, alpha: 1.0)
        sparkle.particleColorBlendFactor = 1.0
        sparkle.position = CGPoint(x: 0, y: bottleHeight * 0.4)
        sparkle.zPosition = 10
        addChild(sparkle)
        sparkle.run(.sequence([.wait(forDuration: 0.7), .removeFromParent()]))

        let scaleUp = SKAction.scale(to: 1.12, duration: 0.22)
        scaleUp.timingMode = .easeOut
        let scaleDown = SKAction.scale(to: 1.0, duration: 0.22)
        scaleDown.timingMode = .easeInEaseOut

        run(.sequence([
            scaleUp,
            .run { [weak self] in
                self?.setContents(newColors, hiddenMask: hiddenMask)
            },
            scaleDown
        ]))
    }

    /// Liquid leaving, with no tilt involved — undo, a rescue swap, anywhere
    /// the contents change without a pour to animate. The level slides to its
    /// new height rather than jumping.
    func drain(to newColors: [SodaColor], hiddenMask: UInt8, duration: TimeInterval) {
        animateVolume(to: CGFloat(newColors.count), duration: duration, timing: .easeIn)
        run(.sequence([
            .wait(forDuration: duration),
            .run { [weak self] in self?.setContents(newColors, hiddenMask: hiddenMask, deferCap: true) }
        ]), withKey: "liquid")
    }

    /// Liquid arriving. The new contents are set at once and the level rises
    /// into them, so a pour reads as filling up.
    func fill(to newColors: [SodaColor], hiddenMask: UInt8, duration: TimeInterval) {
        let from = CGFloat(colors.count)
        colors = newColors
        self.hiddenMask = hiddenMask
        setLiquid(lean: lean, filledUnits: from)
        animateVolume(to: CGFloat(newColors.count), duration: duration, timing: .easeOut)
    }

    /// Eases the volume to a new level, redrawing every frame.
    func animateVolume(to units: CGFloat, duration: TimeInterval,
                       timing: SKActionTimingMode = .easeInEaseOut) {
        removeAction(forKey: "volume")
        let from = filledUnits
        let change = SKAction.customAction(withDuration: duration) { [weak self] _, elapsed in
            guard let self, duration > 0 else { return }
            let progress = min(1, CGFloat(elapsed) / CGFloat(duration))
            self.setLiquid(lean: self.lean, filledUnits: from + (units - from) * progress)
        }
        change.timingMode = timing
        run(change, withKey: "volume")
    }

    /// Consecutive units of one flavour, bottom to top. Hidden units never
    /// merge, the player hasn't seen them.
    private var runs: [(color: SodaColor, length: Int, hidden: Bool)] {
        var result: [(SodaColor, Int, Bool)] = []
        for (index, color) in colors.enumerated() {
            let hidden = hiddenMask & (UInt8(1) << UInt8(index)) != 0
            if let last = result.last, last.0 == color, !last.2, !hidden {
                result[result.count - 1].1 += 1
            } else {
                result.append((color, 1, hidden))
            }
        }
        return result
    }

    /// Draws the liquid for the tilt and volume it is currently holding.
    ///
    /// Each colour layer is the interior clipped between the two level planes
    /// that bound its share of the volume, so the interfaces stay horizontal
    /// whichever way the glass is turned, and the liquid always sits in the
    /// bottom of it rather than riding along with the walls.
    ///
    /// A pour redraws this every frame, so the nodes are kept and their paths
    /// swapped rather than rebuilt: shape nodes are expensive to make, and
    /// churning a dozen of them per frame is a stutter waiting to happen.
    private func rebuildLiquid(deferCap: Bool = false) {
        var unitsBelow: CGFloat = 0
        var layer = 0
        var dividerCount = 0
        let total = max(0.001, filledUnits)

        for (runIdx, run) in runs.enumerated() {
            guard filledUnits > unitsBelow + 0.001 else { break }
            let unitsAbove = min(filledUnits, unitsBelow + CGFloat(run.length))

            // Scientific stratified hydrodynamic depth attenuation:
            // Free surface experiences full slosh wave; deep submerged layers attenuate exponentially.
            let fractionBelow = unitsBelow / total
            let fractionAbove = unitsAbove / total
            let depthFactorBelow = pow(fractionBelow, 2.5)
            let depthFactorAbove = pow(fractionAbove, 2.5)

            let layerLowerLean = lean + sloshLean * depthFactorBelow
            let layerUpperLean = lean + sloshLean * depthFactorAbove

            let lowerArea = unitsBelow * unitArea
            let upperArea = unitsAbove * unitArea

            let polygon = geometry.slice(lowerArea: lowerArea, lowerLean: layerLowerLean,
                                         upperArea: upperArea, upperLean: layerUpperLean)

            let lowerHeight = geometry.height(forArea: lowerArea, lean: layerLowerLean)
            let upperHeight = geometry.height(forArea: upperArea, lean: layerUpperLean)

            if silhouette.isVessel || polygon.count >= 3 {
                update(layerAt: layer, polygon: polygon, color: run.color, hidden: run.hidden,
                       runLength: run.length, lowerArea: lowerArea, upperArea: upperArea,
                       lowerHeight: lowerHeight, upperHeight: upperHeight,
                       effectiveLean: layerUpperLean,
                       layerLowerLean: layerLowerLean,
                       isBottomLayer: (unitsBelow <= 0.001))
                layer += 1
            }

            unitsBelow = unitsAbove
        }



        // Top surface fluid meniscus: clean, subtle fluid meniscus line across surface
        let topEffectiveLean = lean + sloshLean
        topDisc.isHidden = true
        topDisc.path = nil
        topDiscHighlight.path = nil
        meniscusLine.path = nil

        // Only draw cylindrical 3D oval meniscus for regular round glassware.
        // For novelty vessels (stars, animals, etc.), an elliptical cylinder disc cuts weirdly across arms/ears.
        if !silhouette.isVessel, unitsBelow > 0.001, let topColor = colors.last {
            gloss.path = nil
            let topArea = unitsBelow * unitArea
            let topUpperH = geometry.height(forArea: topArea, lean: topEffectiveLean)
            let topSkinArea = max(0, topArea - unitArea * 0.08)
            let topLowerH = geometry.height(forArea: topSkinArea, lean: topEffectiveLean)
            let skin = geometry.slice(from: topLowerH, to: topUpperH, lean: topEffectiveLean)
            if skin.count >= 3 {
                let topPoints = skin.filter { abs(LiquidGeometry.height($0, lean: topEffectiveLean) - topUpperH) < 2.2 }
                if topPoints.count >= 2 {
                    let sorted = topPoints.sorted { $0.x < $1.x }
                    let pLeft = sorted.first!
                    let pRight = sorted.last!
                    let w = hypot(pRight.x - pLeft.x, pRight.y - pLeft.y)

                    if w > 3.0 {
                        // 3D perspective curved fluid meniscus (elliptical surface seen from above)
                        let midP = CGPoint(x: (pLeft.x + pRight.x) / 2, y: (pLeft.y + pRight.y) / 2)
                        // A visible oval, not a hairline: the exposed surface
                        // is the cue that the bottle holds volume in 3D.
                        let sag = w * 0.19 * max(0.0, 1.0 - abs(topEffectiveLean) * 1.8)
                        let ctrlP = CGPoint(x: midP.x, y: midP.y - sag)

                        let linePath = CGMutablePath()
                        linePath.move(to: pLeft)
                        linePath.addQuadCurve(to: pRight, control: ctrlP)
                        meniscusLine.path = linePath
                        meniscusLine.strokeColor = Theme.foamColor(for: topColor).withAlphaComponent(0.50)
                        meniscusLine.lineWidth = 1.4

                        // 3D liquid top surface oval disc
                        if sag > 1.5 {
                            let discPath = CGMutablePath()
                            discPath.move(to: pLeft)
                            discPath.addQuadCurve(to: pRight, control: CGPoint(x: midP.x, y: midP.y + sag * 0.65))
                            discPath.addQuadCurve(to: pLeft, control: ctrlP)
                            discPath.closeSubpath()
                            topDisc.path = discPath
                            topDisc.fillColor = Theme.foamColor(for: topColor).withAlphaComponent(0.24)
                            topDisc.isHidden = false
                        } else {
                            topDisc.isHidden = true
                        }
                    } else {
                        meniscusLine.path = nil
                        topDisc.isHidden = true
                    }
                } else {
                    meniscusLine.path = nil
                }
            } else {
                meniscusLine.path = nil
            }
        } else {
            gloss.path = nil
            meniscusLine.path = nil
        }

        // Anything left over from a fuller moment is parked, not destroyed.
        for spare in layer..<liquidLayers.count { liquidLayers[spare].isHidden = true }

        if !deferCap { refreshCap(animated: false) }
        updateSubmergedKeyState()
    }

    /// How far the near edge of a liquid surface hangs below the line where it
    /// meets the glass, as a share of how wide that surface is. Every curved
    /// surface in the bottle — the top of the liquid, the disc between two
    /// colours, the highlight drawn along it — uses this one number, or they
    /// curve by different amounts and the illusion falls apart.
    static let surfaceSag: CGFloat = 0.095

    /// One drawn layer: the colour band and the "?" glyphs for slots the player has
    /// not seen.
    private struct LiquidLayer {
        let root: SKNode
        let materialCrop: SKCropNode
        let materialMask: SKShapeNode
        let band: SKSpriteNode
        let gloss: SKShapeNode
        let glyphsContainer: SKNode

        var isHidden: Bool {
            get { root.isHidden }
            nonmutating set { root.isHidden = newValue }
        }
    }



    private static func polygonCentroid(_ polygon: [CGPoint]) -> CGPoint {
        guard polygon.count >= 3 else {
            if let first = polygon.first { return first }
            return .zero
        }
        var signedArea: CGFloat = 0
        var cx: CGFloat = 0
        var cy: CGFloat = 0
        let n = polygon.count
        for i in 0..<n {
            let p0 = polygon[i]
            let p1 = polygon[(i + 1) % n]
            let cross = p0.x * p1.y - p1.x * p0.y
            signedArea += cross
            cx += (p0.x + p1.x) * cross
            cy += (p0.y + p1.y) * cross
        }
        signedArea *= 0.5
        if abs(signedArea) > 0.001 {
            return CGPoint(x: cx / (6.0 * signedArea), y: cy / (6.0 * signedArea))
        }
        let avgX = polygon.reduce(0) { $0 + $1.x } / CGFloat(n)
        let avgY = polygon.reduce(0) { $0 + $1.y } / CGFloat(n)
        return CGPoint(x: avgX, y: avgY)
    }

    private func update(layerAt index: Int, polygon: [CGPoint],
                        color: SodaColor, hidden: Bool, runLength: Int,
                        lowerArea: CGFloat, upperArea: CGFloat,
                        lowerHeight: CGFloat, upperHeight: CGFloat,
                        effectiveLean: CGFloat,
                        layerLowerLean: CGFloat = 0,
                        isBottomLayer: Bool = false) {
        while liquidLayers.count <= index {
            let root = SKNode()
            let materialCrop = SKCropNode()
            let materialMask = SKShapeNode()
            materialMask.fillColor = .white
            materialMask.strokeColor = .clear
            materialCrop.maskNode = materialMask

            let band = SKSpriteNode()
            band.anchorPoint = CGPoint(x: 0.5, y: 0)
            band.position = .zero
            band.size = CGSize(width: bottleWidth, height: bottleHeight)
            materialCrop.addChild(band)
            let gloss = SKShapeNode()
            gloss.strokeColor = .clear
            gloss.zPosition = 1
            let glyphs = SKNode()
            root.addChild(materialCrop)
            root.addChild(gloss)
            root.addChild(glyphs)
            runsLayer.addChild(root)
            liquidLayers.append(LiquidLayer(root: root, materialCrop: materialCrop,
                                            materialMask: materialMask, band: band,
                                            gloss: gloss, glyphsContainer: glyphs))
        }

        let layer = liquidLayers[index]
        layer.isHidden = false
        if silhouette.isVessel {
            // For novelty vessels (stars, animals, fantasy shapes), Sutherland-Hodgman clipping of concave
            // geometries creates self-intersecting loops and hollow gaps in the liquid.
            // Since `runsLayer` is ALREADY masked to the vessel's exact silhouette by `liquidCrop`,
            // a continuous band covering the layer's height range gives 100% solid, hole-free liquid!
            let path = CGMutablePath()
            let halfW = max(bottleWidth, bottleHeight) * 1.5
            let cosLow = cos(layerLowerLean)
            let sinLow = sin(layerLowerLean)
            let cosUp = cos(effectiveLean)
            let sinUp = sin(effectiveLean)

            let lowH = isBottomLayer ? -20.0 : (lowerHeight - 0.8)
            let upH = upperHeight

            let y1 = abs(cosLow) > 0.01 ? (lowH - (-halfW) * sinLow) / cosLow : lowH
            let y2 = abs(cosLow) > 0.01 ? (lowH - (halfW) * sinLow) / cosLow : lowH
            let y3 = abs(cosUp) > 0.01 ? (upH - (halfW) * sinUp) / cosUp : upH
            let y4 = abs(cosUp) > 0.01 ? (upH - (-halfW) * sinUp) / cosUp : upH

            path.move(to: CGPoint(x: -halfW, y: y1))
            path.addLine(to: CGPoint(x: halfW, y: y2))
            path.addLine(to: CGPoint(x: halfW, y: y3))
            path.addLine(to: CGPoint(x: -halfW, y: y4))
            path.closeSubpath()
            layer.materialMask.path = path
        } else {
            layer.materialMask.path = Self.path(for: polygon)
        }
        if hidden {
            layer.band.texture = BottleArt.mysteryMaterialTexture(width: bottleWidth,
                                                                  height: bottleHeight)
            layer.band.color = .white
            layer.band.colorBlendFactor = 0.0
        } else {
            layer.band.texture = BottleArt.liquidMaterialTexture(color,
                                                                 width: bottleWidth,
                                                                 height: bottleHeight)
            layer.band.color = .white
            layer.band.colorBlendFactor = 0.0
        }

        layer.gloss.path = nil
        layer.gloss.isHidden = true

        if hidden {
            layer.glyphsContainer.isHidden = false
            layer.glyphsContainer.removeAllChildren()
            let count = max(1, runLength)

            for i in 0..<count {
                let targetPoly: [CGPoint]
                if count == 1 {
                    targetPoly = polygon
                } else {
                    let subLower = lowerArea + (upperArea - lowerArea) * (CGFloat(i) / CGFloat(count))
                    let subUpper = lowerArea + (upperArea - lowerArea) * (CGFloat(i + 1) / CGFloat(count))
                    let sub = geometry.slice(lowerArea: subLower, lowerLean: effectiveLean,
                                             upperArea: subUpper, upperLean: effectiveLean)
                    targetPoly = sub.count >= 3 ? sub : polygon
                }

                let center: CGPoint
                if silhouette.isVessel {
                    center = CGPoint(x: 0, y: (lowerHeight + upperHeight) / 2)
                } else {
                    center = Self.polygonCentroid(targetPoly)
                }

                // Compute dynamic thickness of this fluid polygon so the badge never overflows!
                var minX = targetPoly.first?.x ?? 0
                var maxX = minX
                var minY = targetPoly.first?.y ?? 0
                var maxY = minY
                for pt in targetPoly {
                    minX = min(minX, pt.x)
                    maxX = max(maxX, pt.x)
                    minY = min(minY, pt.y)
                    maxY = max(maxY, pt.y)
                }
                let spanW = max(1.0, maxX - minX)
                let spanH = max(1.0, maxY - minY)
                let maxSpan = max(spanW, spanH)
                let polyArea = abs(LiquidGeometry.area(of: targetPoly))
                let avgThickness = maxSpan > 2.0 ? (polyArea / maxSpan) : min(spanW, spanH)
                let fluidThickness = min(avgThickness, min(spanW, spanH))

                // Compact, dynamic sizing: scales gracefully with fluid layer thickness
                let maxAllowedRadius = fluidThickness * 0.36
                let badgeRadius = max(4.5, min(9.5, maxAllowedRadius))
                let fontSize = max(7.0, badgeRadius * 1.35)

                // Minimal, sleek frosted circular badge
                let badge = SKShapeNode(circleOfRadius: badgeRadius)
                badge.fillColor = SKColor(white: 1.0, alpha: 0.18)
                badge.strokeColor = SKColor(white: 1.0, alpha: 0.45)
                badge.lineWidth = 1.0
                badge.position = center
                badge.zPosition = 1
                badge.zRotation = -self.zRotation

                // High-contrast drop shadow locked inside badge
                let shadowQ = SKLabelNode(fontNamed: Theme.Font.bold)
                shadowQ.text = "?"
                shadowQ.fontSize = fontSize
                shadowQ.fontColor = SKColor(red: 0.04, green: 0.06, blue: 0.09, alpha: 0.80)
                shadowQ.verticalAlignmentMode = .center
                shadowQ.horizontalAlignmentMode = .center
                shadowQ.position = CGPoint(x: 0, y: -0.6)
                shadowQ.zPosition = 2
                badge.addChild(shadowQ)

                // Crisp, bold, pure white question mark locked to center of badge
                let q = SKLabelNode(fontNamed: Theme.Font.bold)
                q.text = "?"
                q.fontSize = fontSize
                q.fontColor = .white
                q.verticalAlignmentMode = .center
                q.horizontalAlignmentMode = .center
                q.position = .zero
                q.zPosition = 3
                badge.addChild(q)

                layer.glyphsContainer.addChild(badge)
            }
        } else {
            layer.glyphsContainer.isHidden = true
            layer.glyphsContainer.removeAllChildren()
        }
    }

    /// Calculates the scene position of the liquid surface inside this bottle for a given volume.
    /// Uses the exact same geometry solver as `rebuildLiquid` so the stream landing point
    /// matches the drawn liquid surface pixel-perfectly.
    func surfaceLandingPoint(for units: CGFloat) -> CGPoint {
        let cap = max(1, CGFloat(capacity))
        let clamped = max(0, min(cap, units))
        let area = clamped * unitArea

        // Use the same height solver that rebuildLiquid uses so the result
        // sits exactly on the drawn liquid surface, not on a linear approximation.
        let lean = self.restingRotation
        let surfaceH = geometry.height(forArea: area, lean: lean)

        // `geometry` was built with a -width/2 x-shift so its origin is at the
        // centre of the bottle base. The surface centre is at (0, surfaceH) in
        // geometry space. Transform to scene coordinates with the resting lean.
        return CGPoint(x: restingPosition.x - sin(lean) * surfaceH,
                       y: restingPosition.y + cos(lean) * surfaceH)
    }

    /// Sets the tilt and how full the bottle is, then redraws.
    func setLiquid(lean: CGFloat, filledUnits: CGFloat) {
        self.lean = lean
        self.filledUnits = max(0, min(CGFloat(capacity), filledUnits))
        rebuildLiquid(deferCap: true)
    }

    /// The lean at which liquid of the current volume reaches the lip and
    /// starts to run out. `direction` is which way the bottle is being tipped.
    func spillLean(direction: CGFloat, limit: CGFloat) -> CGFloat {
        geometry.spillLean(forArea: filledUnits * unitArea, direction: direction, limit: limit)
    }

    /// Where the spilling edge of the mouth is, in the bottle's own space, at
    /// the given lean. The scene keeps this point over the destination.
    func lipOffset(lean: CGFloat) -> CGPoint {
        geometry.rim.min { LiquidGeometry.height($0, lean: lean) < LiquidGeometry.height($1, lean: lean) }
            ?? CGPoint(x: 0, y: bottleHeight)
    }

    private static func path(for polygon: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: polygon)
        path.closeSubpath()
        return path
    }

    /// The same slice with a rounded bottom: liquid sitting in a cylinder is
    /// bounded below by a disc, and a disc seen from a little above the shelf
    /// is an ellipse whose near half hangs below the line where the colours
    /// meet. Squaring it off is what made a stack of colours read as painted
    /// stripes rather than as liquid on liquid.
    private static func path(for polygon: [CGPoint], bellyingBelow edge: (CGPoint, CGPoint),
                             by sag: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: polygon)
        path.closeSubpath()

        let (left, right) = edge
        let mid = CGPoint(x: (left.x + right.x) / 2, y: (left.y + right.y) / 2)
        path.move(to: left)
        path.addQuadCurve(to: right, control: CGPoint(x: mid.x, y: mid.y - sag * 2))
        path.closeSubpath()
        return path
    }

    /// The two ends of a slice's bottom edge, in the bottle's own space.
    private static func bottomEdge(of polygon: [CGPoint], at height: CGFloat,
                                   lean: CGFloat) -> (CGPoint, CGPoint)? {
        let onEdge = polygon.filter { abs(LiquidGeometry.height($0, lean: lean) - height) < 2.2 }
        guard onEdge.count >= 2 else { return nil }
        let sorted = onEdge.sorted { $0.x < $1.x }
        return (sorted.first!, sorted.last!)
    }


    private var fizzLevel: Int = 0

    func setFizz(_ level: Int, animated: Bool = true) {
        fizzLevel = level
        updateBubbles()
    }

    private func updateBubbles() {
        bubbles?.removeFromParent()
        bubbles = nil
        guard fizzLevel > 0, let top = colors.last else { return }

        let emitter = SKEmitterNode()
        emitter.particleTexture = BottleArt.bubbleTexture()
        emitter.particleBirthRate = CGFloat(fizzLevel) * 7
        emitter.particleLifetime = 1.1
        emitter.particleSize = CGSize(width: bottleWidth * 0.10, height: bottleWidth * 0.10)
        emitter.particleScaleRange = 0.6
        emitter.particleAlpha = 0.55
        emitter.particleAlphaSpeed = -0.5
        emitter.particleSpeed = unitHeight * 1.4
        emitter.particleSpeedRange = unitHeight * 0.6
        emitter.emissionAngle = .pi / 2
        emitter.emissionAngleRange = 0.35
        emitter.particleColor = Theme.foamColor(for: top)
        emitter.particleColorBlendFactor = 1
        emitter.particlePositionRange = CGVector(dx: bottleWidth * 0.5, dy: 0)
        emitter.position = CGPoint(x: 0, y: liquidBottom + unitHeight * 0.2)
        // Bubbles belong to the liquid, so they get cropped by the glass too.
        liquidCrop.addChild(emitter)
        bubbles = emitter
    }

    // MARK: - Cap

    /// Y position of the cap: the rim it closes over. Eleven identical cases
    /// used to spell out the same fraction of the height, which was only ever
    /// right for the shapes whose opening happened to be at the very top.
    private var capPositionY: CGFloat {
        guard let mouth = BottleArt.mouthSpec(silhouette,
                                              width: bottleWidth, height: bottleHeight) else {
            return bottleHeight * 0.985
        }
        return mouth.rimY
    }

    /// Width of the cap. Measured from the mouth each silhouette actually
    /// wears, so a stopper can never be wider or narrower than the rim it is
    /// supposed to close.
    private var capWidth: CGFloat {
        guard let mouth = BottleArt.mouthSpec(silhouette,
                                              width: bottleWidth, height: bottleHeight) else {
            return bottleWidth * 0.62      // the spouted tube has no top opening
        }
        // Enough overhang past the rim to read as a lid rather than a plug
        // dropped into the hole. Collared mouths need less: their glass already
        // flares out under the cap.
        // A cork goes into the mouth, so it is exactly as wide as the lip and
        // never overhangs it.
        if usesCork { return mouth.collarHalf * 2 }
        let overhang: CGFloat = mouth.isCollared ? 1.28 : 1.05
        return mouth.collarHalf * 2 * overhang
    }

    /// Height of the cap sprite. Each style has its own natural aspect ratio.
    /// Narrow-necked glassware is closed with a cork pushed into the neck,
    /// which is built and seated differently from a lid dropped onto a rim.
    /// The mouth itself decides: every two-piece head takes the cork.
    private var usesCork: Bool {
        BottleArt.mouthSpec(silhouette, width: bottleWidth, height: bottleHeight)?
            .isTwoPiece ?? false
    }

    private var capHeight: CGFloat {
        if usesCork { return capWidth * BottleArt.corkAspect }
        switch silhouette {
        case .bottle:   return capWidth * BottleArt.corkAspect  // driven cork
        case .pitcher:  return capWidth * 0.48   // ceramic lid with knob
        case .goblet:   return capWidth * 0.50
        case .flask:    return capWidth * 0.68   // crystal gem stopper
        case .beaker:   return capWidth * 0.44
        case .testTube: return capWidth * 0.56   // champagne cork
        case .jug:      return capWidth * 0.50   // knobbed ceramic lid
        case .decanter: return capWidth * 0.70   // crystal stopper
        case .longTube: return capWidth * 0.52   // crown cap
        case .spoutTube: return capWidth * 0.52  // crown cap
        case .vessel:   return capWidth * 0.52
        }
    }

    // MARK: - Seal timing

    /// How long a ribbon of sparks takes to climb the bottle.
    static let spiralDuration: TimeInterval = 0.48
    /// How far the last spark of a ribbon trails the first.
    static let spiralStagger: TimeInterval = 0.10

    /// The push that drives the cork home, and the drift and pause before it.
    static let corkPlunge: TimeInterval = 0.08
    static let corkHold: TimeInterval = 0.04
    /// Chosen so the cork is driven in exactly as the ribbons top out: the
    /// drift takes up whatever time is left once the pause and the push are
    /// accounted for. Retiming the sparks retimes the cork with them.
    static var corkApproach: TimeInterval {
        max(0.12, spiralDuration - corkHold - corkPlunge)
    }

    /// The whole seal, from the first spark to the cork settling.
    static var sealDuration: TimeInterval {
        max(spiralDuration + spiralStagger,
            corkApproach + corkHold + corkPlunge + 0.16)
    }

    /// When the seal currently playing on this bottle will be over, on the
    /// same clock as `CACurrentMediaTime()`. Zero when none is playing.
    ///
    /// The level's win card reads this. Finishing the last bottle and being
    /// told you have won are two different moments, and cutting the second one
    /// over the top of the first threw away the animation the player just
    /// earned.
    private(set) var sealEndsAt: TimeInterval = 0

    /// Stopper per silhouette, so a finished bottle reads as done and says
    /// which chapter it came from.
    func refreshCap(animated: Bool = true) {
        let shouldHaveCap = allowsCaps && isFullyRevealedComplete && !silhouette.isVessel
        if !shouldHaveCap {
            removeCap()
            return
        }
        guard cap == nil, let color = colors.last else { return }

        let cw = capWidth
        let ch = capHeight
        let posY = capPositionY
        // A lid rests on the rim; a cork is seated at it, with its own texture
        // saying how much of it stands above the glass.
        let seatedY = usesCork ? posY : posY - ch * 0.08

        let sprite: SKSpriteNode
        if usesCork {
            // The cork is cut at the line where the glass grips it: the shank
            // below goes behind the bottle's own glass, the head above stands
            // in front of it. Drawn whole in one sprite it would either float
            // on top of the lip or vanish behind the far rim.
            let whole = BottleArt.corkStopperTexture(width: cw)
            let split = BottleArt.corkRimFraction

            let shank = SKSpriteNode(
                texture: SKTexture(rect: CGRect(x: 0, y: 0, width: 1, height: split), in: whole),
                size: CGSize(width: cw, height: ch * split))
            shank.anchorPoint = CGPoint(x: 0.5, y: 1)
            shank.position    = CGPoint(x: 0, y: posY)
            shank.zPosition   = 0.5
            addChild(shank)
            capShank = shank

            sprite = SKSpriteNode(
                texture: SKTexture(rect: CGRect(x: 0, y: split, width: 1, height: 1 - split),
                                   in: whole),
                size: CGSize(width: cw, height: ch * (1 - split)))
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.position    = CGPoint(x: 0, y: posY)
        } else {
            sprite = SKSpriteNode(
                texture: BottleArt.capTexture(silhouette, width: cw, color: Theme.color(for: color)),
                size: CGSize(width: cw, height: ch))
            // Anchor at bottom centre with slight rim overlap so it seats snugly onto the glass mouth
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0.12)
            sprite.position    = CGPoint(x: 0, y: seatedY)
        }
        sprite.zPosition = 3
        addChild(sprite)
        cap = sprite

        guard animated else { return }

        let restY = sprite.position.y
        let sealColor = Theme.color(for: color)
        sealEndsAt = CACurrentMediaTime() + Self.sealDuration

        // The swirl starts first and the cork falls into it, which is the order
        // the moment reads in: the bottle finishes, it celebrates, and then it
        // is closed.
        playSealSpiral(color: sealColor)

        // The shank is the buried half. It has no business being visible until
        // the cork is actually in the neck, and hiding it until then is also
        // what lets the head fall as a single tilted object without the seam
        // between the two halves opening up mid-air.
        capShank?.alpha = 0

        // The cork is choreographed against the sparks rather than dropped
        // independently of them. It drifts down over the bottle while the
        // ribbons climb, waits poised at the mouth, and is driven in on the
        // beat the ribbons reach the top — one sharp push, the way a cork
        // actually goes into a bottle. Two things arriving at the same moment
        // read as one event; two things arriving near each other read as a
        // mistake.
        sprite.position.y = restY + bottleHeight * 0.46
        sprite.zRotation = -0.34
        sprite.setScale(1.24)
        sprite.alpha = 0

        // Poised: just clear of the neck, straightened, at its true size.
        let poisedY = restY + bottleHeight * 0.11

        let approach = SKAction.group([
            .fadeIn(withDuration: 0.08),
            .moveTo(y: poisedY, duration: Self.corkApproach),
            .rotate(toAngle: 0, duration: Self.corkApproach, shortestUnitArc: true),
            .scale(to: 1.0, duration: Self.corkApproach)
        ])
        // Eased at both ends: it settles into the wait rather than stopping
        // dead over the bottle.
        approach.timingMode = .easeInEaseOut

        // A breath of hang time before the push, so the plunge reads as a
        // decision rather than the tail of the drift.
        let hold = SKAction.wait(forDuration: Self.corkHold)

        // The push itself: short, accelerating, and slightly past the seat, as
        // if a thumb drove it home.
        let plunge = SKAction.moveTo(y: restY - bottleHeight * 0.012, duration: Self.corkPlunge)
        plunge.timingMode = .easeIn

        // Cork and glass both give: it squashes on the way in and rebounds.
        let squash = SKAction.sequence([
            .group([.scaleX(to: 1.18, duration: 0.035), .scaleY(to: 0.82, duration: 0.035)]),
            .group([.scaleX(to: 0.96, duration: 0.05), .scaleY(to: 1.05, duration: 0.05),
                    .moveTo(y: restY, duration: 0.05)]),
            .group([.scaleX(to: 1.0, duration: 0.06), .scaleY(to: 1.0, duration: 0.06)])
        ])
        squash.timingMode = .easeOut

        let seat = SKAction.run { [weak self] in
            guard let self else { return }
            self.capShank?.run(.fadeIn(withDuration: 0.07))
            self.playLandingFizz()
            self.playSealBurst(color: sealColor, at: restY)
            AudioService.shared.play(.corkPop)
            UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred(intensity: 0.85)
        }

        sprite.run(.sequence([approach, hold, plunge, seat, squash]))
    }

    /// The colours a seal's ribbons are drawn from.
    private static let sparkPalette: [SodaColor] = [
        .cherry, .orange, .lemon, .mint, .blueRaspberry, .blueberry, .grape
    ]

    /// Two ribbons of sparks that wind up and around the bottle.
    ///
    /// The turn is what makes it read as three-dimensional: on the far half of
    /// each revolution the sparks are drawn behind the glass and shrink, on the
    /// near half they come in front of it and grow. A flat ring of particles
    /// around the outside says nothing about depth; passing behind the object
    /// says all of it.
    ///
    /// The two ribbons are half a turn apart and stay that way for the whole
    /// climb, so one is always on the near side while the other is on the far
    /// side. That is what keeps them from ever running into each other: it is
    /// a property of the geometry rather than a gap that happens to look right
    /// at the speed they are going.
    private func playSealSpiral(color: SKColor) {
        let strands = 2
        let sparksPerStrand = 22
        // The ribbons used to be the colour of the liquid, which meant a brown
        // bottle got a brown celebration. The sparks are confetti, not more of
        // what is in the glass, so they run through the game's own palette —
        // already vivid and already distinct from one another — and only the
        // ring at the mouth keeps the flavour's colour.
        let confetti: [SKColor] = Self.sparkPalette.map { Theme.color(for: $0) }
        let turns: CGFloat = 2.1
        let radius = bottleWidth * 0.60
        let baseY = bottleHeight * 0.06
        let rise = bottleHeight * 1.02
        let duration: TimeInterval = Self.spiralDuration
        let side = bottleWidth * 0.125

        for strand in 0..<strands {
            // Half a turn between the ribbons, then a quarter of that again
            // between the sparks within each ribbon.
            let strandPhase = CGFloat(strand) / CGFloat(strands)

            for index in 0..<sparksPerStrand {
                let along = CGFloat(index) / CGFloat(sparksPerStrand)
                let phase = strandPhase + along * 0.20

                let spark = SKSpriteNode(texture: BottleArt.discTexture(),
                                         size: CGSize(width: side, height: side))
                // Stepped by a number coprime with the palette so neighbours in
                // a ribbon never repeat and the two ribbons stay out of step.
                spark.color = confetti[(strand + index * 3) % confetti.count]
                spark.colorBlendFactor = 1
                spark.blendMode = .add
                spark.alpha = 0
                addChild(spark)

                // Each spark is a little behind the one before it, so a ribbon
                // arrives as a stream rather than a ring that inflates.
                let lead = Double(along) * Self.spiralStagger

                let travel = SKAction.customAction(withDuration: duration) { node, elapsed in
                    let progress = min(1, CGFloat(elapsed) / CGFloat(duration))
                    let angle = (phase + progress * turns) * .pi * 2

                    // Smoothstep on the climb only. A ribbon rising at a
                    // constant rate starts and stops abruptly at the ends of
                    // its run; easing the height while the turn stays even
                    // keeps the spiral regular and takes the corners off.
                    let eased = progress * progress * (3 - 2 * progress)
                    node.position = CGPoint(x: sin(angle) * radius,
                                            y: baseY + eased * rise)

                    // +1 at the near side of the turn, -1 at the far side.
                    let depth = cos(angle)
                    node.zPosition = depth > 0 ? 8 : -0.5
                    node.setScale(0.62 + 0.55 * (depth + 1) / 2)
                    // Held bright through the climb and taken away over the
                    // last third, so the ribbon does not visibly thin out the
                    // whole way up.
                    let fade = progress < 0.66 ? 1 : 1 - (progress - 0.66) / 0.34
                    node.alpha = (0.35 + 0.65 * (depth + 1) / 2) * fade
                }

                spark.run(.sequence([.wait(forDuration: lead), travel, .removeFromParent()]))
            }
        }
    }

    /// The puff at the mouth as the cork seats.
    private func playSealBurst(color: SKColor, at mouthY: CGFloat) {
        let ring = SKShapeNode(circleOfRadius: bottleWidth * 0.30)
        ring.position = CGPoint(x: 0, y: mouthY)
        ring.strokeColor = color.withAlphaComponent(0.9)
        ring.lineWidth = 2.0
        ring.fillColor = .clear
        ring.zPosition = 7
        addChild(ring)
        ring.run(.sequence([
            .group([.scale(to: 2.0, duration: 0.18), .fadeOut(withDuration: 0.18)]),
            .removeFromParent()
        ]))

        let sparks = SKEmitterNode()
        sparks.particleTexture = BottleArt.discTexture()
        sparks.numParticlesToEmit = 12
        sparks.particleBirthRate = 800
        sparks.particleLifetime = 0.22
        sparks.particleSize = CGSize(width: bottleWidth * 0.07, height: bottleWidth * 0.07)
        sparks.particleAlpha = 1.0
        sparks.particleAlphaSpeed = -3.8
        sparks.particleSpeed = bottleWidth * 1.9
        sparks.particleSpeedRange = bottleWidth * 0.8
        sparks.emissionAngle = .pi / 2
        sparks.emissionAngleRange = .pi * 1.1
        sparks.yAcceleration = -bottleHeight * 1.5
        sparks.particleColor = color
        sparks.particleColorBlendFactor = 1
        sparks.particleBlendMode = .add
        sparks.position = CGPoint(x: 0, y: mouthY)
        sparks.zPosition = 7
        addChild(sparks)
        sparks.run(.sequence([.wait(forDuration: 0.35), .removeFromParent()]))
    }

    /// Takes the stopper off, both halves of it.
    private func removeCap() {
        cap?.removeFromParent()
        cap = nil
        capShank?.removeFromParent()
        capShank = nil
    }

    /// Juicy celebration effects when cap seals: golden shockwave ring, sparkle burst, and bottle nod!
    private func playCapClink() {
        guard let cap else { return }

        // 1. Expanding golden shockwave ring
        let ring = SKShapeNode(circleOfRadius: cap.size.width * 0.45)
        ring.position = CGPoint(x: 0, y: cap.position.y + cap.size.height * 0.3)
        ring.strokeColor = Theme.star.withAlphaComponent(0.95)
        ring.lineWidth = 2.0
        ring.fillColor = Theme.star.withAlphaComponent(0.18)
        ring.zPosition = 5
        addChild(ring)
        ring.run(.sequence([
            .group([
                .scale(to: 2.2, duration: 0.28),
                .fadeOut(withDuration: 0.28)
            ]),
            .removeFromParent()
        ]))

        // 2. Burst of sparkling golden particles
        let sparks = SKEmitterNode()
        sparks.particleTexture = BottleArt.discTexture()
        sparks.numParticlesToEmit = 14
        sparks.particleBirthRate = 500
        sparks.particleLifetime = 0.38
        sparks.particleSize = CGSize(width: bottleWidth * 0.065, height: bottleWidth * 0.065)
        sparks.particleAlpha = 1.0
        sparks.particleAlphaSpeed = -2.5
        sparks.particleSpeed = bottleWidth * 1.8
        sparks.particleSpeedRange = bottleWidth * 0.9
        sparks.emissionAngleRange = .pi * 2
        sparks.particleColor = Theme.star
        sparks.particleColorBlendFactor = 0.8
        sparks.position = CGPoint(x: 0, y: cap.position.y + cap.size.height * 0.3)
        sparks.zPosition = 6
        addChild(sparks)
        sparks.run(.sequence([.wait(forDuration: 0.5), .removeFromParent()]))

        // 3. Tactile bottle compression nod
        run(.sequence([
            .scaleY(to: 0.96, duration: 0.05),
            .scaleY(to: 1.02, duration: 0.07),
            .scaleY(to: 1.0, duration: 0.06)
        ]))

        // 4. Haptic feedback
        if ProgressStore.shared.hapticsEnabled {
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred(intensity: 0.9)
        }
    }

    // MARK: - Feedback

    /// The bottle foamed over: spray, shake, flash.
    func playOverflow() {
        let spray = SKEmitterNode()
        spray.particleTexture = BottleArt.bubbleTexture()
        spray.numParticlesToEmit = 26
        spray.particleBirthRate = 240
        spray.particleLifetime = 0.7
        spray.particleSize = CGSize(width: bottleWidth * 0.12, height: bottleWidth * 0.12)
        spray.particleScaleRange = 0.7
        spray.particleAlpha = 0.9
        spray.particleAlphaSpeed = -1.3
        spray.particleSpeed = bottleHeight * 0.9
        spray.particleSpeedRange = bottleHeight * 0.4
        spray.emissionAngle = .pi / 2
        spray.emissionAngleRange = 1.1
        spray.yAcceleration = -bottleHeight * 1.6
        spray.particleColor = colors.last.map { Theme.color(for: $0) } ?? .white
        spray.particleColorBlendFactor = 1
        spray.position = CGPoint(x: 0, y: bottleHeight * 0.95)
        spray.zPosition = 5
        addChild(spray)
        spray.run(.sequence([.wait(forDuration: 1.2), .removeFromParent()]))

        let shake = SKAction.sequence([
            .moveBy(x: bottleWidth * 0.06, y: 0, duration: 0.04),
            .moveBy(x: -bottleWidth * 0.12, y: 0, duration: 0.08),
            .moveBy(x: bottleWidth * 0.06, y: 0, duration: 0.04)
        ])
        run(.repeat(shake, count: 2))
    }

    /// Little celebration when a bottle ends up completely sorted.
    func playCompleted() {
        run(.sequence([
            .scale(to: 1.10, duration: 0.10),
            .scale(to: 0.96, duration: 0.08),
            .scale(to: 1.00, duration: 0.08)
        ]))

        let ring = SKShapeNode(circleOfRadius: bottleWidth * 0.6)
        ring.strokeColor = colors.last.map { Theme.color(for: $0) } ?? Theme.star
        ring.lineWidth = 3
        ring.fillColor = .clear
        ring.position = CGPoint(x: 0, y: bottleHeight * 0.35)
        ring.zPosition = 4
        addChild(ring)
        ring.run(.sequence([
            .group([.scale(to: 2.2, duration: 0.45), .fadeOut(withDuration: 0.45)]),
            .removeFromParent()
        ]))
    }

    /// Highlight only. Never moves the node, so it can't fight the lift or the
    /// pour animation.
    func setHintTarget(_ active: Bool) {
        childNode(withName: "hintRing")?.removeFromParent()
        guard active else { return }

        let ring = SKShapeNode(rect: CGRect(x: -bottleWidth * 0.60, y: -bottleHeight * 0.03,
                                            width: bottleWidth * 1.20, height: bottleHeight * 1.08),
                               cornerRadius: bottleWidth * 0.36)
        ring.name = "hintRing"
        ring.strokeColor = Theme.hint
        ring.lineWidth = 2.5
        ring.fillColor = .clear
        ring.zPosition = 6
        addChild(ring)
        ring.run(.repeatForever(.sequence([.fadeAlpha(to: 0.25, duration: 0.45),
                                           .fadeAlpha(to: 1.0, duration: 0.45)])))
    }

    // MARK: - Fluid Physics & Slosh Dynamics

    private var pourImpactEmitter: SKEmitterNode?

    /// Starts active fizzy hydrodynamic impact aeration when liquid is plunging into this bottle.
    func startPourImpact(color: SodaColor) {
        pourImpactEmitter?.removeFromParent()
        pourImpactEmitter = nil

        let emitter = SKEmitterNode()
        emitter.particleTexture = BottleArt.bubbleTexture()
        emitter.particleBirthRate = 32
        emitter.particleLifetime = 0.36
        emitter.particleLifetimeRange = 0.12
        emitter.particleSize = CGSize(width: bottleWidth * 0.07, height: bottleWidth * 0.07)
        emitter.particleScaleRange = 0.4
        emitter.particleScaleSpeed = -0.3
        emitter.particleAlpha = 0.75
        emitter.particleAlphaSpeed = -1.6
        emitter.particleSpeed = unitHeight * 1.4
        emitter.particleSpeedRange = unitHeight * 0.6
        emitter.emissionAngle = .pi / 2
        emitter.emissionAngleRange = 0.75
        emitter.particleColor = Theme.foamColor(for: color)
        emitter.particleColorBlendFactor = 1.0
        emitter.particlePositionRange = CGVector(dx: bottleWidth * 0.28, dy: 3)

        let surfaceY = surfaceLandingPoint(for: filledUnits).y - position.y
        emitter.position = CGPoint(x: 0, y: max(liquidBottom, surfaceY - 4))
        emitter.zPosition = 3
        liquidCrop.addChild(emitter)
        pourImpactEmitter = emitter
    }

    /// Dynamically tracks the rising liquid surface during pouring.
    func updatePourImpact(units: CGFloat) {
        let surfaceY = surfaceLandingPoint(for: units).y - position.y
        pourImpactEmitter?.position = CGPoint(x: 0, y: max(liquidBottom, surfaceY - 4))
    }

    /// Stops pouring impact and cleanly fades out micro-bubbles.
    func stopPourImpact() {
        pourImpactEmitter?.particleBirthRate = 0
        let old = pourImpactEmitter
        pourImpactEmitter = nil
        old?.run(.sequence([.wait(forDuration: 0.4), .removeFromParent()]))
    }

    /// Plays a visible droplet-impact splash at the current liquid surface:
    /// coloured spray particles burst upward inside the glass walls, plus a
    /// real physical slosh wave that rocks the visible liquid layer.
    func playDropletSplash(color: SodaColor) {
        guard filledUnits > 0 else { return }

        // Find the true surface height in the bottle's own space (geometry is
        // centred: origin at the base centre, x=0 at the middle of the bottle).
        let area = filledUnits * unitArea
        let surfaceH = geometry.height(forArea: area, lean: lean)
        // Clamp so the emitter is always inside the liquid, not above it.
        let emitterY = max(liquidBottom, surfaceH - 2)

        // ── Splash emitter ───────────────────────────────────────────────────
        let emitter = SKEmitterNode()
        emitter.particleTexture = BottleArt.discTexture()
        emitter.numParticlesToEmit = 14
        emitter.particleBirthRate = 400           // burst, not trickle
        emitter.particleLifetime = 0.28
        emitter.particleLifetimeRange = 0.10
        emitter.particleSize = CGSize(width: bottleWidth * 0.11, height: bottleWidth * 0.11)
        emitter.particleScaleRange = 0.55
        emitter.particleScaleSpeed = -2.8          // shrink quickly as they fly
        emitter.particleAlpha = 0.90
        emitter.particleAlphaSpeed = -3.0
        emitter.particleSpeed = unitHeight * 2.4   // energetic upward jet
        emitter.particleSpeedRange = unitHeight * 1.0
        emitter.emissionAngle = .pi / 2            // straight up
        emitter.emissionAngleRange = .pi * 0.55    // 99° spread — fan of spray
        emitter.particleColor = Theme.color(for: color)
        emitter.particleColorBlendFactor = 1.0
        emitter.particlePositionRange = CGVector(dx: bottleWidth * 0.22, dy: 2)
        emitter.position = CGPoint(x: 0, y: emitterY)
        emitter.zPosition = 5
        // Adding to liquidCrop makes the glass walls clip the spray naturally.
        liquidCrop.addChild(emitter)
        emitter.run(.sequence([.wait(forDuration: 0.35), .removeFromParent()]))

        // ── Foam ring on the surface (a white outline ellipse that expands) ──
        // This one lives in the bottle's own SKNode space (not scene space) so
        // it doesn't need any coordinate conversion.
        let foamRing = SKShapeNode(ellipseOf: CGSize(width: bottleWidth * 0.38, height: bottleWidth * 0.13))
        foamRing.position = CGPoint(x: 0, y: emitterY)
        foamRing.strokeColor = Theme.foamColor(for: color).withAlphaComponent(0.9)
        foamRing.lineWidth = 1.5
        foamRing.fillColor = .clear
        foamRing.zPosition = 6
        liquidCrop.addChild(foamRing)
        foamRing.run(.sequence([
            .group([
                .scale(to: 1.9, duration: 0.22),
                .fadeOut(withDuration: 0.22)
            ]),
            .removeFromParent()
        ]))

        // ── Slosh wave ───────────────────────────────────────────────────────
        triggerSlosh(amplitude: 0.085, frequency: 16.0, damping: 7.0, duration: 0.38)
    }

    /// Directly sets the real-time slosh angle for continuous hydrodynamic pouring impact.
    func setSlosh(_ value: CGFloat) {
        self.sloshLean = value
        self.rebuildLiquid(deferCap: true)
    }

    /// Triggers a physically accurate, viscous-damped micro-ripple across the free liquid surface.
    func triggerSlosh(amplitude: CGFloat = 0.08, frequency: CGFloat = 14.5, damping: CGFloat = 6.0, duration: TimeInterval = 0.55) {
        guard !colors.isEmpty, filledUnits > 0 else { return }
        // Always zero-out the lean before removing the old action so the
        // liquid never gets stuck at whatever mid-wave angle it was at.
        sloshLean = 0
        removeAction(forKey: "slosh")
        let sloshAction = SKAction.customAction(withDuration: duration) { [weak self] _, elapsed in
            guard let self, duration > 0 else { return }
            let t = CGFloat(elapsed)
            let envelope = exp(-damping * t)
            self.sloshLean = amplitude * envelope * sin(frequency * t)
            self.rebuildLiquid(deferCap: true)
        }
        let cleanup = SKAction.run { [weak self] in
            self?.sloshLean = 0
            self?.rebuildLiquid(deferCap: true)
        }
        run(.sequence([sloshAction, cleanup]), withKey: "slosh")
    }

    /// Emits a subtle burst of effervescent micro-bubbles when the bottle is picked up.
    func playSelectionFizz(count: Int = 8) {
        guard let topColor = colors.last, filledUnits > 0 else { return }
        let emitter = SKEmitterNode()
        emitter.particleTexture = BottleArt.bubbleTexture()
        emitter.numParticlesToEmit = count
        emitter.particleBirthRate = 180
        emitter.particleLifetime = 0.48
        emitter.particleSize = CGSize(width: bottleWidth * 0.08, height: bottleWidth * 0.08)
        emitter.particleScaleRange = 0.4
        emitter.particleAlpha = 0.75
        emitter.particleAlphaSpeed = -1.4
        emitter.particleSpeed = unitHeight * 1.8
        emitter.particleSpeedRange = unitHeight * 0.6
        emitter.emissionAngle = .pi / 2
        emitter.emissionAngleRange = 0.5
        emitter.particleColor = Theme.foamColor(for: topColor)
        emitter.particleColorBlendFactor = 1
        emitter.particlePositionRange = CGVector(dx: bottleWidth * 0.35, dy: unitHeight * 0.2)
        emitter.position = CGPoint(x: 0, y: liquidBottom + unitHeight * 0.15)
        emitter.zPosition = 3
        liquidCrop.addChild(emitter)
        emitter.run(.sequence([.wait(forDuration: 0.6), .removeFromParent()]))
    }

    /// Emits subtle micro-bubbles when the bottle softly lands.
    func playLandingFizz() {
        guard let topColor = colors.last, filledUnits > 0 else { return }
        let emitter = SKEmitterNode()
        emitter.particleTexture = BottleArt.bubbleTexture()
        emitter.numParticlesToEmit = 5
        emitter.particleBirthRate = 120
        emitter.particleLifetime = 0.38
        emitter.particleSize = CGSize(width: bottleWidth * 0.065, height: bottleWidth * 0.065)
        emitter.particleScaleRange = 0.3
        emitter.particleAlpha = 0.65
        emitter.particleAlphaSpeed = -1.6
        emitter.particleSpeed = unitHeight * 1.2
        emitter.emissionAngle = .pi / 2
        emitter.emissionAngleRange = 0.6
        emitter.particleColor = Theme.foamColor(for: topColor)
        emitter.particleColorBlendFactor = 1
        emitter.particlePositionRange = CGVector(dx: bottleWidth * 0.25, dy: 0)
        emitter.position = CGPoint(x: 0, y: liquidBottom + unitHeight * 0.1)
        emitter.zPosition = 3
        liquidCrop.addChild(emitter)
        emitter.run(.sequence([.wait(forDuration: 0.5), .removeFromParent()]))
    }

    // MARK: - Selection

    /// Cleanly stops any active floating hover action.
    func dismissSelectionEffects() {
        removeAction(forKey: "hover")
    }

    /// Lifts the bottle smoothly with an elegant, buttery-smooth ease-out and natural floating hover.
    func setSelected(_ selected: Bool, liftHeight: CGFloat) {
        removeAction(forKey: "select")
        removeAction(forKey: "hover")
        removeAction(forKey: "slosh")
        self.sloshLean = 0
        zRotation = restingRotation
        xScale = 1.0
        yScale = 1.0

        if selected {
            dismissSelectionEffects()

            let targetY = restingPosition.y + liftHeight

            // 1. Perfectly vertical, smooth elevation (bottom of the bottle stays 100% steady and locked!)
            let rise = SKAction.moveTo(y: targetY, duration: 0.17)
            rise.timingMode = .easeOut

            // 2. Realistic fluid wave inside: the liquid surface undulates and slowly settles over 1.4s
            let triggerLiquidReaction = SKAction.run { [weak self] in
                guard let self else { return }
                self.triggerSlosh(amplitude: 0.15, frequency: 12.5, damping: 2.2, duration: 1.40)
                self.playSelectionFizz(count: 8)
            }

            // 3. Smooth floating hover once at peak
            let startHover = SKAction.run { [weak self] in
                guard let self else { return }
                let floatUp = SKAction.moveBy(x: 0, y: 2.5, duration: 0.70)
                floatUp.timingMode = .easeInEaseOut
                let floatDown = SKAction.moveBy(x: 0, y: -2.5, duration: 0.70)
                floatDown.timingMode = .easeInEaseOut
                let hoverLoop = SKAction.repeatForever(SKAction.sequence([floatUp, floatDown]))
                self.run(hoverLoop, withKey: "hover")
            }

            run(.sequence([
                .group([rise, triggerLiquidReaction]),
                startHover
            ]), withKey: "select")
        } else {
            dismissSelectionEffects()

            let dur: TimeInterval = 0.14
            let drop = SKAction.moveTo(y: restingPosition.y, duration: dur)
            drop.timingMode = .easeIn

            let finalize = SKAction.run { [weak self] in
                guard let self else { return }
                self.position = self.restingPosition
                self.xScale = 1.0
                self.yScale = 1.0
                self.zRotation = self.restingRotation
                self.sloshLean = 0
                // Subtle landing ripple in the liquid upon meeting the shelf
                self.triggerSlosh(amplitude: -0.06, frequency: 18.0, damping: 7.5, duration: 0.32)
                self.playLandingFizz()
            }

            run(.sequence([drop, finalize]), withKey: "select")
        }
    }

    /// "You cannot pour that there", a short horizontal nudge with violent liquid slosh reaction.
    func playRejected() {
        removeAction(forKey: "reject")
        let home = restingPosition
        let nudge = bottleWidth * 0.09
        let shake = SKAction.sequence([
            .moveBy(x: -nudge, y: 0, duration: 0.045),
            .moveBy(x: nudge * 2, y: 0, duration: 0.075),
            .moveBy(x: -nudge * 1.6, y: 0, duration: 0.065),
            .moveBy(x: nudge * 0.6, y: 0, duration: 0.055),
            .move(to: home, duration: 0.05)
        ])
        let wobble = SKAction.sequence([
            .rotate(toAngle: restingRotation - 0.05, duration: 0.06, shortestUnitArc: true),
            .rotate(toAngle: restingRotation + 0.05, duration: 0.09, shortestUnitArc: true),
            .rotate(toAngle: restingRotation, duration: 0.08, shortestUnitArc: true)
        ])
        run(.group([shake, wobble]), withKey: "reject")

        // Violent lateral slosh impulse matching the shakes
        triggerSlosh(amplitude: 0.22, frequency: 22.0, damping: 4.2, duration: 1.05)
        playSelectionFizz(count: 14)
    }

    /// Where this bottle sits when it is not being carried around. The scene
    /// sets it during layout and the pour animation always returns here.
    var restingPosition: CGPoint = .zero
    /// The angle this bottle sits at when it is not being poured from. Almost
    /// always upright; the slanted vessels on tilted boards are the exception,
    /// and a pour has to put them back at this angle rather than at zero.
    var restingRotation: CGFloat = 0

    /// Called by the scene when the hero vessel status changes on a hero level.
    /// Passing `true` unlocks caps for this bottle (if it is already complete);
    /// passing `false` removes the cap immediately.
    func updateCapPermission(vesselFilled: Bool) {
        allowsCaps = vesselFilled
        if !vesselFilled {
            removeCap()
        } else {
            refreshCap(animated: false)
        }
    }

    // MARK: - Frozen Bottle Mechanic

    /// Sets whether this bottle is encased in ice / frozen.
    func setFrozen(_ frozen: Bool, animated: Bool = false) {
        self.isFrozen = frozen
        frostOverlay.removeAction(forKey: "frostBreath")

        if frozen {
            frostOverlay.isHidden = false
            frostOverlay.alpha = 1.0
            frostOverlay.xScale = 1.0
            frostOverlay.yScale = 1.0
            // Subtle icy shimmer / breathing
            let pulse = SKAction.sequence([
                .fadeAlpha(to: 0.82, duration: 1.1),
                .fadeAlpha(to: 1.0, duration: 1.1)
            ])
            frostOverlay.run(.repeatForever(pulse), withKey: "frostBreath")
        } else {
            if animated {
                shatterIce()
            } else {
                frostOverlay.isHidden = true
                frostOverlay.alpha = 1.0
            }
        }
    }

    /// Play an icy shivering wobble when tapped while frozen.
    func playFrozenShiver() {
        removeAction(forKey: "shiver")
        let nudge = bottleWidth * 0.04
        let shiver = SKAction.sequence([
            .moveBy(x: -nudge, y: 0, duration: 0.035),
            .moveBy(x: nudge * 2, y: 0, duration: 0.05),
            .moveBy(x: -nudge * 1.5, y: 0, duration: 0.04),
            .moveBy(x: nudge * 0.5, y: 0, duration: 0.035),
            .move(to: restingPosition, duration: 0.03)
        ])
        let wobble = SKAction.sequence([
            .rotate(toAngle: restingRotation - 0.035, duration: 0.04, shortestUnitArc: true),
            .rotate(toAngle: restingRotation + 0.035, duration: 0.06, shortestUnitArc: true),
            .rotate(toAngle: restingRotation, duration: 0.04, shortestUnitArc: true)
        ])
        run(.group([shiver, wobble]), withKey: "shiver")
        triggerSlosh(amplitude: 0.08, frequency: 24.0, damping: 6.0, duration: 0.4)
    }

    /// Visually shatters the ice crust into sparkling crystal fragments when unlocked.
    func shatterIce(completion: (() -> Void)? = nil) {
        guard isFrozen || !frostOverlay.isHidden else {
            completion?()
            return
        }
        isFrozen = false
        frostOverlay.removeAction(forKey: "frostBreath")

        // 1. Bright icy cyan flash
        let flash = SKShapeNode(rectOf: CGSize(width: bottleWidth * 1.12, height: bottleHeight * 1.04), cornerRadius: 8)
        flash.fillColor = SKColor(red: 0.82, green: 0.94, blue: 1.0, alpha: 0.75)
        flash.strokeColor = .clear
        flash.position = CGPoint(x: 0, y: bottleHeight * 0.5)
        flash.zPosition = 22
        addChild(flash)
        flash.run(.sequence([
            .fadeOut(withDuration: 0.22),
            .removeFromParent()
        ]))

        // 2. Burst of 14 sparkling translucent ice crystal shards
        let shardCount = 14
        for i in 0..<shardCount {
            let shard = SKShapeNode()
            let shardPath = CGMutablePath()
            let sz = CGFloat.random(in: 4.5...10.0)
            shardPath.move(to: CGPoint(x: -sz * 0.5, y: -sz * 0.3))
            shardPath.addLine(to: CGPoint(x: sz * 0.4, y: -sz * 0.5))
            shardPath.addLine(to: CGPoint(x: sz * 0.5, y: sz * 0.4))
            shardPath.addLine(to: CGPoint(x: -0.2, y: sz * 0.5))
            shardPath.closeSubpath()
            shard.path = shardPath
            shard.fillColor = SKColor(red: 0.85, green: 0.95, blue: 1.0, alpha: 0.88)
            shard.strokeColor = SKColor(white: 1.0, alpha: 0.92)
            shard.lineWidth = 0.8
            let spawnY = CGFloat.random(in: bottleHeight * 0.15...bottleHeight * 0.85)
            let spawnX = CGFloat.random(in: -bottleWidth * 0.35...bottleWidth * 0.35)
            shard.position = CGPoint(x: spawnX, y: spawnY)
            shard.zPosition = 25
            addChild(shard)

            let angle = CGFloat(i) * (.pi * 2.0 / CGFloat(shardCount)) + CGFloat.random(in: -0.25...0.25)
            let dist = CGFloat.random(in: 30...65)
            let target = CGPoint(x: shard.position.x + cos(angle) * dist,
                                 y: shard.position.y + sin(angle) * dist - 18)
            let move = SKAction.move(to: target, duration: 0.42)
            move.timingMode = .easeOut
            let spin = SKAction.rotate(byAngle: CGFloat.random(in: -3.5...3.5), duration: 0.42)
            let fade = SKAction.fadeOut(withDuration: 0.42)
            shard.run(.sequence([
                .group([move, spin, fade]),
                .removeFromParent()
            ]))
        }

        // 3. Shatter and scale-fade the frost overlay
        frostOverlay.run(.sequence([
            .scale(to: 1.08, duration: 0.08),
            .group([
                .fadeOut(withDuration: 0.25),
                .scale(to: 0.92, duration: 0.25)
            ]),
            .run { [weak self] in
                self?.frostOverlay.isHidden = true
                self?.frostOverlay.alpha = 1.0
                self?.frostOverlay.xScale = 1.0
                self?.frostOverlay.yScale = 1.0
                completion?()
            }
        ]))
    }

    // MARK: - Submerged Golden Key Mechanics (Find the Key Chapter)

    private var submergedKeyNode: SKNode?
    private var submergedKeyDepth: Int?
    private var keyTintOverlay: SKSpriteNode?
    private var keyCausticBand: SKShapeNode?
    private var keyBubblesContainer: SKNode?

    /// Displays the submerged golden key at the specified layer slot,
    /// placed inside the fluid medium (behind the front glass overlay) with authentic buoyancy bobbing,
    /// fluid tilt drift, carbonated micro-bubbles, and liquid optical tinting.
    func showSubmergedKey(at depth: Int) {
        submergedKeyDepth = depth
        submergedKeyNode?.removeFromParent()

        let keySize = CGSize(width: min(24, bottleWidth * 0.42), height: min(38, unitHeight * 1.35))
        let key = BottleArt.createGoldenKeyNode(size: keySize)
        let slotY = liquidBottom + (CGFloat(max(0, depth)) + 0.5) * unitHeight
        key.position = CGPoint(x: 0, y: slotY)

        // 1. Placement inside fluid medium:
        // By adding the key to `liquidCrop` at zPosition 1.0 (above base liquid runs at 0, below surface disc at 3),
        // it is clipped naturally by the bottle's inner glass walls, and sits BEHIND `overlay` (zPosition 1 on BottleNode)!
        // This ensures front glass reflections and specular highlights pass realistically over the submerged key.
        key.zPosition = 1.0
        key.alpha = 0.95
        liquidCrop.addChild(key)
        submergedKeyNode = key

        // 2. Liquid Optical Immersion Tint
        // An overlay sprite using the key's texture that refracts the host soda color over the metal
        let tint = SKSpriteNode(texture: BottleArt.goldenKeyTexture(size: keySize), size: keySize)
        tint.name = "key_liquid_tint"
        tint.zPosition = 1.2
        if depth < colors.count {
            tint.color = colors[depth].skColor
            tint.colorBlendFactor = 0.55
            tint.alpha = 0.38
        } else {
            tint.alpha = 0.0
        }
        key.addChild(tint)
        keyTintOverlay = tint

        // 3. Submerged Liquid Caustic Shimmer Ribbon
        let caustic = SKShapeNode(rectOf: CGSize(width: keySize.width * 1.25, height: 2.2), cornerRadius: 1.0)
        caustic.fillColor = SKColor(white: 1.0, alpha: 0.24)
        caustic.strokeColor = .clear
        caustic.zRotation = -.pi * 0.26
        caustic.zPosition = 2.0
        caustic.blendMode = .add
        key.addChild(caustic)
        keyCausticBand = caustic

        let causticMove = SKAction.moveTo(y: keySize.height * 0.45, duration: 2.4)
        causticMove.timingMode = .easeInEaseOut
        let causticSweep = SKAction.repeatForever(SKAction.sequence([
            SKAction.moveTo(y: -keySize.height * 0.45, duration: 0),
            SKAction.fadeIn(withDuration: 0.25),
            causticMove,
            SKAction.fadeOut(withDuration: 0.30),
            SKAction.wait(forDuration: 1.6)
        ]))
        caustic.run(causticSweep)

        // 4. Hydrodynamic Buoyancy & Drift Physics (Organic fluid suspension)
        // Gentle vertical buoyancy oscillation
        let bobUp = SKAction.moveBy(x: 0, y: 1.8, duration: 1.45)
        bobUp.timingMode = .easeInEaseOut
        let bobDown = SKAction.moveBy(x: 0, y: -1.8, duration: 1.45)
        bobDown.timingMode = .easeInEaseOut
        let bob = SKAction.repeatForever(SKAction.sequence([bobUp, bobDown]))

        // Viscous fluid pendulum sway
        let swayRight = SKAction.rotate(byAngle: .pi * 0.014, duration: 1.85)
        swayRight.timingMode = .easeInEaseOut
        let swayLeft = SKAction.rotate(byAngle: -.pi * 0.028, duration: 3.7)
        swayLeft.timingMode = .easeInEaseOut
        let swayBack = SKAction.rotate(byAngle: .pi * 0.014, duration: 1.85)
        swayBack.timingMode = .easeInEaseOut
        let sway = SKAction.repeatForever(SKAction.sequence([swayRight, swayLeft, swayBack]))

        // Lateral micro-current drift
        let driftR = SKAction.moveBy(x: 0.5, y: 0, duration: 1.6)
        driftR.timingMode = .easeInEaseOut
        let driftL = SKAction.moveBy(x: -1.0, y: 0, duration: 3.2)
        driftL.timingMode = .easeInEaseOut
        let driftBack = SKAction.moveBy(x: 0.5, y: 0, duration: 1.6)
        driftBack.timingMode = .easeInEaseOut
        let drift = SKAction.repeatForever(SKAction.sequence([driftR, driftL, driftBack]))

        key.run(bob, withKey: "buoyancyBob")
        key.run(sway, withKey: "buoyancySway")
        key.run(drift, withKey: "buoyancyDrift")

        // 5. Effervescent Fizzy Carbonation Micro-Bubbles
        let bubbles = SKNode()
        bubbles.name = "key_bubbles"
        bubbles.zPosition = 2.5
        key.addChild(bubbles)
        keyBubblesContainer = bubbles

        let bubbleCoords: [(CGFloat, CGFloat, CGFloat)] = [
            (keySize.width * 0.38, -keySize.height * 0.20, 1.4),
            (keySize.width * 0.28, -keySize.height * 0.36, 1.1),
            (-keySize.width * 0.12, keySize.height * 0.05, 1.2),
            (keySize.width * 0.32, -keySize.height * 0.06, 1.5)
        ]
        for (bx, by, br) in bubbleCoords {
            let b = SKShapeNode(circleOfRadius: br)
            b.fillColor = SKColor(white: 1.0, alpha: 0.45)
            b.strokeColor = SKColor(white: 1.0, alpha: 0.75)
            b.lineWidth = 0.5
            b.position = CGPoint(x: bx, y: by)
            bubbles.addChild(b)
            let s1 = SKAction.scale(to: 1.25, duration: 0.85 + Double.random(in: 0...0.3))
            s1.timingMode = .easeInEaseOut
            let s2 = SKAction.scale(to: 0.85, duration: 0.85 + Double.random(in: 0...0.3))
            s2.timingMode = .easeInEaseOut
            let shimmer = SKAction.repeatForever(SKAction.sequence([s1, s2]))
            b.run(shimmer)
        }

        // Periodic fizzy bubble release floating toward the meniscus surface
        let bubbleRelease = SKAction.repeatForever(SKAction.sequence([
            SKAction.wait(forDuration: 2.8, withRange: 0.9),
            SKAction.run { [weak self, weak key] in
                guard let self = self, let key = key,
                      let d = self.submergedKeyDepth, self.colors.count > d else { return }
                self.spawnSubmergedKeyBubble(near: key)
            }
        ]))
        key.run(bubbleRelease, withKey: "bubbleRelease")
    }

    /// Spawns a delicate fizzy micro-bubble that detaches from the submerged key and floats up to the surface.
    private func spawnSubmergedKeyBubble(near key: SKNode) {
        guard let parent = key.parent else { return }
        let startPos = CGPoint(x: key.position.x + CGFloat.random(in: 2...8),
                               y: key.position.y - unitHeight * 0.15)
        let r = CGFloat.random(in: 1.2...1.8)
        let b = SKShapeNode(circleOfRadius: r)
        b.fillColor = SKColor(white: 1.0, alpha: 0.55)
        b.strokeColor = SKColor(white: 1.0, alpha: 0.85)
        b.lineWidth = 0.5
        b.position = startPos
        b.zPosition = 2.8
        parent.addChild(b)

        let targetY = min(liquidBottom + CGFloat(colors.count) * unitHeight - 2,
                          bottleHeight - 12)
        let riseDuration = Double.random(in: 1.2...1.7)
        let rise = SKAction.moveTo(y: targetY, duration: riseDuration)
        rise.timingMode = .easeIn

        let w1 = SKAction.moveBy(x: 2.2, y: 0, duration: riseDuration * 0.25)
        w1.timingMode = .easeInEaseOut
        let w2 = SKAction.moveBy(x: -4.4, y: 0, duration: riseDuration * 0.50)
        w2.timingMode = .easeInEaseOut
        let w3 = SKAction.moveBy(x: 2.2, y: 0, duration: riseDuration * 0.25)
        w3.timingMode = .easeInEaseOut
        let wobble = SKAction.sequence([w1, w2, w3])

        let pop = SKAction.sequence([
            SKAction.group([rise, wobble]),
            SKAction.group([SKAction.scale(to: 1.6, duration: 0.08), SKAction.fadeOut(withDuration: 0.08)]),
            SKAction.removeFromParent()
        ])
        b.run(pop)
    }

    /// Synchronizes the submerged key's fluid tint and effervescence with current liquid contents.
    func updateSubmergedKeyState() {
        guard let key = submergedKeyNode, let depth = submergedKeyDepth else { return }

        let isCoveredByLiquid = colors.count > depth
        if isCoveredByLiquid {
            let soda = colors[depth]
            keyTintOverlay?.color = soda.skColor
            keyTintOverlay?.colorBlendFactor = 0.55
            keyTintOverlay?.run(.fadeAlpha(to: 0.38, duration: 0.25))
            keyCausticBand?.isHidden = false
            keyBubblesContainer?.isHidden = false
        } else {
            // Uncovered by liquid! Exposed to air: pure crisp 24K gold
            keyTintOverlay?.run(.fadeAlpha(to: 0.0, duration: 0.25))
            keyCausticBand?.isHidden = true
            keyBubblesContainer?.isHidden = true
        }

        // Apply hydrodynamic slosh tilt to key
        if abs(sloshLean) > 0.001 {
            let sloshTilt = -sloshLean * 0.28
            key.zRotation = sloshTilt
        }
    }

    /// Plays the dramatic key ascent and lodgement in the bottle mouth when freed.
    func playKeyLodgeInMouthAnimation(completion: @escaping () -> Void) {
        guard let key = submergedKeyNode else {
            completion()
            return
        }

        // Stop fluid buoyancy, drift, and bubble release actions
        key.removeAction(forKey: "buoyancyBob")
        key.removeAction(forKey: "buoyancySway")
        key.removeAction(forKey: "buoyancyDrift")
        key.removeAction(forKey: "bubbleRelease")

        // Hide fluid tint, caustics, and bubbles
        keyTintOverlay?.run(.fadeOut(withDuration: 0.2))
        keyCausticBand?.run(.fadeOut(withDuration: 0.2))
        keyBubblesContainer?.run(.fadeOut(withDuration: 0.2))

        // Reparent cleanly to `self` at high zPosition so it rises out through the bottle mouth
        if key.parent != self {
            let scenePos = key.parent?.convert(key.position, to: self) ?? key.position
            key.removeFromParent()
            key.position = scenePos
            key.zPosition = 12 // In front of bottle and mouth rim
            addChild(key)
        }

        let mouthY = bottleHeight - 6.0
        let riseTime = 0.65
        let moveUp = SKAction.moveTo(y: mouthY, duration: riseTime)
        moveUp.timingMode = .easeOut

        let rotate = SKAction.rotate(toAngle: .pi * 0.14, duration: riseTime * 0.85)
        let scaleUp = SKAction.scale(to: 1.25, duration: riseTime * 0.7)
        let scaleSettle = SKAction.scale(to: 1.05, duration: 0.15)
        let scaleSeq = SKAction.sequence([scaleUp, scaleSettle])

        let burstAction = SKAction.run { [weak self] in
            guard let self = self else { return }
            UIImpactFeedbackGenerator(style: .heavy).fizzImpactOccurred()

            let flash = SKShapeNode(circleOfRadius: self.bottleWidth * 0.45)
            flash.fillColor = SKColor(red: 1.0, green: 0.95, blue: 0.5, alpha: 0.8)
            flash.strokeColor = .clear
            flash.position = CGPoint(x: 0, y: mouthY)
            flash.zPosition = 25
            self.addChild(flash)
            flash.run(.sequence([.fadeOut(withDuration: 0.28), .removeFromParent()]))

            for _ in 0..<12 {
                let spark = SKShapeNode(circleOfRadius: CGFloat.random(in: 2.5...4.5))
                spark.fillColor = SKColor(red: 1.0, green: 0.84, blue: 0.15, alpha: 1.0)
                spark.strokeColor = .white
                spark.lineWidth = 0.8
                spark.position = CGPoint(x: 0, y: mouthY)
                spark.zPosition = 26
                self.addChild(spark)

                let angle = CGFloat.random(in: 0...(.pi * 2))
                let dist = CGFloat.random(in: 20...50)
                let dest = CGPoint(x: cos(angle) * dist, y: mouthY + sin(angle) * dist)
                spark.run(.sequence([
                    .group([
                        .move(to: dest, duration: 0.40),
                        .fadeOut(withDuration: 0.40),
                        .scale(to: 0.2, duration: 0.40)
                    ]),
                    .removeFromParent()
                ]))
            }
        }

        key.run(.sequence([
            .group([moveUp, rotate, scaleSeq]),
            burstAction,
            .wait(forDuration: 0.45),
            .run { completion() }
        ]))
    }
}
