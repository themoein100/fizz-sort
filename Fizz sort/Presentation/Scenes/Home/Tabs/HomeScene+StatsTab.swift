//
//  HomeScene+StatsTab.swift
//  Fizz sort
//

import SpriteKit
import UIKit

extension HomeScene {

    // MARK: - Star Sanctuary & Game Center Ranking Tiers

    func buildStatsTab(in container: SKNode? = nil) {
        let target = container ?? contentLayer
        addTabArtwork(named: "stats_lab_bright", to: target)

        // ── Header ───────────────────────────────────────────────────────────
        let contentTop = addHomeHeader(title: "STAR SANCTUARY",
                                       eyebrow: "Rankings · Treasury · Tiers",
                                       icon: "👑",
                                       to: target)

        let width = min(size.width * 0.90, 350)
        var curY = contentTop - 2

        // Fetch latest rank in background to ensure fresh Game Center data
        GameCenterManager.shared.fetchLeaderboardRank()

        // ── 1. Hero Player Profile & Tier Progression Card ───────────────────
        curY = buildPlayerTierHeroCard(in: target, width: width, topY: curY)

        // ── 2. Treasury & Life Card (Coins + Hearts + Action Costs) ──────────
        curY = buildTreasuryCard(in: target, width: width, topY: curY)

        // ── 3. Game Center Ranking Tiers Ladder (Best to Novice) ──────────────
        curY = buildTierRankingLadderCard(in: target, width: width, topY: curY)

        // ── 4. Apple Game Center Action Buttons ──────────────────────────────
        curY = buildGameCenterActionButtons(in: target, width: width, topY: curY)

        // ── 5. Shop Banner (Coming Soon Dialog Access) ──────────────────────
        buildShopDisabledBanner(in: target, width: width, topY: curY - 4)
    }

    // MARK: - 1. Player Profile & Current Ranking Tier Hero Card

    @discardableResult
    private func buildPlayerTierHeroCard(in target: SKNode, width: CGFloat, topY: CGFloat) -> CGFloat {
        let cardH: CGFloat = 114
        let cardY = topY - cardH / 2

        let card = SKShapeNode(rectOf: CGSize(width: width, height: cardH), cornerRadius: 20)
        card.name = "gc_status_card"
        card.fillColor = Theme.surface.withAlphaComponent(0.96)
        card.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.85)
        card.lineWidth = 1.6
        card.position = CGPoint(x: size.width / 2, y: cardY)
        card.zPosition = 2
        target.addChild(card)

        let totalStars = ProgressStore.shared.totalStars
        let currentTier = RankingTier.tier(for: totalStars)
        let tierColor = SKColor(red: currentTier.colorHex.r,
                                green: currentTier.colorHex.g,
                                blue: currentTier.colorHex.b,
                                alpha: 1.0)
        let isGCAuthenticated = GameCenterManager.shared.isAuthenticated

        // ── Top Row: Player Info & Rank Pill ──
        let topRowY: CGFloat = cardH / 2 - 20

        let avatarIcon = UIArt.glyph(symbol: currentTier.badgeSymbol, side: 22)
        avatarIcon.position = CGPoint(x: -width / 2 + 24, y: topRowY)
        avatarIcon.zPosition = 1
        card.addChild(avatarIcon)

        let nameLabel = SKLabelNode(fontNamed: Theme.Font.display)
        nameLabel.text = isGCAuthenticated
            ? GameCenterManager.shared.localPlayerName.uppercased()
            : "GUEST PLAYER"
        nameLabel.fontSize = 11.5
        nameLabel.fontColor = UIArt.Ink.cream
        nameLabel.horizontalAlignmentMode = .left
        nameLabel.verticalAlignmentMode = .center
        nameLabel.position = CGPoint(x: -width / 2 + 44, y: topRowY)
        nameLabel.zPosition = 1
        card.addChild(nameLabel)

