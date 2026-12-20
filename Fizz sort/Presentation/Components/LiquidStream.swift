//
//  LiquidStream.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit

/// Clean, high-performance fluid stream that connects the pouring lip,
/// enters through the destination mouth, and plunges directly into the
/// rising liquid surface inside the destination bottle.
final class LiquidStream: SKNode {

    private let color: SodaColor
    private let streamWidth: CGFloat

    private var lipPoint: CGPoint
    private var mouthPoint: CGPoint
    private var landingPoint: CGPoint

    private var flowRate: CGFloat = 1.0
    private var streamHeadProgress: CGFloat = 0.0
    private var drainProgress: CGFloat = 0.0
    private var wavePhase: CGFloat = 0.0
    private var isTerminating = false

    private let bodyNode = SKShapeNode()
    private let highlightNode = SKShapeNode()

    // MARK: - Initialization

    init(color: SodaColor, from lip: CGPoint, into mouth: CGPoint,
         downTo landing: CGPoint, width: CGFloat) {
        self.color = color
        self.streamWidth = max(7.0, min(13.0, width))
        self.lipPoint = lip
        self.mouthPoint = mouth
        self.landingPoint = landing
        super.init()

        zPosition = 90
        position = .zero

        // Main fluid body: solid, vibrant, crisp anti-aliased geometry
        bodyNode.fillColor = Theme.color(for: color)
        bodyNode.strokeColor = Theme.color(for: color)
        bodyNode.lineWidth = 0.8
        bodyNode.lineCap = .round
        bodyNode.lineJoin = .round
        bodyNode.zPosition = 1
        addChild(bodyNode)

        // Specular highlight: subtle glossy glass sheen along inner curve
        highlightNode.fillColor = .clear
        highlightNode.strokeColor = SKColor.white.withAlphaComponent(0.42)
        highlightNode.lineWidth = 1.2
        highlightNode.lineCap = .round
        highlightNode.zPosition = 2
        addChild(highlightNode)

        // Fast, smooth initial stream emergence (0.09s)
        animateStreamLaunch()

        // Subtle fluid ripple loop (60 FPS fluid simulation)
        run(.repeatForever(.sequence([
            .run { [weak self] in
                guard let self, !self.isTerminating else { return }
                self.wavePhase += 0.28
                self.redraw()
            },
            .wait(forDuration: 1.0 / 60.0)
        ])), withKey: "fluidLoop")

        redraw()
    }

    required init?(coder: NSCoder) {
        fatalError("LiquidStream is created in code")
    }

    // MARK: - Real-Time Update

    /// Dynamically updates the stream endpoints and flow volume during pouring.
    func update(from lip: CGPoint, into mouth: CGPoint, downTo landing: CGPoint, flowRate: CGFloat = 1.0) {
        guard !isTerminating else { return }
        self.lipPoint = lip
        self.mouthPoint = mouth
        self.landingPoint = landing
        self.flowRate = max(0.0, min(1.2, flowRate))

        if self.flowRate < 0.4 {
            self.alpha = max(0.0, self.flowRate / 0.4)
        } else {
            self.alpha = 1.0
        }

        redraw()
    }

    // MARK: - Lifecycle Animations

    private func animateStreamLaunch() {
        streamHeadProgress = 0.0
        let launch = SKAction.customAction(withDuration: 0.09) { [weak self] _, elapsed in
            guard let self else { return }
            let p = min(1.0, CGFloat(elapsed) / 0.09)
            // Ease-in velocity acceleration under gravity
            self.streamHeadProgress = p * (2.0 - p)
            self.redraw()
        }
        let setFull = SKAction.run { [weak self] in
            guard let self else { return }
            self.streamHeadProgress = 1.0
            self.redraw()
        }
        run(.sequence([launch, setFull]), withKey: "launch")
    }

    /// Clean pinch-off: detaches from pouring lip and drains rapidly into the receiving bottle.
    func stop() {
        guard !isTerminating else { return }
        isTerminating = true
        removeAction(forKey: "fluidLoop")
        removeAction(forKey: "launch")

        let drain = SKAction.customAction(withDuration: 0.11) { [weak self] _, elapsed in
            guard let self else { return }
            let p = min(1.0, CGFloat(elapsed) / 0.11)
            self.drainProgress = p
            self.alpha = max(0.0, 1.0 - p * 0.8)
            self.redraw()
        }

        let finish = SKAction.run { [weak self] in
            guard let self else { return }
            self.bodyNode.path = nil
            self.highlightNode.path = nil
        }

        run(.sequence([
            drain,
            finish,
            .removeFromParent()
        ]))
    }

    // MARK: - Hydrodynamic Spline Mesh Generation

