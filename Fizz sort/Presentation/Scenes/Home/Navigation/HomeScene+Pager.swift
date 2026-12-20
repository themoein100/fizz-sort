//
//  HomeScene+Pager.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension HomeScene {

    func setupPageStrip() {
        pageStripContainer.removeAllChildren()
        pageNodes = []
        for i in 0..<5 {
            let page = SKNode()
            page.position = CGPoint(x: CGFloat(i) * size.width, y: 0)
            pageStripContainer.addChild(page)
            pageNodes.append(page)
        }
    }

    // MARK: - Pager

    /// Rebuilds one page from scratch.
    ///
    /// Tearing down and rebuilding all five pages — three of which the player
    /// cannot even see — cost between fifty and a hundred and fifty
    /// milliseconds a tap, and it ran on every dot, every card and every page
    /// snap. That is the lag that was everywhere rather than anywhere.
    func rebuild(_ tab: Tab) {
        guard pageNodes.count == 5 else { return }
        let page = pageNodes[tab.rawValue]
        page.removeAllChildren()

        switch tab {
        case .settings: buildSettingsTab(in: page)
        case .worlds:
            if isViewingChapterGrid {
                buildChapterLevelGrid(in: page)
            } else {
                buildVerticalChaptersMenu(in: page)
            }
        case .play:  buildPlayTab(in: page)
        case .stats: buildStatsTab(in: page)
        case .master:
            if isViewingMasterGrid {
                buildMasterLevelGrid(in: page)
            } else {
                buildMasterChaptersMenu(in: page)
            }
        }
        freshTabs.insert(tab)
    }

    /// Scrolls to a tab, building it only if something invalidated it since it
    /// was last drawn.
    ///
    /// A page whose data has not moved does not need to be made again, and
    /// rebuilding it was landing on the first frame of the scroll animation —
    /// which is precisely where a stutter is most visible. Switching tabs now
    /// does no work at all in the ordinary case.
    func showTab(_ tab: Tab, animated: Bool = true) {
        if !freshTabs.contains(tab) { rebuild(tab) }
        updateTabHighlights(animated: animated)
        scrollToSelectedTab(animated: animated)
    }

    /// Marks pages as out of date. The one on screen is redrawn immediately;
    /// the rest wait until the player actually opens them.
    func invalidate(_ tabs: Tab...) {
        for tab in tabs { freshTabs.remove(tab) }
        if tabs.contains(selectedTab) {
            rebuild(selectedTab)
            updateTabHighlights(animated: false)
        }
    }

    /// Rebuilds the active page lazily. Other pages are drawn on demand
    /// when the player first swipes to them.
    func refreshTabContent(animated: Bool = true) {
        freshTabs.removeAll()
        rebuild(selectedTab)
        updateTabHighlights(animated: animated)
        scrollToSelectedTab(animated: animated)
    }

    func scrollToSelectedTab(animated: Bool = true) {
        let targetX = -CGFloat(selectedTab.rawValue) * size.width
        if animated {
            let move = SKAction.moveTo(x: targetX, duration: 0.22)
            move.timingMode = .easeOut
            pageStripContainer.run(move)
        } else {
            pageStripContainer.position = CGPoint(x: targetX, y: 0)
        }
    }
}
