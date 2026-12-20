//
//  GameScene.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

final class GameScene: SKScene {

    var session: GameSession!
    /// The level a background build is running for. A second request
    /// supersedes the first, so a fast tap through two levels lands on the
    /// one the player actually asked for last.
    var pendingLevelNumber: Int?
    var bottles: [BottleNode] = []
    var selectedIndex: Int?
    /// Bottles the hint is currently ringing: where to pour from, and where to.
    var hintedIndex: Int?
    var hintedSourceIndex: Int?
    /// Which level to open. Set by the map before the scene is presented.
    var startingLevel: Int?
    /// Which game mode / chapter is currently active.
    var gameMode: GameMode = .classic
    /// Master Recipe Challenge Chapter (1 or 2), if playing in Master Mode.
    var masterChapter: Int?
    /// Master level in chapter (1...60), if playing in Master Mode.
    var masterLevel: Int?
    /// Stable per-run identifier so leaving through overlapping UI routes can
    /// never charge more than one heart for the same attempt.
    private(set) var quitRunID = UUID().uuidString
    /// Set while a pour is playing so taps cannot interleave with it.
    var isAnimating = false
    /// The background solvability check currently running for a stable board.
    /// Keeping this snapshot prevents duplicate searches while the player is
    /// choosing a source and destination.
    var pendingSolvabilityBoard: Board?
    /// Last stable board whose background check has completed.
    var checkedSolvabilityBoard: Board?
    /// A board proved unwinnable by an exhaustive search. `nil` means no such
    /// proof is available; an incomplete search is deliberately not cached as
    /// dead.
    var provenDeadBoard: Board?
    /// Whether the interactive tutorial is currently guiding Level 1.
    var isTutorialActive = false

    let boardLayer = SKNode()
    let hudLayer = SKNode()
    var levelLabel = SKLabelNode()
    var movesLabel = SKLabelNode()
    /// Stands in for the star target while the optimum is still being proved.
    var parSkeleton: SKNode?
    var buttons: [ButtonNode] = []
    var undoButton: ButtonNode!
    var extraButton: ButtonNode!
    /// Buttons on the pause card, hit-tested while it is open.
    var pauseButtons: [ButtonNode] = []
    /// Buttons on the out-of-coins card, hit-tested while it is open.
    var coinCardButtons: [ButtonNode] = []
    /// Keeps the economy observer alive for the scene's lifetime. Rewards can
    /// arrive after a rewarded ad dismisses, when no normal board action would
    /// otherwise redraw the coin counter.
    private var economyUpdateObserver: NSObjectProtocol?

    /// Vertical bounds the board may use, published by `layoutHUD` from the
    /// real HUD and control bar geometry. The board used to guess these with
    /// fixed insets, which let tall boards run under the buttons and let the
    /// hero vessel cover the moves counter.
    var boardTopLimit: CGFloat = 0
    var boardBottomLimit: CGFloat = 0

    let haptics = UIImpactFeedbackGenerator(style: .light)
    let notificationHaptics = UINotificationFeedbackGenerator()

    /// Actions wired to the buttons on the deadlock recovery card.
    var deadlockActions: [(enabled: Bool, action: () -> Void)] = []

    // MARK: - Lifecycle

    override func didMove(to view: SKView) {
        backgroundColor = Theme.backgroundTop
        scaleMode = .resizeFill

        addChild(boardLayer)
        addChild(hudLayer)
        hudLayer.zPosition = 10
        boardLayer.zPosition = 20

        GameAnalytics.shared.screen("game")
        buildBackground()
        buildHUD()
        observeEconomyUpdates()
        if let ch = masterChapter {
            gameMode = (ch == 1) ? .flask : (ch == 2 ? .decanter : .classic)
            loadLevel(masterLevel ?? 1)
        } else {
            loadLevel(startingLevel ?? ProgressStore.shared.lastPlayedLevel(forMode: gameMode))
        }

        haptics.prepare()
    }

    deinit {
        if let economyUpdateObserver {
            NotificationCenter.default.removeObserver(economyUpdateObserver)
        }
    }

    private func observeEconomyUpdates() {
        guard economyUpdateObserver == nil else { return }
        economyUpdateObserver = NotificationCenter.default.addObserver(
            forName: EconomyStore.didUpdateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshHUD()
        }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard session != nil else { return }
        layoutHUD()
        layoutBottles()
    }

    // MARK: - Level setup

