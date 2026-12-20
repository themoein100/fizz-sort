//
//  LevelTile.swift
//  Fizz sort
//

import SpriteKit

/// A bottle stage: its yellow fill is the player's three-star result.
///
/// The number rides on a label plate across the glass, the way a bottle carries
/// its own, and the stars sit on the tile underneath it — so the two can never
/// collide and neither is at the mercy of how wide that chapter's glassware
/// happens to be. Sizing the text to the glass instead, which is what this did
/// before, left a test tube's level number too small to read while a beaker's
/// was three times bigger.
final class LevelTile: SKNode {

    let level: Int
    let isLocked: Bool
    private let tileSize: CGFloat
    private let tileHeight: CGFloat

    init(level: Int, size: CGFloat, stars: Int, isLocked: Bool, isNext: Bool,
         gameMode: GameMode = .classic) {
        self.level = level
        self.isLocked = isLocked
        self.tileSize = size
        self.tileHeight = size * 1.02
        super.init()

        // The star row owns a strip along the bottom of the tile; the glass
        // takes what is left and sits centred in it.
        let starStrip = size * 0.19
        let glassArea = tileHeight - starStrip
        let glassCentreY = starStrip / 2

        // The tile is the chapter's own glassware at the chapter's own
        // proportions. Drawing it into a square box squashed every silhouette
        // flat, so the classic bottle on the chapter card arrived in the grid
        // as a wide little flask — the cover and the contents disagreed.
        let aspect = gameMode.bottleAspect
        var height = glassArea * 0.98
        var width = height / aspect
        if width > size * 0.74 {
            width = size * 0.74
            height = width * aspect
        }
        let path = BottleArt.path(gameMode.silhouette, width: width, height: height)
        let glassLayer = SKNode()
        glassLayer.position = CGPoint(x: 0, y: glassCentreY)
        addChild(glassLayer)
        let localOrigin = CGPoint(x: -width / 2, y: -height / 2)

        let shadow = SKShapeNode(path: path)
        shadow.position = CGPoint(x: localOrigin.x + 2, y: localOrigin.y - 3)
        shadow.fillColor = Theme.ink.withAlphaComponent(0.38)
        shadow.strokeColor = .clear
        shadow.zPosition = -1
        glassLayer.addChild(shadow)

        let glass = SKShapeNode(path: path)
        glass.position = localOrigin
        glass.fillColor = isLocked ? Theme.ink.withAlphaComponent(0.62) : Theme.surface.withAlphaComponent(0.94)
        glass.strokeColor = isNext ? Theme.star : Theme.text.withAlphaComponent(isLocked ? 0.32 : 0.82)
        glass.lineWidth = isNext ? 2.6 : 1.8
        glass.zPosition = 0
        glassLayer.addChild(glass)

        if !isLocked, stars > 0 {
            let fillCrop = SKCropNode()
            let mask = SKShapeNode(path: path)
            mask.position = localOrigin
            mask.fillColor = .white
            mask.strokeColor = .clear
            fillCrop.maskNode = mask

            // One equal yellow band for each earned star. Three bands fill
            // the entire bottle; two stars visibly leave the top third empty.
            let bandHeight = height / 3
            for band in 0..<min(3, stars) {
                let liquid = SKShapeNode(rectOf: CGSize(width: width + 10, height: bandHeight), cornerRadius: 0)
                liquid.fillColor = Theme.star
                liquid.strokeColor = .clear
                liquid.position = CGPoint(x: 0, y: -height / 2 + bandHeight * (CGFloat(band) + 0.5))
                fillCrop.addChild(liquid)
            }
            fillCrop.zPosition = 1
            glassLayer.addChild(fillCrop)
        }

        // The widest part of this silhouette is where a real bottle carries its
        // label, so that is where the number goes.
        let profile = Self.profile(of: path, silhouette: gameMode.silhouette,
                                   width: width, height: height)
        // Searched over the whole glass, a carafe puts its widest point on the
        // floor of its base — the number then sat on the tile's bottom edge and
        // crowded the stars — while a beaker's is up on the rim. Both ends are
        // out of bounds; the number belongs on the body.
        let band = Self.widestBand(in: profile, height: height, bandHeight: height * 0.24,
                                   between: height * 0.30, and: height * 0.78)
        let bandY = band.centre - height / 2

        if isLocked {
            let lock = UIArt.sprite(UIArt.lock, side: size * 0.34)
            lock.position = CGPoint(x: 0, y: bandY)
            lock.zPosition = 2
            glassLayer.addChild(lock)
        } else {
            let number = SKLabelNode(fontNamed: Theme.Font.display)
            number.text = String(level)
            number.fontColor = isNext ? Theme.star : UIArt.Ink.cream
            number.verticalAlignmentMode = .center
            number.zPosition = 1
            // Sized against the tile, not the glass: three digits on a narrow
            // tube have to stay as legible as one digit on a wide beaker, so a
            // label on a test tube is wider than the tube. That is how a real
            // one looks too — it wraps past the sides of the glass.
            number.fontSize = min(size * 0.27, size * 0.52 / Self.widthPerPoint(of: level))

            let labelH = number.frame.height + size * 0.09
            let labelW = number.frame.width + size * 0.15
            let label = SKShapeNode(rectOf: CGSize(width: labelW, height: labelH),
                                    cornerRadius: labelH * 0.16)
            label.fillColor = Theme.ink.withAlphaComponent(0.92)
            label.strokeColor = isNext ? Theme.star : UIArt.Ink.cream.withAlphaComponent(0.80)
            label.lineWidth = 1.4
            label.position = CGPoint(x: 0, y: bandY)
            label.zPosition = 2
            label.addChild(number)
            glassLayer.addChild(label)
        }

        if !isLocked {
            // Three fixed slots on the tile itself. Below the glass they are
            // always the same size in every chapter, and there is nothing for
            // the number to run into.
            let starSize = starStrip * 0.86
            let gap = starSize * 0.92
            for slot in 0..<3 {
                let star = SKLabelNode(fontNamed: Theme.Font.display)
                star.text = slot < stars ? "★" : "☆"
                star.fontSize = starSize
                star.fontColor = slot < stars ? Theme.star : Theme.text.withAlphaComponent(0.30)
                star.verticalAlignmentMode = .center
                star.horizontalAlignmentMode = .center
                star.position = CGPoint(x: CGFloat(slot - 1) * gap,
                                        y: -tileHeight / 2 + starStrip / 2)
                star.zPosition = 2
                addChild(star)
            }
        }

        if !isLocked, stars == 3 {
            // The cork sits on the glass at whatever width the neck happens to
            // be there, so it never overhangs a narrow one.
            let capY = height * 0.88
            let capWidth = max(width * 0.22, Self.span(of: profile, height: height, at: capY))
            let cap = SKShapeNode(rectOf: CGSize(width: capWidth + 3, height: 8), cornerRadius: 3)
            cap.fillColor = Theme.star
            cap.strokeColor = Theme.ink.withAlphaComponent(0.55)
            cap.lineWidth = 1
            cap.position = CGPoint(x: 0, y: capY - height / 2)
            cap.zPosition = 3
            glassLayer.addChild(cap)
        }

        if isNext {
            let pulse = SKShapeNode(path: path)
            pulse.position = localOrigin
            pulse.fillColor = .clear
            pulse.strokeColor = Theme.star.withAlphaComponent(0.60)
            pulse.lineWidth = 2.5
            pulse.zPosition = -0.5
            glassLayer.addChild(pulse)
            pulse.run(.repeatForever(.sequence([
                .group([.scale(to: 1.10, duration: 0.8), .fadeAlpha(to: 0.10, duration: 0.8)]),
                .group([.scale(to: 1, duration: 0.01), .fadeAlpha(to: 0.72, duration: 0.01)])
            ])))
        }
    }

