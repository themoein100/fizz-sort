//
//  HomeScene+Input.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit
import StoreKit
import GameKit

extension HomeScene {

    // MARK: - Horizontal drags

    /// How far the finger travels before a drag is a drag rather than a finger
    /// roll on a tap.
    static let dragThreshold: CGFloat = 12
    /// Past this, a flick turns the page whatever distance it covered.
    static let flickVelocity: CGFloat = 420

    /// The drag translation with the threshold taken back out.
    ///
    /// Applying the raw translation made the strip jump by the whole threshold
    /// the instant it was crossed, which is the lurch at the start of every
    /// swipe. Measuring from where the drag was recognised instead means the
    /// content starts moving from a standstill, under the finger.
    static func travel(_ dx: CGFloat) -> CGFloat {
        dx > 0 ? dx - dragThreshold : dx + dragThreshold
    }

    /// iOS-style resistance past the ends, so a strip that has run out of
    /// pages gives a little instead of hitting a wall.
    static func rubberBanded(_ x: CGFloat, lowerBound: CGFloat, upperBound: CGFloat) -> CGFloat {
        if x > upperBound { return upperBound + (x - upperBound) * 0.35 }
        if x < lowerBound { return lowerBound + (x - lowerBound) * 0.35 }
        return x
    }

    /// The page a release should land on: the nearest one, unless the finger
    /// was still moving fast enough to mean the next one along.
    func settlingPage(offset: CGFloat, pageWidth: CGFloat, pageCount: Int) -> Int {
        let nearest = Int(round(-offset / pageWidth))
        let current = Int((-offset / pageWidth).rounded(.towardZero))
        var target = nearest
        if abs(dragVelocity) > Self.flickVelocity {
            target = dragVelocity < 0 ? current + 1 : Int(ceil(-offset / pageWidth)) - 1
        }
        return min(max(0, target), pageCount - 1)
    }

    // MARK: - Touches

    private var acceptsWorldPageSwipe: Bool {
        guard let touchStartPoint else { return false }
        // Both Worlds and Master screens have their own physical page strip — the chapter
        // chooser's carousel and the level grid's pages. Every other screen
        // keeps the main tab strip gesture.
        return (selectedTab == .worlds || selectedTab == .master) && touchStartPoint.y > tabBarHeight + 24
    }