    /// Asks for a board and puts it on screen when it arrives.
    ///
    /// The generator runs on `LevelPrefetcher`'s queue, so this returns
    /// immediately and the previous board stays up for the frame or two a
    /// cold build takes rather than the whole app locking up waiting for it.
    func loadLevel(_ number: Int) {
        if let ch = masterChapter {
            gameMode = (ch == 1) ? .flask : (ch == 2 ? .decanter : .classic)
            let lvl = masterLevel ?? number
            pendingLevelNumber = lvl
            showBoardSkeleton(forLevel: lvl)
            LevelPrefetcher.masterLevel(chapter: ch, level: lvl) { [weak self] level in
                guard let self, self.pendingLevelNumber == lvl else { return }
                self.pendingLevelNumber = nil
                self.start(level: level, number: lvl)
                if lvl + 1 <= MasterLevelGenerator.levelsPerChapter {
                    LevelPrefetcher.prefetchMaster(chapter: ch, level: lvl + 1)
                }
                if lvl + 2 <= MasterLevelGenerator.levelsPerChapter {
                    LevelPrefetcher.prefetchMaster(chapter: ch, level: lvl + 2)
                }
            }
            return
        }

        ProgressStore.shared.setLastPlayedLevel(number, forMode: gameMode)
        pendingLevelNumber = number

        var arrivedSynchronously = false
        LevelPrefetcher.level(number: number, mode: gameMode) { [weak self] level in
            guard let self, self.pendingLevelNumber == number else { return }
            arrivedSynchronously = true
            self.pendingLevelNumber = nil
            self.start(level: level, number: number)
            LevelPrefetcher.prefetch(number: number + 1, mode: self.gameMode)
            LevelPrefetcher.prefetch(number: number + 2, mode: self.gameMode)
        }
        if !arrivedSynchronously { showBoardSkeleton(forLevel: number) }
    }

    /// Ghost bottles standing where the real ones are about to be.
    private func showBoardSkeleton(forLevel number: Int) {
        boardLayer.removeAllChildren()
        bottles = []

        if let ch = masterChapter {
            let lvl = masterLevel ?? number
            levelLabel.text = (ch == 3) ? "🗝️ Find The Key · Level \(lvl)" : "Master Ch.\(ch) · Level \(lvl)"
        } else {
            levelLabel.text = "Level \(number)"
        }
        movesLabel.text = ""

        let skeleton = SKNode()
        skeleton.name = "boardSkeleton"
        skeleton.zPosition = 1
        boardLayer.addChild(skeleton)

        let topInset = view?.safeAreaInsets.top ?? 44
        let bottomInset = view?.safeAreaInsets.bottom ?? 34
        let boardTop = boardTopLimit > 0 ? boardTopLimit : size.height - (topInset + 80)
        let boardBottom = boardBottomLimit > 0 ? boardBottomLimit : bottomInset + 88
        let availableH = boardTop - boardBottom

        let usableWidth = size.width - size.width * 0.06 * 2
        let aspectRatio = gameMode.bottleAspect
        let silhouette = gameMode.silhouette

        let perRow = 4
        let rowsCount = 2
        let widthFromCols = usableWidth / (CGFloat(perRow) * 1.35)
        let heightFromRows = availableH / (CGFloat(rowsCount) * 1.28)
        let bottleWidth = min(widthFromCols, heightFromRows / aspectRatio)
        let bottleHeight = bottleWidth * aspectRatio
        let metrics = CGSize(width: bottleWidth, height: bottleHeight)
        let rowSpacing = bottleHeight * 1.28

        let blockHeight = rowSpacing * CGFloat(rowsCount) - (rowSpacing - bottleHeight)
        var y = (boardTop + boardBottom) / 2 + blockHeight / 2 - bottleHeight

        let spacing = bottleWidth * 1.35
        let rowWidth = spacing * CGFloat(perRow) - (spacing - bottleWidth)
        let plankHeight = max(9, bottleHeight * 0.13)
        let plankWidth = min(size.width - 12, rowWidth + bottleWidth * 0.85)

        for row in 0..<rowsCount {
            // Wooden plank
            let plank = SKSpriteNode(texture: ShelfArt.texture(width: plankWidth, height: plankHeight),
                                     size: CGSize(width: plankWidth, height: plankHeight))
            plank.position = CGPoint(x: size.width / 2, y: y - plankHeight / 2 + 1)
            plank.zPosition = 0
            skeleton.addChild(plank)

            var x = size.width / 2 - rowWidth / 2 + bottleWidth / 2
            for column in 0..<perRow {
                // Grounding contact shadow
                let shadow = ShelfArt.contactShadow(width: bottleWidth)
                shadow.position = CGPoint(x: x, y: y + 1)
                shadow.zPosition = 1
                skeleton.addChild(shadow)

                // Crystal ghost bottle node
                let ghost = SKNode()
                ghost.position = CGPoint(x: x, y: y)
                ghost.zPosition = 2

                // Glass body
                let glass = SKSpriteNode(texture: BottleArt.texture(.glass, silhouette: silhouette,
                                                                    width: bottleWidth, height: bottleHeight),
                                         size: metrics)
                glass.anchorPoint = CGPoint(x: 0.5, y: 0)
                glass.alpha = 0.70
                glass.zPosition = 0
                ghost.addChild(glass)

                // Liquid cavity with mystical shimmer
                let liquidCrop = SKCropNode()
                let maskSprite = SKSpriteNode(texture: BottleArt.texture(.mask, silhouette: silhouette,
                                                                        width: bottleWidth, height: bottleHeight),
                                              size: metrics)
                maskSprite.anchorPoint = CGPoint(x: 0.5, y: 0)
                liquidCrop.maskNode = maskSprite
                liquidCrop.zPosition = 1

                let shimmerFill = SKShapeNode(rectOf: CGSize(width: bottleWidth * 1.2, height: bottleHeight * 1.2))
                shimmerFill.position = CGPoint(x: 0, y: bottleHeight * 0.5)
                shimmerFill.fillColor = Theme.surface.withAlphaComponent(0.35)
                shimmerFill.strokeColor = .clear
                liquidCrop.addChild(shimmerFill)
                ghost.addChild(liquidCrop)

                // Glass highlights and reflections
                let overlay = SKSpriteNode(texture: BottleArt.texture(.overlay, silhouette: silhouette,
                                                                     width: bottleWidth, height: bottleHeight),
                                           size: metrics)
                overlay.anchorPoint = CGPoint(x: 0.5, y: 0)
                overlay.alpha = 0.75
                overlay.zPosition = 2
                ghost.addChild(overlay)

                // Organic breathing wave animation across the bottles
                let order = row * perRow + column
                let delay = Double(order) * 0.07
                ghost.alpha = 0.50
                ghost.run(.repeatForever(.sequence([
                    .wait(forDuration: delay),
                    .group([
                        .fadeAlpha(to: 0.90, duration: 0.60),
                        .scale(to: 1.025, duration: 0.60)
                    ]),
                    .group([
                        .fadeAlpha(to: 0.50, duration: 0.60),
                        .scale(to: 1.0, duration: 0.60)
                    ]),
                    .wait(forDuration: max(0, Double(rowsCount * perRow) * 0.07 - delay))
                ])))

                skeleton.addChild(ghost)
                x += spacing
            }
            y -= rowSpacing
        }
    }