    required init?(coder: NSCoder) {
        fatalError("LevelTile is created in code")
    }

    // MARK: - Drawing the number

    /// Width of the rendered digits per point of font size, so the number can
    /// be sized before it is drawn eight times over.
    private static func widthPerPoint(of level: Int) -> CGFloat {
        let probe = SKLabelNode(fontNamed: Theme.Font.display)
        probe.text = String(level)
        probe.fontSize = 40
        return max(0.1, probe.frame.width / 40)
    }

    // MARK: - Measuring the silhouette

    private static let samples = 64

    /// Measured profiles, keyed by the shape and size that produced them.
    ///
    /// Every tile on a page is the same chapter's glassware at the same size,
    /// so the measurement below — four thousand `CGPath.contains` probes —
    /// was being repeated identically for all thirty-six of them each time the
    /// grid was built. It is done once per chapter now.
    private static let profileLock = NSLock()
    nonisolated(unsafe) private static var profileCache: [String: [CGFloat]] = [:]

    private static func profile(of path: CGPath, silhouette: Silhouette,
                                width: CGFloat, height: CGFloat) -> [CGFloat] {
        let key = "\(silhouette.cacheName)|\(Int(width.rounded()))x\(Int(height.rounded()))"
        profileLock.lock()
        let cached = profileCache[key]
        profileLock.unlock()
        if let cached { return cached }

        let measured = measureProfile(of: path, width: width, height: height)
        profileLock.lock()
        profileCache[key] = measured
        profileLock.unlock()
        return measured
    }