        // Global Rank or Status Pill
        let rankText: String
        if isGCAuthenticated {
            if let rank = GameCenterManager.shared.localPlayerRank {
                rankText = "RANK #\(rank)"
            } else {
                rankText = "RANKED"
            }
        } else {
            rankText = "TAP TO SYNC"
        }

        let rankPillW: CGFloat = 82
        let rankPill = SKShapeNode(rectOf: CGSize(width: rankPillW, height: 22), cornerRadius: 11)
        rankPill.fillColor = isGCAuthenticated ? Theme.lime.withAlphaComponent(0.20) : UIArt.Ink.gold.withAlphaComponent(0.20)
        rankPill.strokeColor = isGCAuthenticated ? Theme.lime : UIArt.Ink.gold
        rankPill.lineWidth = 1.1
        rankPill.position = CGPoint(x: width / 2 - rankPillW / 2 - 12, y: topRowY)
        rankPill.zPosition = 1
        card.addChild(rankPill)

        let rankLabel = SKLabelNode(fontNamed: Theme.Font.display)
        rankLabel.text = rankText
        rankLabel.fontSize = 8.5
        rankLabel.fontColor = isGCAuthenticated ? Theme.lime : UIArt.Ink.cream
        rankLabel.verticalAlignmentMode = .center
        rankLabel.position = .zero
        rankLabel.zPosition = 2
        rankPill.addChild(rankLabel)

        // ── Middle Row: Current Tier Title & Star Counter ──
        let midRowY: CGFloat = 6

        let tierTitle = SKLabelNode(fontNamed: Theme.Font.display)
        tierTitle.text = currentTier.title.uppercased()
        tierTitle.fontSize = 15
        tierTitle.fontColor = tierColor
        tierTitle.horizontalAlignmentMode = .left
        tierTitle.verticalAlignmentMode = .center
        tierTitle.position = CGPoint(x: -width / 2 + 16, y: midRowY)
        tierTitle.zPosition = 1
        card.addChild(tierTitle)