    private func start(level: Level, number: Int) {
        quitRunID = UUID().uuidString
        boardLayer.childNode(withName: "boardSkeleton")?.removeFromParent()
        LevelPrefetcher.consume(number: number, mode: gameMode)
        session = GameSession(level: level, mode: gameMode, parResolver: ParIndex.shared)
        GameAnalytics.shared.levelStarted(number: number, mode: gameMode, masterChapter: masterChapter)
        pendingSolvabilityBoard = nil
        checkedSolvabilityBoard = nil
        provenDeadBoard = nil
        session.onParResolved = { [weak self] in self?.refreshHUD() }
        selectedIndex = nil
        isAnimating = false
        lastUpdateTime = 0
        clearHint()
        applyBackdrop(forLevel: number)
        rebuildBottles()
        refreshHUD()
        startProactiveSolvabilityProbe()

        if let ch = masterChapter {
            let isFirstMaster = (masterLevel == 1 || number == 1 || number == 61 || number == 121)
            isTutorialActive = isFirstMaster
            if isFirstMaster { GameAnalytics.shared.tutorialStarted() }
        } else {
            // Levels now begin at full difficulty, so a fixed three-pour
            // tutorial would both contradict the selected challenge and lock
            // the player to a route that does not belong to this generated
            // board.
            isTutorialActive = false
        }

        updateTutorialOverlay()

        // Top the novelty-shape pool up for later levels.
        IconShapeService.shared.start()

        // Build the next level now, so finishing this one opens instantly.
        LevelPrefetcher.prefetch(number: number + 1, mode: gameMode)
    }

    private var lastUpdateTime: TimeInterval = 0
    private var lastTimerSecond: Int = -1

    override func update(_ currentTime: TimeInterval) {
        super.update(currentTime)
        guard let session = session, !session.isSolved, childNode(withName: "pauseOverlay") == nil else {
            lastUpdateTime = currentTime
            return
        }

        if lastUpdateTime > 0 {
            let delta = min(1.0, currentTime - lastUpdateTime)
            session.elapsedTime += delta

            let currentSecond = Int(session.elapsedTime)
            if currentSecond != lastTimerSecond {
                lastTimerSecond = currentSecond
                updateTimerDisplay()
            }
        }
        lastUpdateTime = currentTime
    }
}