    /// Inner width of the glass at every sampled height, in path coordinates.
    private static func measureProfile(of path: CGPath, width: CGFloat, height: CGFloat) -> [CGFloat] {
        (0...samples).map { row -> CGFloat in
            let y = height * CGFloat(row) / CGFloat(samples)
            var left: CGFloat?
            var right: CGFloat = 0
            for column in 0...samples {
                let x = width * CGFloat(column) / CGFloat(samples)
                guard path.contains(CGPoint(x: x, y: y)) else { continue }
                if left == nil { left = x }
                right = x
            }
            guard let left else { return 0 }
            return right - left
        }
    }

    private static func span(of profile: [CGFloat], height: CGFloat, at y: CGFloat) -> CGFloat {
        let row = Int((y / height * CGFloat(samples)).rounded())
        return profile[min(max(0, row), samples)]
    }

    /// The horizontal band of `bandHeight` with the most room in it — the
    /// narrowest point inside a band is what a label there has to fit through,
    /// so that is what is maximised.
    private static func widestBand(in profile: [CGFloat], height: CGFloat, bandHeight: CGFloat,
                                   between floor: CGFloat, and ceiling: CGFloat)
    -> (centre: CGFloat, width: CGFloat) {
        let half = Int((bandHeight / 2 / height * CGFloat(samples)).rounded())
        let lowest = max(half, Int((floor / height * CGFloat(samples)).rounded()))
        let highest = min(samples - half, Int((ceiling / height * CGFloat(samples)).rounded()))
        guard lowest <= highest else { return (height * 0.5, 0) }
        let rows = lowest...highest
        let widths = rows.map { profile[($0 - half)...($0 + half)].min() ?? 0 }
        guard let widest = widths.max(), widest > 0 else { return (height * 0.5, 0) }

        // A straight-sided body ties for pages of rows; sitting the label in
        // the middle of that run beats taking whichever end came first.
        let tied = zip(rows, widths).filter { $0.1 >= widest * 0.99 }.map(\.0)
        let row = tied[tied.count / 2]
        return (height * CGFloat(row) / CGFloat(samples), widest)
    }

    // MARK: - Hit testing

    func contains(localPoint point: CGPoint) -> Bool {
        abs(point.x - position.x) <= tileSize * 0.36 && abs(point.y - position.y) <= tileHeight * 0.44
    }

    func playLocked() {
        run(.sequence([
            .moveBy(x: -tileSize * 0.05, y: 0, duration: 0.05),
            .moveBy(x: tileSize * 0.10, y: 0, duration: 0.10),
            .moveBy(x: -tileSize * 0.05, y: 0, duration: 0.05)
        ]))
    }
}