    private func finishWorldPageSwipe(dx: CGFloat) -> Bool {
        if selectedTab == .master {
            if isViewingMasterGrid, let strip = masterLevelPageStrip, masterLevelPageWidth > 0 {
                let totalPages = (MasterLevelGenerator.levelsPerChapter + Self.levelsPerPage - 1) / Self.levelsPerPage
                let target = settlingPage(offset: strip.position.x, pageWidth: masterLevelPageWidth,
                                          pageCount: totalPages) + 1
                let changed = target != currentWorld
                currentWorld = target
                let snap = SKAction.moveTo(x: -CGFloat(target - 1) * masterLevelPageWidth, duration: 0.20)
                snap.timingMode = .easeOut
                strip.run(snap) { [weak self] in
                    self?.invalidate(.master)
                }
                if changed { UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred() }
                return true
            }

            if !isViewingMasterGrid, let carousel = masterCarousel {
                let targetIndex = settlingPage(offset: carousel.position.x, pageWidth: size.width,
                                               pageCount: Self.masterChapters.count)
                let changed = targetIndex != currentMasterChapterIndex
                currentMasterChapterIndex = targetIndex
                let startX = carousel.position.x
                let endX = -CGFloat(targetIndex) * size.width
                let snap = SKAction.customAction(withDuration: 0.24) { [weak self] node, elapsed in
                    guard let self else { return }
                    let rawProgress = min(1, elapsed / 0.24)
                    let easedProgress = 1 - pow(1 - rawProgress, 3)
                    let x = startX + (endX - startX) * easedProgress
                    node.position.x = x
                    self.updateMasterCarouselPresentation(progress: -x / self.size.width)
                }
                carousel.run(snap) { [weak self] in
                    self?.invalidate(.master)
                }
                if changed { UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred() }
                return true
            }
            return false
        }

        if isViewingChapterGrid, let strip = levelPageStrip, levelPageWidth > 0 {
            let target = settlingPage(offset: strip.position.x, pageWidth: levelPageWidth,
                                      pageCount: Self.totalPages) + 1
            let changed = target != currentWorld
            currentWorld = target
            let snap = SKAction.moveTo(x: -CGFloat(target - 1) * levelPageWidth, duration: 0.20)
            snap.timingMode = .easeOut
            strip.run(snap) { [weak self] in
                self?.invalidate(.worlds)
            }
            if changed { UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred() }
            return true
        }

        if !isViewingChapterGrid, let carousel = chapterCarousel {
            let targetIndex = settlingPage(offset: carousel.position.x, pageWidth: size.width,
                                           pageCount: GameMode.allCases.count)
            let changed = targetIndex != currentChapterIndex
            currentChapterIndex = targetIndex
            let startX = carousel.position.x
            let endX = -CGFloat(targetIndex) * size.width
            let snap = SKAction.customAction(withDuration: 0.24) { [weak self] node, elapsed in
                guard let self else { return }
                let rawProgress = min(1, elapsed / 0.24)
                let easedProgress = 1 - pow(1 - rawProgress, 3)
                let x = startX + (endX - startX) * easedProgress
                node.position.x = x
                self.updateChapterCarouselPresentation(progress: -x / self.size.width)
            }
            carousel.run(snap) { [weak self] in
                self?.invalidate(.worlds)
            }
            if changed { UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred() }
            return true
        }

        guard abs(dx) > 40 else { return false }

        if isViewingChapterGrid {
            if dx < 0, currentWorld < Self.totalPages {
                currentWorld += 1
            } else if dx > 0, currentWorld > 1 {
                currentWorld -= 1
            } else {
                return false
            }
        } else {
            return false
        }

        UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
        invalidate(.worlds)
        return true
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        if childNode(withName: Self.shopOverlayName) != nil ||
            childNode(withName: Self.shopComingSoonOverlayName) != nil {
            return
        }
        touchStartPoint = touch.location(in: self)
        stripStartX = pageStripContainer.position.x
        chapterCarouselStartX = chapterCarousel?.position.x ?? 0
        levelPageStripStartX = levelPageStrip?.position.x ?? 0
        masterCarouselStartX = masterCarousel?.position.x ?? 0
        masterLevelPageStripStartX = masterLevelPageStrip?.position.x ?? 0
        isDraggingStrip = false
        isDraggingWorldPages = false
        dragLastX = touchStartPoint?.x ?? 0
        dragLastTime = touch.timestamp
        dragVelocity = 0

        // Start building whatever the finger came down on. By the time the
        // touch lifts the board is usually already waiting.
        if isViewingChapterGrid, let point = touchStartPoint {
            let touched = nodes(at: point) + contentLayer.nodes(at: contentLayer.convert(point, from: self))
            for node in touched {
                guard let tile = findAncestor(withPrefix: "tile_", in: node),
                      let name = tile.name,
                      let number = Int(name.replacingOccurrences(of: "tile_", with: "")),
                      number <= ProgressStore.shared.unlockedLevel(forMode: selectedMode) else { continue }
                LevelPrefetcher.prefetch(number: number, mode: selectedMode)
                break
            }
        }

        // Play is an immediate action, not navigation: launch as soon as the
        // finger lands on its circular button instead of waiting for touch-up.
        guard selectedTab == .play, isOnPlayButton(touchStartPoint!) else { return }
        startPlay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, let startPoint = touchStartPoint else { return }
        let currentPoint = touch.location(in: self)
        let dx = currentPoint.x - startPoint.x
        let dy = abs(currentPoint.y - startPoint.y)

        // Smoothed so one jittery sample cannot decide a flick.
        let elapsed = touch.timestamp - dragLastTime
        if elapsed > 0 {
            let sample = (currentPoint.x - dragLastX) / CGFloat(elapsed)
            dragVelocity = dragVelocity * 0.4 + sample * 0.6
        }
        dragLastX = currentPoint.x
        dragLastTime = touch.timestamp

        if abs(dx) > Self.dragThreshold && abs(dx) > dy * 1.2 {
            let travel = Self.travel(dx)
            if acceptsWorldPageSwipe {
                isDraggingWorldPages = true
                if selectedTab == .master {
                    if isViewingMasterGrid, let strip = masterLevelPageStrip, masterLevelPageWidth > 0 {
                        let totalPages = (MasterLevelGenerator.levelsPerChapter + Self.levelsPerPage - 1) / Self.levelsPerPage
                        let minX = -CGFloat(totalPages - 1) * masterLevelPageWidth
                        strip.position.x = Self.rubberBanded(masterLevelPageStripStartX + travel,
                                                             lowerBound: minX, upperBound: 0)
                    } else {
                        let minX = -CGFloat(Self.masterChapters.count - 1) * size.width
                        let nextX = Self.rubberBanded(masterCarouselStartX + travel,
                                                      lowerBound: minX, upperBound: 0)
                        masterCarousel?.position.x = nextX
                        updateMasterCarouselPresentation(progress: -nextX / size.width)
                    }
                    return
                }

                if isViewingChapterGrid, let strip = levelPageStrip, levelPageWidth > 0 {
                    let minX = -CGFloat(Self.totalPages - 1) * levelPageWidth
                    strip.position.x = Self.rubberBanded(levelPageStripStartX + travel,
                                                         lowerBound: minX, upperBound: 0)
                } else {
                    let minX = -CGFloat(GameMode.allCases.count - 1) * size.width
                    let nextX = Self.rubberBanded(chapterCarouselStartX + travel,
                                                  lowerBound: minX, upperBound: 0)
                    chapterCarousel?.position.x = nextX
                    updateChapterCarouselPresentation(progress: -nextX / size.width)
                }
                return
            }

            // Track the horizontal drag across the tab pages.
            isDraggingStrip = true
            let clampedX = Self.rubberBanded(stripStartX + travel,
                                             lowerBound: -4 * size.width, upperBound: 0)
            pageStripContainer.position.x = clampedX

            // Follow the drag with the gold line.
            let progress = -clampedX / size.width
            updateTabHighlightsForProgress(progress)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }

        // 0. Handle Shop Modal Taps
        if childNode(withName: Self.shopOverlayName) != nil ||
            childNode(withName: Self.shopComingSoonOverlayName) != nil {
            if handleShopTouch(touch) {
                return
            }
        }

        let endPoint = touch.location(in: self)

        // 1. Check for intentional swipe gestures
        if let startPoint = touchStartPoint {
            let dx = endPoint.x - startPoint.x

            if isDraggingWorldPages {
                if finishWorldPageSwipe(dx: dx) {
                    return
                }
                return
            }
        }

        // Snap back if there was a real drag that didn't cross the tab threshold
        if isDraggingStrip {
            let targetTab = settlingPage(offset: pageStripContainer.position.x, pageWidth: size.width, pageCount: 5)
            selectedTab = Tab(rawValue: targetTab) ?? .play
            return
        }

        // 2. Tab Bar Button Taps
        let convertedTabPoint = convert(endPoint, to: tabLayer)
        let hitTabNodes = tabLayer.nodes(at: convertedTabPoint)
        for node in hitTabNodes {
            if let tabBtn = findAncestor(withPrefix: "tab_", in: node),
               let name = tabBtn.name,
               let index = Int(name.replacingOccurrences(of: "tab_", with: "")),
               let tab = Tab(rawValue: index) {
                if selectedTab != tab {
                    UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                    selectedTab = tab
                }
                return
            }
        }

        // 3. In-Scene Navigation & UI Taps
        let touchedNodes = nodes(at: endPoint) + contentLayer.nodes(at: contentLayer.convert(endPoint, from: self))
        for node in touchedNodes {
            // Stats Screen Shop Button
            if hasAncestor(named: "stats_shop_btn", in: node) {
                if let btn = childNode(withName: "//stats_shop_btn") {
                    btn.run(SKAction.sequence([
                        .scale(to: 0.95, duration: 0.06),
                        .scale(to: 1.00, duration: 0.08)
                    ]))
                }
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                showShopComingSoonDialog()
                return
            }

            // Chapter Carousel Page Dot
            if let dot = findAncestor(withPrefix: "chapter_page_dot_", in: node),
               let name = dot.name,
               let index = Int(name.replacingOccurrences(of: "chapter_page_dot_", with: "")) {
                currentChapterIndex = index
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                invalidate(.worlds)
                return
            }

            // Master Chapter Carousel Page Dot
            if let dot = findAncestor(withPrefix: "master_page_dot_", in: node),
               let name = dot.name,
               let index = Int(name.replacingOccurrences(of: "master_page_dot_", with: "")) {
                currentMasterChapterIndex = index
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                invalidate(.master)
                return
            }

            // Play Button
            if hasAncestor(named: "start_play_btn", in: node) {
                startPlay()
                return
            }

            // Mode Card in Chapters menu
            if let modeNode = findAncestor(withPrefix: "mode_card_", in: node),
               let name = modeNode.name,
               let idx = Int(name.replacingOccurrences(of: "mode_card_", with: "")),
               let mode = GameMode(rawValue: idx) {
                if !ProgressStore.shared.isChapterUnlocked(mode: mode) {
                    if ProgressStore.shared.unlockChapter(mode: mode) {
                        UINotificationFeedbackGenerator().fizzNotificationOccurred(.success)
                        showToast("✨ \(mode.displayName) Chapter Unlocked!")
                        invalidate(.worlds, .play)
                    } else {
                        let cost = ProgressStore.chapterUnlockCoinCost(for: mode)
                        UINotificationFeedbackGenerator().fizzNotificationOccurred(.warning)
                        showToast("Need \(cost) 🪙 to unlock \(mode.displayName)!")
                        showShopModal()
                    }
                    return
                }
                selectedMode = mode
                currentChapterIndex = idx
                let unlockedLevel = ProgressStore.shared.unlockedLevel(forMode: mode)
                currentWorld = max(1, min(Self.totalPages, (unlockedLevel - 1) / Self.levelsPerPage + 1))
                isViewingChapterGrid = true
                UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred()
                invalidate(.worlds, .play)
                return
            }

            // Master Chapter Card in Master menu
            if let masterCardNode = findAncestor(withPrefix: "master_card_", in: node),
               let name = masterCardNode.name,
               let idx = Int(name.replacingOccurrences(of: "master_card_", with: "")) {
                let ch = idx + 1
                let unlocked = ProgressStore.shared.unlockedMasterLevel(chapter: ch)
                if unlocked == 0 {
                    UINotificationFeedbackGenerator().fizzNotificationOccurred(.warning)
                    return
                }
                currentMasterChapterIndex = idx
                currentWorld = max(1, min(5, (unlocked - 1) / Self.levelsPerPage + 1))
                isViewingMasterGrid = true
                UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred()
                invalidate(.master)
                return
            }

            // Back to Chapters
            if hasAncestor(named: "back_to_chapters", in: node) {
                isViewingChapterGrid = false
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                invalidate(.worlds)
                return
            }

            // Back to Master Chapters
            if hasAncestor(named: "back_to_master_chapters", in: node) {
                isViewingMasterGrid = false
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                invalidate(.master)
                return
            }

            // Level page dots.
            if let dot = findAncestor(withPrefix: "level_page_dot_", in: node),
               let name = dot.name,
               let page = Int(name.replacingOccurrences(of: "level_page_dot_", with: "")),
               (1...Self.totalPages).contains(page) {
                if page != currentWorld {
                    currentWorld = page
                    UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                    invalidate(.worlds)
                }
                return
            }

            // Master Level page dots.
            if let dot = findAncestor(withPrefix: "master_level_page_dot_", in: node),
               let name = dot.name,
               let page = Int(name.replacingOccurrences(of: "master_level_page_dot_", with: "")),
               (1...5).contains(page) {
                if page != currentWorld {
                    currentWorld = page
                    UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                    invalidate(.master)
                }
                return
            }

            // ── Settings: Sound & Feedback Toggles ───────────────────────────
            if hasAncestor(named: "toggle_haptics_btn", in: node) {
                let isEnabled = !ProgressStore.shared.hapticsEnabled
                ProgressStore.shared.hapticsEnabled = isEnabled
                GameAnalytics.shared.settingChanged("haptics", isOn: isEnabled)
                if isEnabled {
                    UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                }
                invalidate(.settings)
                return
            }

            if hasAncestor(named: "toggle_sfx_btn", in: node) {
                let isEnabled = !ProgressStore.shared.sfxEnabled
                ProgressStore.shared.sfxEnabled = isEnabled
                GameAnalytics.shared.settingChanged("sfx", isOn: isEnabled)
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                invalidate(.settings)
                return
            }

            if hasAncestor(named: "toggle_music_btn", in: node) {
                let isEnabled = !ProgressStore.shared.musicEnabled
                ProgressStore.shared.musicEnabled = isEnabled
                GameAnalytics.shared.settingChanged("music", isOn: isEnabled)
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                invalidate(.settings)
                return
            }

            if hasAncestor(named: "toggle_color_assist_btn", in: node) {
                let isEnabled = !ProgressStore.shared.colorAssistEnabled
                ProgressStore.shared.colorAssistEnabled = isEnabled
                GameAnalytics.shared.settingChanged("color_assist", isOn: isEnabled)
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                invalidate(.settings)
                return
            }

            // ── Settings: Guidance & Actions ──────────────────────────────────
            if hasAncestor(named: "notifications_settings_btn", in: node) {
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                let manager = PushNotificationManager.shared
                Task { @MainActor [weak self] in
                    await manager.refreshAuthorizationStatus()
                    if manager.authorizationStatus == .denied {
                        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                        await UIApplication.shared.open(url)
                    } else if manager.isEnabled {
                        self?.showToast("Notifications are already enabled")
                    } else {
                        guard manager.authorizationStatus == .notDetermined else { return }
                        await manager.enableNotifications()
                        self?.invalidate(.settings)
                    }
                }
                return
            }

            if hasAncestor(named: "replay_tutorial_btn", in: node) {
                ProgressStore.shared.hasSeenTutorial = false
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                invalidate(.settings)
                return
            }

            if hasAncestor(named: "rate_app_btn", in: node) {
                GameAnalytics.shared.rateTapped()
                UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred()
                if let windowScene = self.view?.window?.windowScene {
                    SKStoreReviewController.requestReview(in: windowScene)
                }
                return
            }

            if hasAncestor(named: "share_app_btn", in: node) {
                GameAnalytics.shared.shareTapped()
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                let shareText = "Sort fizzy soda bottles, solve colorful puzzles, and master recipes in Fizz Sort! 🍾✨"
                let storeLink = validRemoteURL(RemoteConfigManager.shared.appStoreURL)
                let activityItems: [Any] = storeLink.map { [shareText, $0] } ?? [shareText]
                let activityVC = UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
                if let popover = activityVC.popoverPresentationController, let view = self.view {
                    popover.sourceView = view
                    popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
                }
                self.view?.window?.rootViewController?.present(activityVC, animated: true)
                return
            }

            if hasAncestor(named: "privacy_choices_btn", in: node) {
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                AdConsentService.shared.presentPrivacyOptions { [weak self] in
                    self?.showToast("Ad privacy options are not available yet")
                }
                return
            }

            if hasAncestor(named: "privacy_policy_btn", in: node) {
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                guard let privacyURL = validRemoteURL(RemoteConfigManager.shared.privacyURL) else {
                    showToast("Privacy Policy link is not available yet")
                    return
                }
                UIApplication.shared.open(privacyURL)
                return
            }

            // Reset progress in settings with confirmation dialog
            if hasAncestor(named: "reset_progress_btn", in: node) {
                UINotificationFeedbackGenerator().fizzNotificationOccurred(.warning)
                let alert = UIAlertController(
                    title: "Reset All Progress?",
                    message: "This will permanently erase all completed levels, stars, and challenge achievements on this device.",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
                alert.addAction(UIAlertAction(title: "Reset Everything", style: .destructive, handler: { [weak self] _ in
                    guard let self else { return }
                    ProgressStore.shared.resetAllProgress()
                    UIImpactFeedbackGenerator(style: .heavy).fizzImpactOccurred()
                    self.refreshTabContent()
                }))
                self.view?.window?.rootViewController?.present(alert, animated: true)
                return
            }

            // ── Game Center / Star Sanctuary Actions ─────────────────────────
            if hasAncestor(named: "gc_status_card", in: node) {
                UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                let rootVC = self.view?.window?.rootViewController
                if GameCenterManager.shared.isAuthenticated {
                    GameCenterManager.shared.showDashboard(from: rootVC)
                } else {
                    GameCenterManager.shared.authenticateLocalPlayer(presentingVC: rootVC) { [weak self] success in
                        if success {
                            self?.invalidate(.stats)
                        }
                    }
                }
                return
            }

            if hasAncestor(named: "gc_open_leaderboard_btn", in: node) {
                UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred()
                let rootVC = self.view?.window?.rootViewController
                if GameCenterManager.shared.isAuthenticated {
                    GameCenterManager.shared.showLeaderboards(from: rootVC)
                } else {
                    GameCenterManager.shared.authenticateLocalPlayer(presentingVC: rootVC) { [weak self] success in
                        guard success else { return }
                        GameCenterManager.shared.showLeaderboards(from: rootVC)
                        self?.invalidate(.stats)
                    }
                }
                return
            }

            if hasAncestor(named: "gc_open_achievements_btn", in: node) {
                UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred()
                let rootVC = self.view?.window?.rootViewController
                if GameCenterManager.shared.isAuthenticated {
                    GameCenterManager.shared.showAchievements(from: rootVC)
                } else {
                    GameCenterManager.shared.authenticateLocalPlayer(presentingVC: rootVC) { [weak self] success in
                        guard success else { return }
                        GameCenterManager.shared.showAchievements(from: rootVC)
                        self?.invalidate(.stats)
                    }
                }
                return
            }

            // Level Tile Tap
            if let tileNode = findAncestor(withPrefix: "tile_", in: node),
               let name = tileNode.name,
               let levelNum = Int(name.replacingOccurrences(of: "tile_", with: "")) {
                let unlockedThrough = ProgressStore.shared.unlockedLevel(forMode: selectedMode)
                if levelNum <= unlockedThrough {
                    open(level: levelNum, mode: selectedMode)
                } else {
                    UINotificationFeedbackGenerator().fizzNotificationOccurred(.warning)
                }
                return
            }

            // Master Level Tile Tap
            if let tileNode = findAncestor(withPrefix: "tile_master_", in: node),
               let name = tileNode.name {
                let parts = name.replacingOccurrences(of: "tile_master_", with: "").split(separator: "_")
                if parts.count == 2, let ch = Int(parts[0]), let lvl = Int(parts[1]) {
                    let unlocked = ProgressStore.shared.unlockedMasterLevel(chapter: ch)
                    if lvl <= unlocked {
                        openMaster(chapter: ch, level: lvl)
                    } else {
                        UINotificationFeedbackGenerator().fizzNotificationOccurred(.warning)
                    }
                    return
                }
            }
        }
    }

    /// Remote Config is owner-controlled input, so only hand UIKit a complete
    /// HTTP(S) URL. A missing or malformed Telegram-panel value becomes a
    /// harmless unavailable state instead of a failed presentation.
    private func validRemoteURL(_ rawValue: String) -> URL? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http"
        else { return nil }
        return url
    }

