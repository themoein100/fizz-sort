//
//  HomeScene+Shop.swift
//  Fizz sort
//
//  Created by Moein on 06/09/2026.
//

import SpriteKit
import StoreKit

extension HomeScene {

    static let shopOverlayName = "shopModalOverlay"

    // MARK: - Shop Modal Presentation

    /// Purchases are not live in this release. Keep every shop entry point on
    /// the same honest "Coming Soon" state rather than exposing StoreKit UI or
    /// placeholder prices that a player could mistake for purchasable items.
    func showShopModal() {
        GameAnalytics.shared.shopOpened()
        showShopComingSoonDialog()
    }

    /// The future StoreKit catalogue, retained here for when purchases are
    /// enabled in a later release. It deliberately has no live entry point.
    private func showStoreCataloguePreview() {
        guard childNode(withName: Self.shopOverlayName) == nil else { return }

        UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred()

        let overlay = SKNode()
        overlay.name = Self.shopOverlayName
        overlay.zPosition = 1000
        addChild(overlay)

        // 1. Dark Dimmer Scrim
        let dimmer = SKShapeNode(rectOf: size)
        dimmer.fillColor = SKColor.black.withAlphaComponent(0.75)
        dimmer.strokeColor = .clear
        dimmer.position = CGPoint(x: size.width / 2, y: size.height / 2)
        dimmer.zPosition = 0
        overlay.addChild(dimmer)

        // 2. Main Shop Panel Card
        let panelW = min(size.width - 24, 380)
        let panelH = min(size.height - 80, 560)
        let panel = SKShapeNode(rectOf: CGSize(width: panelW, height: panelH), cornerRadius: 22)
        panel.name = "shopCardPanel"
        panel.fillColor = SKColor(red: 0.04, green: 0.14, blue: 0.22, alpha: 0.98)
        panel.strokeColor = UIArt.Ink.gold
        panel.lineWidth = 2.4
        panel.position = CGPoint(x: size.width / 2, y: size.height / 2)
        panel.zPosition = 1
        overlay.addChild(panel)

        // Gold Trim Border
        let innerTrim = SKShapeNode(rectOf: CGSize(width: panelW - 8, height: panelH - 8), cornerRadius: 18)
        innerTrim.fillColor = .clear
        innerTrim.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.40)
        innerTrim.lineWidth = 1.0
        innerTrim.zPosition = 1
        panel.addChild(innerTrim)

        // 3. Header: Title, Coin Balance, and Close Button
        let headerY = panelH / 2 - 28.0

        let titleLabel = SKLabelNode(fontNamed: Theme.Font.display)
        titleLabel.text = "🛍️ ALCHEMY SHOP"
        titleLabel.fontSize = min(20, panelW * 0.058)
        titleLabel.fontColor = UIArt.Ink.gold
        titleLabel.verticalAlignmentMode = .center
        titleLabel.position = CGPoint(x: -panelW / 2 + 20 + titleLabel.frame.width / 2, y: headerY)
        titleLabel.zPosition = 2
        panel.addChild(titleLabel)

        // Live Coin Balance Pill
        let coins = EconomyStore.shared.coins
        let coinPill = UIArt.coinAmount("\(coins)", fontSize: 13, color: UIArt.Ink.gold)
        coinPill.position = CGPoint(x: panelW / 2 - 76, y: headerY)
        coinPill.zPosition = 2
        panel.addChild(coinPill)

        // Close Button
        let closeBtn = ButtonNode(face: .art(UIArt.close), diameter: 32) { [weak self] in
            self?.dismissShopModal()
        }
        closeBtn.name = "shopCloseButton"
        closeBtn.position = CGPoint(x: panelW / 2 - 26, y: headerY)
        closeBtn.zPosition = 5
        panel.addChild(closeBtn)

        // Subtitle
        let subtitle = SKLabelNode(fontNamed: Theme.Font.body)
        subtitle.text = "Unlock chapters, extra moves & special features"
        subtitle.fontSize = min(11, panelW * 0.033)
        subtitle.fontColor = UIArt.Ink.cream.withAlphaComponent(0.75)
        subtitle.position = CGPoint(x: 0, y: headerY - 26)
        subtitle.zPosition = 2
        panel.addChild(subtitle)

        // 4. Shop Items
        buildShopItems(in: panel, panelW: panelW, startY: headerY - 58)