    private func redraw() {
        let maxSegments = 32
        let startSegment = Int(CGFloat(maxSegments) * drainProgress)
        let endSegment = max(startSegment + 2, Int(CGFloat(maxSegments) * (isTerminating ? 1.0 : streamHeadProgress)))

        guard endSegment > startSegment + 1 else {
            bodyNode.path = nil
            highlightNode.path = nil
            return
        }

        let dx = mouthPoint.x - lipPoint.x
        let dy = mouthPoint.y - lipPoint.y
        let airDist = hypot(dx, dy)
        let colDist = max(0.0, mouthPoint.y - landingPoint.y)
        let totalDist = airDist + colDist
        let tAir = totalDist > 0.001 ? max(0.2, min(0.85, airDist / totalDist)) : 0.60

        // Control point: aligned with mouthPoint.x to ensure vertical C1 tangent entering mouth
        let ctrl = CGPoint(
            x: mouthPoint.x,
            y: lipPoint.y - max(6.0, airDist * 0.12)
        )

        var centerPoints: [CGPoint] = []
        var normals: [CGPoint] = []
        var widths: [CGFloat] = []

        centerPoints.reserveCapacity(maxSegments + 1)
        normals.reserveCapacity(maxSegments + 1)
        widths.reserveCapacity(maxSegments + 1)

        for i in startSegment...endSegment {
            let u = CGFloat(i) / CGFloat(maxSegments)
            let pt: CGPoint
            let tangent: CGPoint

            if u <= tAir {
                // Segment 1: Parabolic trajectory through air from Lip to Mouth
                let t = u / tAir
                let mt = 1.0 - t

                let x = mt * mt * lipPoint.x + 2.0 * mt * t * ctrl.x + t * t * mouthPoint.x
                let y = mt * mt * lipPoint.y + 2.0 * mt * t * ctrl.y + t * t * mouthPoint.y
                pt = CGPoint(x: x, y: y)

                let tx = 2.0 * mt * (ctrl.x - lipPoint.x) + 2.0 * t * (mouthPoint.x - ctrl.x)
                let ty = 2.0 * mt * (ctrl.y - lipPoint.y) + 2.0 * t * (mouthPoint.y - ctrl.y)
                tangent = CGPoint(x: tx, y: ty)
            } else {
                // Segment 2: Vertical plunging stream column inside glassware down to liquid surface
                let s = (u - tAir) / (1.0 - tAir)
                let x = mouthPoint.x + (landingPoint.x - mouthPoint.x) * s
                let y = mouthPoint.y + (landingPoint.y - mouthPoint.y) * s
                pt = CGPoint(x: x, y: y)
                tangent = CGPoint(x: landingPoint.x - mouthPoint.x, y: landingPoint.y - mouthPoint.y)
            }

            let len = hypot(tangent.x, tangent.y)
            let normal = len > 0.001 ? CGPoint(x: -tangent.y / len, y: tangent.x / len) : CGPoint(x: 1, y: 0)

            // Gravitational necking
            let necking = u <= tAir ? (1.0 - 0.28 * (u / tAir)) : 0.72
            let ripple = sin(u * .pi * 4.0 - wavePhase) * (streamWidth * 0.035)
            let w = max(2.5, (streamWidth * necking + ripple) * flowRate)

            centerPoints.append(pt)
            normals.append(normal)
            widths.append(w)
        }

        guard centerPoints.count >= 2 else { return }

        // Construct 2D ribbon mesh polygon
        var leftBorder: [CGPoint] = []
        var rightBorder: [CGPoint] = []
        var highlightBorder: [CGPoint] = []

        for i in 0..<centerPoints.count {
            let c = centerPoints[i]
            let n = normals[i]
            let halfW = widths[i] * 0.5

            leftBorder.append(CGPoint(x: c.x + n.x * halfW, y: c.y + n.y * halfW))
            rightBorder.append(CGPoint(x: c.x - n.x * halfW, y: c.y - n.y * halfW))

            // Highlight along inner curve
            highlightBorder.append(CGPoint(x: c.x + n.x * (halfW * 0.40), y: c.y + n.y * (halfW * 0.40)))
        }

        // Build continuous fluid body path
        let bodyPath = CGMutablePath()
        bodyPath.move(to: leftBorder[0])
        for p in leftBorder.dropFirst() { bodyPath.addLine(to: p) }
        for p in rightBorder.reversed() { bodyPath.addLine(to: p) }
        bodyPath.closeSubpath()
        bodyNode.path = bodyPath

        // Build specular highlight path
        let hlPath = CGMutablePath()
        hlPath.move(to: highlightBorder[0])
        for p in highlightBorder.dropFirst() { hlPath.addLine(to: p) }
        highlightNode.path = hlPath
    }
}