    /// Generous circular hit area around the Play button.
    private func isOnPlayButton(_ point: CGPoint) -> Bool {
        hypot(point.x - playButtonCenter.x, point.y - playButtonCenter.y) <= Self.playButtonRadius + 14
    }

    /// Shows the press, then opens the level a frame later so the animation is
    /// actually on screen before the scene is swapped out.
    private func startPlay() {
        guard !isOpeningGame else { return }
        flashPlayButton()
        run(.sequence([
            .wait(forDuration: 0.07),
            .run { [weak self] in
                guard let self else { return }
                self.open(level: ProgressStore.shared.lastPlayedLevel(forMode: self.selectedMode),
                          mode: self.selectedMode)
            }
        ]))
    }

    private func hasAncestor(named targetName: String, in node: SKNode) -> Bool {
        var curr: SKNode? = node
        while let c = curr {
            if c.name == targetName { return true }
            curr = c.parent
        }
        return false
    }

    func findAncestor(withPrefix prefix: String, in node: SKNode) -> SKNode? {
        var curr: SKNode? = node
        while let c = curr {
            if let n = c.name, n.hasPrefix(prefix) { return c }
            curr = c.parent
        }
        return nil
    }

    func open(level: Int, mode: GameMode) {
        guard !isOpeningGame else { return }
        isOpeningGame = true
        ProgressStore.shared.setLastPlayedLevel(level, forMode: mode)
        UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred()
        SceneCoordinator.shared.presentGame(mode: mode, levelNumber: level,
                                            transition: .push(with: .left, duration: 0.16))
    }
}