        // 5. Restore Purchases Button at bottom
        let restoreBtn = ButtonNode(face: .symbol("arrow.clockwise"),
                                    caption: "RESTORE PURCHASES",
                                    diameter: 32) { [weak self] in
            self?.restorePurchasesAction()
        }
        restoreBtn.name = "shopRestoreBtn"
        restoreBtn.position = CGPoint(x: 0, y: -panelH / 2 + 32)
        restoreBtn.zPosition = 5
        panel.addChild(restoreBtn)

        overlay.alpha = 0
        panel.setScale(0.85)
        overlay.run(.fadeIn(withDuration: 0.18))
        panel.run(.scale(to: 1.0, duration: 0.22))
    }

    private func buildShopItems(in panel: SKNode, panelW: CGFloat, startY: CGFloat) {
        let store = StoreKitService.shared

        struct ItemSpec {
            let id: String
            let title: String
            let subtitle: String
            let icon: String
            let priceFallback: String
            let badge: String?
            let isNoAds: Bool
        }

        let specs: [ItemSpec] = [
            ItemSpec(id: StoreKitService.ProductID.coins100,
                     title: "100 COINS",
                     subtitle: "Pouch of Coins for hints & undos",
                     icon: "🪙",
                     priceFallback: "$0.99",
                     badge: nil,
                     isNoAds: false),
            ItemSpec(id: StoreKitService.ProductID.coins500,
                     title: "500 COINS",
                     subtitle: "Unlock 5 Chapters or endless hints",
                     icon: "💰",
                     priceFallback: "$2.99",
                     badge: "★ POPULAR",
                     isNoAds: false),
            ItemSpec(id: StoreKitService.ProductID.coins1500,
                     title: "1500 COINS",
                     subtitle: "Massive treasury & full freedom",
                     icon: "👑",
                     priceFallback: "$6.99",
                     badge: "BEST VALUE",
                     isNoAds: false),
            ItemSpec(id: StoreKitService.ProductID.noAds,
                     title: "REMOVE ADS",
                     subtitle: "Permanent Ad-Free Experience",
                     icon: "🚫",
                     priceFallback: "$1.99",
                     badge: nil,
                     isNoAds: true)
        ]

        let itemW = panelW - 28
        let itemH: CGFloat = 64
        let itemGap: CGFloat = 10

        for (i, spec) in specs.enumerated() {
            let itemY = startY - CGFloat(i) * (itemH + itemGap) - itemH / 2

            let itemCard = SKShapeNode(rectOf: CGSize(width: itemW, height: itemH), cornerRadius: 14)
            itemCard.name = "shop_item_\(spec.id)"
            itemCard.fillColor = SKColor(red: 0.03, green: 0.18, blue: 0.28, alpha: 0.90)
            itemCard.strokeColor = spec.badge != nil ? UIArt.Ink.gold : Theme.aqua.withAlphaComponent(0.45)
            itemCard.lineWidth = spec.badge != nil ? 1.6 : 1.0
            itemCard.position = CGPoint(x: 0, y: itemY)
            itemCard.zPosition = 2
            panel.addChild(itemCard)

            // Icon
            let iconLabel = SKLabelNode(fontNamed: Theme.Font.display)
            iconLabel.text = spec.icon
            iconLabel.fontSize = 24
            iconLabel.verticalAlignmentMode = .center
            iconLabel.position = CGPoint(x: -itemW / 2 + 28, y: 0)
            iconLabel.zPosition = 1
            itemCard.addChild(iconLabel)

            // Title & Subtitle
            let title = SKLabelNode(fontNamed: Theme.Font.display)
            title.text = spec.title
            title.fontSize = 13.5
            title.fontColor = spec.isNoAds ? Theme.star : UIArt.Ink.cream
            title.horizontalAlignmentMode = .left
            title.verticalAlignmentMode = .center
            title.position = CGPoint(x: -itemW / 2 + 54, y: 10)
            title.zPosition = 1
            itemCard.addChild(title)

            let desc = SKLabelNode(fontNamed: Theme.Font.body)
            desc.text = spec.subtitle
            desc.fontSize = 9.5
            desc.fontColor = UIArt.Ink.cream.withAlphaComponent(0.70)
            desc.horizontalAlignmentMode = .left
            desc.verticalAlignmentMode = .center
            desc.position = CGPoint(x: -itemW / 2 + 54, y: -10)
            desc.zPosition = 1
            itemCard.addChild(desc)

            // Badge if any
            if let badgeText = spec.badge {
                let badge = SKShapeNode(rectOf: CGSize(width: 74, height: 16), cornerRadius: 8)
                badge.fillColor = SKColor(red: 0.85, green: 0.65, blue: 0.15, alpha: 0.95)
                badge.strokeColor = .clear
                badge.position = CGPoint(x: itemW / 2 - 128, y: 16)
                badge.zPosition = 2
                itemCard.addChild(badge)

                let badgeLabel = SKLabelNode(fontNamed: Theme.Font.display)
                badgeLabel.text = badgeText
                badgeLabel.fontSize = 8.0
                badgeLabel.fontColor = Theme.ink
                badgeLabel.verticalAlignmentMode = .center
                badgeLabel.horizontalAlignmentMode = .center
                badge.addChild(badgeLabel)
            }

            // Price / Buy Button
            let product = store.products.first(where: { $0.id == spec.id })
            let priceString = product?.displayPrice ?? spec.priceFallback

            let isOwned = spec.isNoAds && store.isNoAdsPurchased

            let buyBtn = SKShapeNode(rectOf: CGSize(width: 86, height: 32), cornerRadius: 16)
            buyBtn.name = "buy_btn_\(spec.id)"
            if isOwned {
                buyBtn.fillColor = Theme.surface
                buyBtn.strokeColor = .gray
            } else {
                buyBtn.fillColor = Theme.aqua.withAlphaComponent(0.85)
                buyBtn.strokeColor = UIArt.Ink.gold
            }
            buyBtn.lineWidth = 1.0
            buyBtn.position = CGPoint(x: itemW / 2 - 54, y: 0)
            buyBtn.zPosition = 3
            itemCard.addChild(buyBtn)

            let priceLabel = SKLabelNode(fontNamed: Theme.Font.display)
            priceLabel.name = "buy_label_\(spec.id)"
            if isOwned {
                priceLabel.text = "OWNED"
                priceLabel.fontSize = 11.5
                priceLabel.fontColor = .lightGray
            } else {
                priceLabel.text = priceString
                priceLabel.fontSize = 11.5
                priceLabel.fontColor = UIArt.Ink.cream
            }
            priceLabel.verticalAlignmentMode = .center
            priceLabel.horizontalAlignmentMode = .center
            buyBtn.addChild(priceLabel)
        }
    }

    // MARK: - Shop Coming Soon Dialog

    static let shopComingSoonOverlayName = "shopComingSoonOverlay"

    func showShopComingSoonDialog() {
        guard childNode(withName: Self.shopComingSoonOverlayName) == nil else { return }

        UIImpactFeedbackGenerator(style: .medium).fizzImpactOccurred()

        let overlay = SKNode()
        overlay.name = Self.shopComingSoonOverlayName
        overlay.zPosition = 1100
        addChild(overlay)

        // 1. Dimmer Scrim
        let dimmer = SKShapeNode(rectOf: size)
        dimmer.fillColor = SKColor.black.withAlphaComponent(0.72)
        dimmer.strokeColor = .clear
        dimmer.position = CGPoint(x: size.width / 2, y: size.height / 2)
        dimmer.zPosition = 0
        overlay.addChild(dimmer)

        // 2. Dialog Panel
        let panelW = min(size.width - 40, 340)
        let panelH: CGFloat = 330
        let panel = SKShapeNode(rectOf: CGSize(width: panelW, height: panelH), cornerRadius: 22)
        panel.name = "shopComingSoonPanel"
        panel.fillColor = SKColor(red: 0.04, green: 0.14, blue: 0.22, alpha: 0.98)
        panel.strokeColor = UIArt.Ink.gold
        panel.lineWidth = 2.0
        panel.position = CGPoint(x: size.width / 2, y: size.height / 2)
        panel.zPosition = 1
        overlay.addChild(panel)

        // Inner gold trim
        let trim = SKShapeNode(rectOf: CGSize(width: panelW - 8, height: panelH - 8), cornerRadius: 18)
        trim.fillColor = .clear
        trim.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.35)
        trim.lineWidth = 1.0
        panel.addChild(trim)

        // Close button
        let closeBtn = ButtonNode(face: .art(UIArt.close), diameter: 30) { [weak self] in
            self?.dismissShopComingSoonDialog()
        }
        closeBtn.name = "comingSoonCloseBtn"
        closeBtn.position = CGPoint(x: panelW / 2 - 24, y: panelH / 2 - 24)
        closeBtn.zPosition = 5
        panel.addChild(closeBtn)

        // Icon
        let iconLabel = SKLabelNode(fontNamed: Theme.Font.display)
        iconLabel.text = "🛍️"
        iconLabel.fontSize = 42
        iconLabel.verticalAlignmentMode = .center
        iconLabel.position = CGPoint(x: 0, y: panelH / 2 - 62)
        iconLabel.zPosition = 2
        panel.addChild(iconLabel)

        // Title
        let title = SKLabelNode(fontNamed: Theme.Font.display)
        title.text = "ALCHEMY SHOP"
        title.fontSize = 18
        title.fontColor = UIArt.Ink.gold
        title.verticalAlignmentMode = .center
        title.position = CGPoint(x: 0, y: panelH / 2 - 100)
        title.zPosition = 2
        panel.addChild(title)

        // Badge
        let badge = SKShapeNode(rectOf: CGSize(width: 116, height: 22), cornerRadius: 11)
        badge.fillColor = Theme.aqua.withAlphaComponent(0.85)
        badge.strokeColor = UIArt.Ink.gold.withAlphaComponent(0.60)
        badge.lineWidth = 1.0
        badge.position = CGPoint(x: 0, y: panelH / 2 - 128)
        badge.zPosition = 2
        panel.addChild(badge)

        let badgeLabel = SKLabelNode(fontNamed: Theme.Font.display)
        badgeLabel.text = "COMING SOON"
        badgeLabel.fontSize = 9.5
        badgeLabel.fontColor = UIArt.Ink.cream
        badgeLabel.verticalAlignmentMode = .center
        badge.addChild(badgeLabel)

        // Info message lines
        let msgLines = [
            "The Alchemy Store will open in the next update!",
            "Earn coins by finishing levels with 3 stars",
            "(up to 25 coins awarded per level).",
            "Use your coins for Undos, Hints & Chapters!"
        ]
        for (i, line) in msgLines.enumerated() {
            let label = SKLabelNode(fontNamed: Theme.Font.body)
            label.text = line
            label.fontSize = 11
            label.fontColor = UIArt.Ink.cream.withAlphaComponent(0.85)
            label.verticalAlignmentMode = .center
            label.position = CGPoint(x: 0, y: panelH / 2 - 164 - CGFloat(i * 18))
            label.zPosition = 2
            panel.addChild(label)
        }

        // Action Button: "UNDERSTOOD"
        let gotItBtn = SKShapeNode(rectOf: CGSize(width: 140, height: 38), cornerRadius: 19)
        gotItBtn.name = "comingSoonGotItBtn"
        gotItBtn.fillColor = Theme.aqua.withAlphaComponent(0.90)
        gotItBtn.strokeColor = UIArt.Ink.gold
        gotItBtn.lineWidth = 1.2
        gotItBtn.position = CGPoint(x: 0, y: -panelH / 2 + 34)
        gotItBtn.zPosition = 3
        panel.addChild(gotItBtn)

        let gotItLabel = SKLabelNode(fontNamed: Theme.Font.display)
        gotItLabel.text = "UNDERSTOOD"
        gotItLabel.fontSize = 12
        gotItLabel.fontColor = UIArt.Ink.cream
        gotItLabel.verticalAlignmentMode = .center
        gotItBtn.addChild(gotItLabel)

        overlay.alpha = 0
        panel.setScale(0.85)
        overlay.run(.fadeIn(withDuration: 0.16))
        panel.run(.scale(to: 1.0, duration: 0.20))
    }

    func dismissShopComingSoonDialog() {
        guard let overlay = childNode(withName: Self.shopComingSoonOverlayName) else { return }
        overlay.name = nil
        overlay.run(.sequence([
            .fadeOut(withDuration: 0.14),
            .removeFromParent()
        ]))
    }

    func dismissShopModal() {
        guard let overlay = childNode(withName: Self.shopOverlayName) else { return }
        overlay.name = nil
        overlay.run(.sequence([
            .fadeOut(withDuration: 0.16),
            .removeFromParent()
        ]))
    }

    func handleShopTouch(_ touch: UITouch) -> Bool {
        // 1. Handle Shop Coming Soon Dialog
        if let comingSoonOverlay = childNode(withName: Self.shopComingSoonOverlayName),
           let panel = comingSoonOverlay.childNode(withName: "shopComingSoonPanel") {
            let ptInPanel = touch.location(in: panel)
            if let closeBtn = panel.childNode(withName: "comingSoonCloseBtn") as? ButtonNode,
               closeBtn.contains(scenePoint: ptInPanel) {
                closeBtn.flash()
                closeBtn.action()
                return true
            }
            if let gotItBtn = panel.childNode(withName: "comingSoonGotItBtn") as? SKShapeNode {
                if gotItBtn.contains(ptInPanel) {
                    UIImpactFeedbackGenerator(style: .light).fizzImpactOccurred()
                    dismissShopComingSoonDialog()
                    return true
                }
            }
            if !panel.contains(ptInPanel) {
                dismissShopComingSoonDialog()
                return true
            }
            return true
        }

        // 2. Handle Shop Modal
        guard let overlay = childNode(withName: Self.shopOverlayName),
              let panel = overlay.childNode(withName: "shopCardPanel") else {
            return false
        }

        let ptInPanel = touch.location(in: panel)

        // Close button
        if let closeBtn = panel.childNode(withName: "shopCloseButton") as? ButtonNode,
           closeBtn.contains(scenePoint: ptInPanel) {
            closeBtn.flash()
            closeBtn.action()
            return true
        }

        // Restore button
        if let restoreBtn = panel.childNode(withName: "shopRestoreBtn") as? ButtonNode,
           restoreBtn.contains(scenePoint: ptInPanel) {
            restoreBtn.flash()
            restoreBtn.action()
            return true
        }

        // Buy buttons
        for id in StoreKitService.ProductID.all {
            if let itemCard = panel.childNode(withName: "shop_item_\(id)"),
               let buyBtn = itemCard.childNode(withName: "buy_btn_\(id)") as? SKShapeNode {
                let ptInItem = touch.location(in: itemCard)
                if buyBtn.contains(ptInItem) {
                    buyBtn.run(SKAction.sequence([
                        .scale(to: 0.88, duration: 0.06),
                        .scale(to: 1.0, duration: 0.08)
                    ]))
                    triggerPurchase(productId: id)
                    return true
                }
            }
        }

        // Tap outside panel to dismiss
        if !panel.contains(ptInPanel) {
            dismissShopModal()
            return true
        }

        return true
    }

    private func triggerPurchase(productId: String) {
        if let product = StoreKitService.shared.products.first(where: { $0.id == productId }) {
            Task { @MainActor in
                do {
                    let success = try await StoreKitService.shared.purchase(product)
                    if success {
                        self.showToast("🎉 Purchase successful! Thank you!")
                        self.dismissShopModal()
                        self.invalidate(.play, .worlds, .stats)
                    }
                } catch {
                    self.showToast("Purchase canceled or failed")
                }
            }
            return
        }

        Task { @MainActor in
            await StoreKitService.shared.fetchProducts()
            if let product = StoreKitService.shared.products.first(where: { $0.id == productId }) {
                do {
                    let success = try await StoreKitService.shared.purchase(product)
                    if success {
                        self.showToast("🎉 Purchase successful! Thank you!")
                        self.dismissShopModal()
                        self.invalidate(.play, .worlds, .stats)
                    }
                } catch {
                    self.showToast("Purchase canceled or failed")
                }
            } else {
                self.showToast("🛍️ Shop items coming in next update!")
            }
        }
    }

    private func restorePurchasesAction() {
        Task { @MainActor in
            do {
                try await StoreKitService.shared.restorePurchases()
                self.showToast("Purchases restored successfully!")
                self.dismissShopModal()
                self.invalidate(.play, .worlds, .stats)
            } catch {
                self.showToast("No purchases found to restore")
            }
        }
    }

    // MARK: - Toast Notification

    func showToast(_ message: String) {
        childNode(withName: "floating_toast_node")?.removeFromParent()

        let toast = SKNode()
        toast.name = "floating_toast_node"
        toast.position = CGPoint(x: size.width / 2, y: safeTop - 24)
        toast.zPosition = 2000

        let label = SKLabelNode(fontNamed: Theme.Font.display)
        label.text = message
        label.fontSize = 13.5
        label.fontColor = UIArt.Ink.cream
        label.verticalAlignmentMode = .center

        let pillW = max(180, label.frame.width + 36)
        let pillH: CGFloat = 36
        let bg = SKShapeNode(rectOf: CGSize(width: pillW, height: pillH), cornerRadius: 18)
        bg.fillColor = SKColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 0.95)
        bg.strokeColor = UIArt.Ink.gold
        bg.lineWidth = 1.5
        toast.addChild(bg)
        toast.addChild(label)

        toast.alpha = 0
        toast.setScale(0.8)
        addChild(toast)

        let appear = SKAction.group([
            .fadeIn(withDuration: 0.18),
            .scale(to: 1.0, duration: 0.18)
        ])
        let stay = SKAction.wait(forDuration: 2.2)
        let disappear = SKAction.group([
            .fadeOut(withDuration: 0.24),
            .moveBy(x: 0, y: 15, duration: 0.24)
        ])
        toast.run(.sequence([appear, stay, disappear, .removeFromParent()]))
    }
}