        // Star Counter Badge
        let starBadgeW: CGFloat = 78
        let starBadge = SKShapeNode(rectOf: CGSize(width: starBadgeW, height: 22), cornerRadius: 11)
        starBadge.fillColor = UIArt.Ink.gold.withAlphaComponent(0.18)
        starBadge.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.70)
        starBadge.lineWidth = 1.0
        starBadge.position = CGPoint(x: width / 2 - starBadgeW / 2 - 12, y: midRowY)
        starBadge.zPosition = 1
        card.addChild(starBadge)

        let starIcon = UIArt.starNode(size: 12, filled: true)
        starIcon.position = CGPoint(x: -starBadgeW / 2 + 13, y: 0)
        starIcon.zPosition = 2
        starBadge.addChild(starIcon)

        let starCountLabel = SKLabelNode(fontNamed: Theme.Font.display)
        starCountLabel.text = "\(totalStars) Stars"
        starCountLabel.fontSize = 9.5
        starCountLabel.fontColor = UIArt.Ink.cream
        starCountLabel.horizontalAlignmentMode = .left
        starCountLabel.verticalAlignmentMode = .center
        starCountLabel.position = CGPoint(x: -starBadgeW / 2 + 23, y: 0)
        starCountLabel.zPosition = 2
        starBadge.addChild(starCountLabel)

        // ── Bottom Row: Tier Progression Bar ──
        let botRowY: CGFloat = -cardH / 2 + 18
        let barW = width - 32
        let barH: CGFloat = 8

        // Next tier progress calculation
        let progress: CGFloat
        let progressText: String
        if let next = currentTier.nextTier {
            let base = currentTier.minStars
            let targetDiff = next.minStars - base
            let currentDiff = max(0, totalStars - base)
            let ratio = min(1.0, max(0.0, CGFloat(currentDiff) / CGFloat(targetDiff)))
            progress = ratio
            progressText = "\(totalStars)/\(next.minStars) ★ (\(next.title))"
        } else {
            progress = 1.0
            progressText = "MAX TIER REACHED"
        }

        // Progress Track Background
        let track = SKShapeNode(rectOf: CGSize(width: barW, height: barH), cornerRadius: barH / 2)
        track.fillColor = Theme.ink.withAlphaComponent(0.85)
        track.strokeColor = tierColor.withAlphaComponent(0.40)
        track.lineWidth = 1.0
        track.position = CGPoint(x: 0, y: botRowY)
        track.zPosition = 1
        card.addChild(track)

        // Filled Progress Portion
        if progress > 0 {
            let fillW = max(barH, barW * progress)
            let fill = SKShapeNode(rectOf: CGSize(width: fillW, height: barH), cornerRadius: barH / 2)
            fill.fillColor = tierColor
            fill.strokeColor = .clear
            fill.position = CGPoint(x: -barW / 2 + fillW / 2, y: botRowY)
            fill.zPosition = 2
            card.addChild(fill)
        }

        let progressLabel = SKLabelNode(fontNamed: Theme.Font.body)
        progressLabel.text = progressText
        progressLabel.fontSize = 8.0
        progressLabel.fontColor = UIArt.Ink.cream.withAlphaComponent(0.75)
        progressLabel.horizontalAlignmentMode = .center
        progressLabel.verticalAlignmentMode = .center
        progressLabel.position = CGPoint(x: 0, y: botRowY + 11)
        progressLabel.zPosition = 3
        card.addChild(progressLabel)

        return cardY - cardH / 2 - 8
    }

    // MARK: - 2. Treasury & Life Card (Coins & Hearts)

    @discardableResult
    private func buildTreasuryCard(in target: SKNode, width: CGFloat, topY: CGFloat) -> CGFloat {
        let econ = EconomyStore.shared
        let cardH: CGFloat = 88
        let cardY = topY - cardH / 2

        let card = SKShapeNode(rectOf: CGSize(width: width, height: cardH), cornerRadius: 18)
        card.fillColor = Theme.surface.withAlphaComponent(0.96)
        card.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.75)
        card.lineWidth = 1.4
        card.position = CGPoint(x: size.width / 2, y: cardY)
        card.zPosition = 2
        target.addChild(card)

        // ── Left: Coins ──
        let leftCenterX = -width * 0.25
        let coinSprite = UIArt.sprite(UIArt.coin, side: 26)
        coinSprite.position = CGPoint(x: leftCenterX - 30, y: 14)
        coinSprite.zPosition = 1
        card.addChild(coinSprite)

        let coinCount = SKLabelNode(fontNamed: Theme.Font.display)
        coinCount.text = "\(econ.coins)"
        coinCount.fontSize = 20
        coinCount.fontColor = UIArt.Ink.gold
        coinCount.horizontalAlignmentMode = .left
        coinCount.verticalAlignmentMode = .center
        coinCount.position = CGPoint(x: leftCenterX - 12, y: 15)
        coinCount.zPosition = 1
        card.addChild(coinCount)

        let coinLabel = SKLabelNode(fontNamed: Theme.Font.display)
        coinLabel.text = "GOLD COINS"
        coinLabel.fontSize = 8.0
        coinLabel.fontColor = UIArt.Ink.cream.withAlphaComponent(0.70)
        coinLabel.horizontalAlignmentMode = .center
        coinLabel.verticalAlignmentMode = .center
        coinLabel.position = CGPoint(x: leftCenterX, y: -4)
        coinLabel.zPosition = 1
        card.addChild(coinLabel)

        // ── Divider ──
        let divPath = CGMutablePath()
        divPath.move(to: CGPoint(x: 0, y: -cardH * 0.12))
        divPath.addLine(to: CGPoint(x: 0, y: cardH * 0.38))
        let div = SKShapeNode(path: divPath)
        div.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.25)
        div.lineWidth = 1.2
        div.zPosition = 1
        card.addChild(div)

        // ── Right: Hearts & Stamina ──
        let rightCenterX = width * 0.25
        let heartsNode = UIArt.heartsRow(count: econ.hearts, max: EconomyStore.maxHearts, side: 16)
        heartsNode.position = CGPoint(x: rightCenterX, y: 16)
        heartsNode.zPosition = 1
        card.addChild(heartsNode)

        let isMax = econ.hearts >= EconomyStore.maxHearts
        let winsLeft = econ.winsToNextHeart
        let regenText = isMax ? "MAX ENERGY" : "+1 Life in \(winsLeft) win\(winsLeft == 1 ? "" : "s")"

        let regenPillW: CGFloat = isMax ? 70 : 92
        let regenPill = SKShapeNode(rectOf: CGSize(width: regenPillW, height: 16), cornerRadius: 8)
        regenPill.fillColor = isMax
            ? Theme.lime.withAlphaComponent(0.18)
            : SKColor(red: 0.95, green: 0.35, blue: 0.35, alpha: 0.22)
        regenPill.strokeColor = isMax
            ? Theme.lime.withAlphaComponent(0.60)
            : SKColor(red: 0.95, green: 0.40, blue: 0.40, alpha: 0.65)
        regenPill.lineWidth = 1.0
        regenPill.position = CGPoint(x: rightCenterX, y: -4)
        regenPill.zPosition = 1
        card.addChild(regenPill)

        let regenLabel = SKLabelNode(fontNamed: Theme.Font.display)
        regenLabel.text = regenText
        regenLabel.fontSize = 7.5
        regenLabel.fontColor = isMax ? Theme.lime : UIArt.Ink.cream
        regenLabel.verticalAlignmentMode = .center
        regenLabel.position = .zero
        regenLabel.zPosition = 2
        regenPill.addChild(regenLabel)

        // ── Bottom Action Rates Strip ──
        let stripW = width - 16
        let stripH: CGFloat = 20
        let strip = SKShapeNode(rectOf: CGSize(width: stripW, height: stripH), cornerRadius: 8)
        strip.fillColor = Theme.ink.withAlphaComponent(0.70)
        strip.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.20)
        strip.lineWidth = 1.0
        strip.position = CGPoint(x: 0, y: -cardH / 2 + stripH / 2 + 5)
        strip.zPosition = 1
        card.addChild(strip)

        let actions = PurchasableAction.allCases
        let colW = stripW / CGFloat(actions.count)
        for (i, act) in actions.enumerated() {
            let cx = -stripW / 2 + colW * CGFloat(i) + colW / 2
            let itemNode = buildActionCostBadge(action: act)
            itemNode.position = CGPoint(x: cx, y: 0)
            itemNode.zPosition = 2
            strip.addChild(itemNode)
        }

        return cardY - cardH / 2 - 8
    }

    private func buildActionCostBadge(action: PurchasableAction) -> SKNode {
        let node = SKNode()

        let titleLabel = SKLabelNode(fontNamed: Theme.Font.body)
        titleLabel.text = action.title.capitalized
        titleLabel.fontSize = 8.5
        titleLabel.fontColor = UIArt.Ink.cream.withAlphaComponent(0.85)
        titleLabel.horizontalAlignmentMode = .left
        titleLabel.verticalAlignmentMode = .center
        titleLabel.zPosition = 1

        let coin = UIArt.sprite(UIArt.coin, side: 11)
        coin.zPosition = 1

        let costLabel = SKLabelNode(fontNamed: Theme.Font.display)
        costLabel.text = "\(action.cost)"
        costLabel.fontSize = 9.5
        costLabel.fontColor = UIArt.Ink.gold
        costLabel.horizontalAlignmentMode = .left
        costLabel.verticalAlignmentMode = .center
        costLabel.zPosition = 1

        let totalW = titleLabel.frame.width + 4 + 11 + 3 + costLabel.frame.width
        let startX = -totalW / 2

        titleLabel.position = CGPoint(x: startX, y: 0)
        coin.position = CGPoint(x: startX + titleLabel.frame.width + 4 + 5.5, y: 0)
        costLabel.position = CGPoint(x: startX + titleLabel.frame.width + 4 + 11 + 3, y: 0)

        node.addChild(titleLabel)
        node.addChild(coin)
        node.addChild(costLabel)
        return node
    }

    // MARK: - 3. Game Center Ranking Tiers Ladder (Categorized from Best to Novice)

    @discardableResult
    private func buildTierRankingLadderCard(in target: SKNode, width: CGFloat, topY: CGFloat) -> CGFloat {
        let cardH: CGFloat = 138
        let cardY = topY - cardH / 2

        let card = SKShapeNode(rectOf: CGSize(width: width, height: cardH), cornerRadius: 18)
        card.fillColor = Theme.surface.withAlphaComponent(0.96)
        card.strokeColor = Theme.aqua.withAlphaComponent(0.70)
        card.lineWidth = 1.4
        card.position = CGPoint(x: size.width / 2, y: cardY)
        card.zPosition = 2
        target.addChild(card)

        // Header
        let headerY = cardH / 2 - 14
        let titleLabel = SKLabelNode(fontNamed: Theme.Font.display)
        titleLabel.text = "🏆  GAME CENTER RANKING TIERS"
        titleLabel.fontSize = 10.5
        titleLabel.fontColor = Theme.aqua
        titleLabel.horizontalAlignmentMode = .left
        titleLabel.verticalAlignmentMode = .center
        titleLabel.position = CGPoint(x: -width / 2 + 14, y: headerY)
        titleLabel.zPosition = 1
        card.addChild(titleLabel)

        let subLabel = SKLabelNode(fontNamed: Theme.Font.body)
        subLabel.text = "Best to Novice"
        subLabel.fontSize = 8.0
        subLabel.fontColor = UIArt.Ink.cream.withAlphaComponent(0.60)
        subLabel.horizontalAlignmentMode = .right
        subLabel.verticalAlignmentMode = .center
        subLabel.position = CGPoint(x: width / 2 - 14, y: headerY)
        subLabel.zPosition = 1
        card.addChild(subLabel)

        // 6 Tiers displayed in 2 clean columns
        let totalStars = ProgressStore.shared.totalStars
        let userTier = RankingTier.tier(for: totalStars)
        let tiers = RankingTier.allCases // [grandAlchemist, masterBrewer, diamondWizard, goldSorcerer, silverApprentice, bronzeNovice]

        let colW = (width - 24) / 2
        let rowH: CGFloat = 30
        let startY = headerY - 24

        for (idx, tier) in tiers.enumerated() {
            let col = idx % 2
            let row = idx / 2
            let cx = -(width - 24) / 2 + colW * CGFloat(col) + colW / 2
            let cy = startY - CGFloat(row) * rowH

            let isCurrent = (tier == userTier)
            let tierColor = SKColor(red: tier.colorHex.r, green: tier.colorHex.g, blue: tier.colorHex.b, alpha: 1.0)

            // Tier item capsule
            let itemCapsule = SKShapeNode(rectOf: CGSize(width: colW - 6, height: 26), cornerRadius: 8)
            itemCapsule.fillColor = isCurrent
                ? tierColor.withAlphaComponent(0.25)
                : Theme.ink.withAlphaComponent(0.60)
            itemCapsule.strokeColor = isCurrent
                ? tierColor
                : tierColor.withAlphaComponent(0.35)
            itemCapsule.lineWidth = isCurrent ? 1.4 : 1.0
            itemCapsule.position = CGPoint(x: cx, y: cy)
            itemCapsule.zPosition = 1
            card.addChild(itemCapsule)

            // Badge Icon
            let icon = UIArt.glyph(symbol: tier.badgeSymbol, side: 14)
            icon.position = CGPoint(x: -(colW - 6) / 2 + 13, y: 0)
            icon.zPosition = 2
            itemCapsule.addChild(icon)

            // Tier Title
            let tLabel = SKLabelNode(fontNamed: Theme.Font.display)
            tLabel.text = tier.title
            tLabel.fontSize = 8.5
            tLabel.fontColor = isCurrent ? UIArt.Ink.cream : UIArt.Ink.cream.withAlphaComponent(0.85)
            tLabel.horizontalAlignmentMode = .left
            tLabel.verticalAlignmentMode = .center
            tLabel.position = CGPoint(x: -(colW - 6) / 2 + 25, y: 0)
            tLabel.zPosition = 2
            itemCapsule.addChild(tLabel)

            // Min stars requirement pill
            let reqLabel = SKLabelNode(fontNamed: Theme.Font.body)
            reqLabel.text = "\(tier.minStars)+★"
            reqLabel.fontSize = 7.5
            reqLabel.fontColor = tierColor
            reqLabel.horizontalAlignmentMode = .right
            reqLabel.verticalAlignmentMode = .center
            reqLabel.position = CGPoint(x: (colW - 6) / 2 - 8, y: 0)
            reqLabel.zPosition = 2
            itemCapsule.addChild(reqLabel)
        }

        return cardY - cardH / 2 - 8
    }

    // MARK: - 4. Game Center Action Buttons (Leaderboards & Badges)
 
    @discardableResult
    private func buildGameCenterActionButtons(in target: SKNode, width: CGFloat, topY: CGFloat) -> CGFloat {
        let buttonW = (width - 10) / 2
        let buttonH: CGFloat = 48
        let buttonsY = topY - buttonH / 2

        // ── 1. Global Leaderboards Button ──
        let lbButton = makeHomeCard(size: CGSize(width: buttonW, height: buttonH), cornerRadius: 16, accent: UIArt.Ink.gold)
        lbButton.name = "gc_open_leaderboard_btn"
        lbButton.position = CGPoint(x: size.width / 2 - buttonW / 2 - 5, y: buttonsY)
        lbButton.zPosition = 3
        target.addChild(lbButton)

        let lbIcon = UIArt.glyph(symbol: "trophy.fill", side: 22)
        lbIcon.position = CGPoint(x: -buttonW / 2 + 22, y: 0)
        lbIcon.zPosition = 1
        lbButton.addChild(lbIcon)

        let lbTitle = SKLabelNode(fontNamed: Theme.Font.display)
        lbTitle.text = "LEADERBOARDS"
        lbTitle.fontSize = 10.5
        lbTitle.fontColor = UIArt.Ink.cream
        lbTitle.horizontalAlignmentMode = .left
        lbTitle.verticalAlignmentMode = .center
        lbTitle.position = CGPoint(x: -buttonW / 2 + 40, y: 6)
        lbTitle.zPosition = 1
        lbButton.addChild(lbTitle)

        let lbSub = SKLabelNode(fontNamed: Theme.Font.body)
        lbSub.text = "Global & Friends"
        lbSub.fontSize = 8.0
        lbSub.fontColor = UIArt.Ink.gold
        lbSub.horizontalAlignmentMode = .left
        lbSub.verticalAlignmentMode = .center
        lbSub.position = CGPoint(x: -buttonW / 2 + 40, y: -8)
        lbSub.zPosition = 1
        lbButton.addChild(lbSub)

        // ── 2. Achievements & Badges Button ──
        let achButton = makeHomeCard(size: CGSize(width: buttonW, height: buttonH), cornerRadius: 16, accent: Theme.aqua)
        achButton.name = "gc_open_achievements_btn"
        achButton.position = CGPoint(x: size.width / 2 + buttonW / 2 + 5, y: buttonsY)
        achButton.zPosition = 3
        target.addChild(achButton)

        let achIcon = UIArt.glyph(symbol: "medal.fill", side: 22)
        achIcon.position = CGPoint(x: -buttonW / 2 + 22, y: 0)
        achIcon.zPosition = 1
        achButton.addChild(achIcon)

        let achTitle = SKLabelNode(fontNamed: Theme.Font.display)
        achTitle.text = "ACHIEVEMENTS"
        achTitle.fontSize = 10.5
        achTitle.fontColor = UIArt.Ink.cream
        achTitle.horizontalAlignmentMode = .left
        achTitle.verticalAlignmentMode = .center
        achTitle.position = CGPoint(x: -buttonW / 2 + 40, y: 6)
        achTitle.zPosition = 1
        achButton.addChild(achTitle)

        let achSub = SKLabelNode(fontNamed: Theme.Font.body)
        achSub.text = "Trophies & Badges"
        achSub.fontSize = 8.0
        achSub.fontColor = Theme.aqua
        achSub.horizontalAlignmentMode = .left
        achSub.verticalAlignmentMode = .center
        achSub.position = CGPoint(x: -buttonW / 2 + 40, y: -8)
        achSub.zPosition = 1
        achButton.addChild(achSub)

        return buttonsY - buttonH / 2 - 4
    }

    // MARK: - 5. Shop Banner (Active Shop Modal Access)

    private func buildShopDisabledBanner(in target: SKNode, width: CGFloat, topY: CGFloat) {
        let cardH: CGFloat = 44
        let cardY = topY - cardH / 2

        let card = SKShapeNode(rectOf: CGSize(width: width, height: cardH), cornerRadius: 16)
        card.name = "stats_shop_btn"
        card.fillColor = SKColor(red: 0.04, green: 0.14, blue: 0.22, alpha: 0.90)
        card.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.50)
        card.lineWidth = 1.2
        card.position = CGPoint(x: size.width / 2, y: cardY)
        card.zPosition = 3
        target.addChild(card)

        let iconLabel = SKLabelNode(fontNamed: Theme.Font.display)
        iconLabel.text = "🛍️"
        iconLabel.fontSize = 18
        iconLabel.verticalAlignmentMode = .center
        iconLabel.position = CGPoint(x: -width / 2 + 22, y: 0)
        iconLabel.zPosition = 1
        card.addChild(iconLabel)

        let titleLabel = SKLabelNode(fontNamed: Theme.Font.display)
        titleLabel.text = "ALCHEMY SHOP"
        titleLabel.fontSize = 11.5
        titleLabel.fontColor = UIArt.Ink.cream.withAlphaComponent(0.95)
        titleLabel.horizontalAlignmentMode = .left
        titleLabel.verticalAlignmentMode = .center
        titleLabel.position = CGPoint(x: -width / 2 + 42, y: 0)
        titleLabel.zPosition = 1
        card.addChild(titleLabel)

        let badgeW: CGFloat = 110
        let badge = SKShapeNode(rectOf: CGSize(width: badgeW, height: 22), cornerRadius: 11)
        badge.fillColor = Theme.aqua.withAlphaComponent(0.85)
        badge.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.60)
        badge.lineWidth = 1.0
        badge.position = CGPoint(x: width / 2 - badgeW / 2 - 12, y: 0)
        badge.zPosition = 1
        card.addChild(badge)

        let badgeLabel = SKLabelNode(fontNamed: Theme.Font.display)
        badgeLabel.text = "COMING SOON"
        badgeLabel.fontSize = 8.5
        badgeLabel.fontColor = UIArt.Ink.cream
        badgeLabel.verticalAlignmentMode = .center
        badgeLabel.position = .zero
        badgeLabel.zPosition = 2
        badge.addChild(badgeLabel)
    }
}
