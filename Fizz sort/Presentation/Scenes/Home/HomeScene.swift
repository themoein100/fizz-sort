//
//  HomeScene.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

final class HomeScene: SKScene {

    private var notificationSettingsObserver: NSObjectProtocol?

    enum Tab: Int {
        case master   = 0  // 1st tab: Master Recipe Challenge Mode!
        case worlds   = 1
        case play     = 2  // Center tab!
        case stats    = 3
        case settings = 4  // 5th tab: Settings
    }

    var selectedTab: Tab = .play {
        didSet {
            showTab(selectedTab)
            if view != nil { GameAnalytics.shared.screen("home_\(selectedTab)") }
        }
    }

    /// Pages whose contents still match the state they were drawn from.
    var freshTabs: Set<Tab> = []

    var selectedMode: GameMode = .classic {
        didSet {
            let playerLevel = ProgressStore.shared.unlockedLevel(forMode: selectedMode)
            currentWorld = max(1, min(3, (playerLevel - 1) / Self.levelsPerPage + 1))
            if view != nil {
                buildBackground()
            }
        }
    }

    /// True once the player has drilled into a chapter's level grid.
    var isViewingChapterGrid: Bool = false
    var currentChapterIndex: Int = 0

    /// Master Recipe Challenge Navigation
    var isViewingMasterGrid: Bool = false
    var currentMasterChapterIndex: Int = 0
    var masterCarousel: SKNode?
    var masterCarouselStartX: CGFloat = 0
    var masterCarouselCardCenterY: CGFloat = 0
    var masterLevelPageStrip: SKNode?
    var masterLevelPageStripStartX: CGFloat = 0
    var masterLevelPageWidth: CGFloat = 0
    var isDraggingMasterPages: Bool = false

    static let levelsPerPage = 12
    /// Pages of twelve, however many the chapter needs.
    static var totalPages: Int {
        (LevelGenerator.levelsPerChapter + levelsPerPage - 1) / levelsPerPage
    }
    var currentWorld: Int = 1

    let contentLayer = SKNode()
    let tabLayer = SKNode()
    let pageStripContainer = SKNode()
    var pageNodes: [SKNode] = []
    /// Inner carousel for the chapter chooser. It moves independently inside
    /// the Worlds tab while the outer strip continues to handle tab paging.
    var chapterCarousel: SKNode?
    var chapterCarouselStartX: CGFloat = 0
    /// The resting height of a chapter card. Presentation updates raise the
    /// nearest card above this point while the player drags the carousel.
    var chapterCarouselCardCenterY: CGFloat = 0
    /// Page strip for the level grid inside a chapter, dragged the same way.
    var levelPageStrip: SKNode?
    var levelPageStripStartX: CGFloat = 0
    var levelPageWidth: CGFloat = 0
    var tabButtons: [SKShapeNode] = []
    var goldTrimLine: SKShapeNode?
    var activeTabDome: SKNode?
    var activeTabTextLabel: SKLabelNode?

    var touchStartPoint: CGPoint?
    /// Sampled while a horizontal drag is in flight, so releasing it can tell
    /// a flick from a slow shove.
    var dragLastX: CGFloat = 0
    var dragLastTime: TimeInterval = 0
    var dragVelocity: CGFloat = 0
    var stripStartX: CGFloat = 0
    var isDraggingStrip: Bool = false
    /// A horizontal drag inside a chapter grid belongs to its level pages, not the tab pager.
    var isDraggingWorldPages: Bool = false
    var lastActiveTabIdx: Int = -1
    /// Prevents a touch-down and its matching touch-up from opening twice.
    var isOpeningGame = false

    override func didMove(to view: SKView) {
        GameAnalytics.shared.screen("home_\(selectedTab)")
        scaleMode = .resizeFill
        buildBackground()
        addChild(contentLayer)
        addChild(tabLayer)

        contentLayer.addChild(pageStripContainer)
        setupPageStrip()

        let playerLevel = ProgressStore.shared.lastPlayedLevel(forMode: selectedMode)
        currentWorld = max(1, min(Self.totalPages, (playerLevel - 1) / Self.levelsPerPage + 1))

        buildFloatingTabBar()
        refreshTabContent(animated: false)

        GameCenterManager.shared.onAuthStateChanged = { [weak self] _ in
            self?.invalidate(.stats, .settings)
        }

        NotificationCenter.default.addObserver(forName: ProgressStore.didUpdateProgressNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.invalidate(.play, .worlds, .stats, .master)
        }
        NotificationCenter.default.addObserver(forName: EconomyStore.didUpdateNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.invalidate(.stats)
        }

        notificationSettingsObserver = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification,
                                                                               object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                await PushNotificationManager.shared.refreshAuthorizationStatus()
                self?.invalidate(.settings)
            }
        }
    }

    deinit {
        if let notificationSettingsObserver {
            NotificationCenter.default.removeObserver(notificationSettingsObserver)
        }
    }

    // MARK: - Safe Area Layout Helpers

    var safeBottomMargin: CGFloat {
        (view?.safeAreaInsets.bottom ?? 20) + 12
    }

    var tabBarHeight: CGFloat {
        62 + (view?.safeAreaInsets.bottom ?? 20)
    }

    var safeTop: CGFloat {
        let topInset = view?.safeAreaInsets.top ?? 50
        return size.height - max(topInset + 14, 58)
    }
}
