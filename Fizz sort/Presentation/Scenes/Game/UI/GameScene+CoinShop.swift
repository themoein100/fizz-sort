//
//  GameScene+CoinShop.swift
//  Fizz sort
//

import SpriteKit
import UIKit

extension GameScene {

    static let coinCardName = "coinCardOverlay"

    // MARK: - Out of coins

    /// The card a player meets when they press a button they cannot pay for.
    ///
    /// A toast used to say "need 8 coins" and vanish, which answered the wrong
    /// question: the player already knows they are short, what they want is a
    /// way out of it. So this borrows the pause card's panel and offers one —
    /// a video for coins — and says plainly where coins come from otherwise.
    func showNeedCoinsCard(for purchase: PurchasableAction) {
        guard childNode(withName: Self.coinCardName) == nil else { return }
        GameAnalytics.shared.coinsShort(for: purchase)

        let overlay = SKNode()
        overlay.name = Self.coinCardName
        overlay.zPosition = 1200
        addChild(overlay)

        let dimmer = SKSpriteNode(color: SKColor(white: 0, alpha: 0.55), size: size)
        dimmer.position = CGPoint(x: size.width / 2, y: size.height / 2)
        overlay.addChild(dimmer)

        let panelWidth = min(size.width * 0.84, 320)
        let panel = SKSpriteNode(imageNamed: UIArt.panel)
        panel.name = "coinCard"
        panel.size = CGSize(width: panelWidth, height: panelWidth)
        panel.position = CGPoint(x: size.width / 2, y: size.height / 2)
        overlay.addChild(panel)

        coinCardButtons = []

        let closeDiameter = min(panelWidth * 0.13, 38)
        let closeButton = ButtonNode(face: .art(UIArt.close), diameter: closeDiameter) { [weak self] in
            self?.dismissNeedCoinsCard()
        }
        closeButton.position = CGPoint(x: panelWidth * 0.37, y: panelWidth * 0.37)
        closeButton.zPosition = 10
        panel.addChild(closeButton)
        coinCardButtons.append(closeButton)

        let title = SKLabelNode(fontNamed: Theme.Font.display)
        title.text = "NOT ENOUGH COINS"
        title.fontSize = min(19, panelWidth * 0.065)
        title.fontColor = UIArt.Ink.cream
        title.verticalAlignmentMode = .center
        title.position = CGPoint(x: 0, y: panelWidth * 0.29)
        title.zPosition = 1
        panel.addChild(title)

        // The exact arithmetic, so there is nothing left to work out: what it
        // costs, what you have, and therefore how short you are.
        let coins = EconomyStore.shared.coins
        let priceSize = min(13, panelWidth * 0.044)

        let costRow = UIArt.coinAmount("\(purchase.title)  \(purchase.cost)", fontSize: priceSize)
        costRow.position = CGPoint(x: 0, y: panelWidth * 0.20)
        costRow.zPosition = 1
        panel.addChild(costRow)

        let purseRow = UIArt.coinAmount("you have  \(coins)",
                                        fontSize: priceSize * 0.85,
                                        color: UIArt.Ink.cream.withAlphaComponent(0.75))
        purseRow.position = CGPoint(x: 0, y: panelWidth * 0.145)
        purseRow.zPosition = 1
        panel.addChild(purseRow)

        let explain = SKLabelNode(fontNamed: Theme.Font.body)
        explain.text = "\(purchase.title.capitalized) \(purchase.explanation)."
        explain.fontSize = min(11, panelWidth * 0.037)
        explain.fontColor = UIArt.Ink.cream.withAlphaComponent(0.72)
        explain.verticalAlignmentMode = .center
        explain.position = CGPoint(x: 0, y: panelWidth * 0.085)
        explain.zPosition = 1
        panel.addChild(explain)

        addOfferSection(to: panel, panelWidth: panelWidth)

        overlay.alpha = 0
        panel.setScale(0.78)
        overlay.run(.fadeIn(withDuration: 0.18))
        panel.run(.scale(to: 1.0, duration: 0.22))
        notificationHaptics.notificationOccurred(.warning)
    }

    /// The bottom half of the card: how to get coins.
    ///
    /// With a video ready that is one button. Without one — a Release build,
    /// or a load that has not landed — the card says so rather than dangling a
    /// button that would do nothing, and points at the way coins are always
    /// earned instead.
    private func addOfferSection(to panel: SKSpriteNode, panelWidth: CGFloat) {
        let ads = AdsService.shared

        let lines: [String]
        let showButton: Bool

        if !ads.isEnabled {
            lines = ["Coins come from finishing levels —",
                     "the better the stars, the bigger the purse."]
            showButton = false
        } else if ads.isRewardedAdReady {
            lines = ["Watch a short video for +\(AdReward.coins) coins",
                     "Get coins instantly for Undo, Hint & +Bottle!"]
            showButton = true
        } else {
            lines = ["Preparing video... please wait.",
                     "Win levels with 3 ★ to earn coins."]
            showButton = false
            ads.preloadRewardedAd()
        }

        for (index, text) in lines.enumerated() {
            let line = SKLabelNode(fontNamed: Theme.Font.body)
            line.text = text
            line.fontSize = min(11, panelWidth * 0.037)
            line.fontColor = UIArt.Ink.cream.withAlphaComponent(0.80)
            line.verticalAlignmentMode = .center
            line.position = CGPoint(x: 0, y: panelWidth * (-0.01 - 0.048 * CGFloat(index)))
            line.zPosition = 1
            panel.addChild(line)
        }

        guard showButton else { return }

        let diameter = min(panelWidth * 0.19, 58)
        let watchButton = ButtonNode(face: .art(UIArt.gift),
                                     caption: "+\(AdReward.coins) COINS",
                                     diameter: diameter) { [weak self] in
            self?.watchAdForCoins()
        }
        watchButton.position = CGPoint(x: 0, y: -panelWidth * 0.20)
        watchButton.zPosition = 5
        panel.addChild(watchButton)
        coinCardButtons.append(watchButton)
    }

    /// Plays the rewarded video and pays out when it is earned.
    private func watchAdForCoins() {
        AdsService.shared.showRewardedAd(
            onReward: {
                EconomyStore.shared.recordRewardedAdWatched()
            },
            onFinish: { [weak self] played in
                guard let self else { return }
                self.dismissNeedCoinsCard()
                if played {
                    // Coins fly from screen centre into the coin pill; the pill
                    // counter refreshes once the last coin arrives.
                    self.animateCoinReward(amount: AdReward.coins)
                } else {
                    self.refreshHUD()
                    self.showToast("Video unavailable right now")
                }
            })
    }

    func dismissNeedCoinsCard() {
        coinCardButtons = []
        guard let overlay = childNode(withName: Self.coinCardName) else { return }
        overlay.run(.sequence([.fadeOut(withDuration: 0.15), .removeFromParent()]))
    }

    /// Routes a touch inside the out-of-coins card. Returns false when the card
    /// is not open, so the caller can carry on with the board.
    func handleCoinCardTouch(_ touch: UITouch) -> Bool {
        guard let overlay = childNode(withName: Self.coinCardName),
              let panel = overlay.childNode(withName: "coinCard")
        else { return false }

        let point = touch.location(in: panel)
        for button in coinCardButtons where button.contains(scenePoint: point) {
            button.flash()
            button.action()
            return true
        }

        dismissNeedCoinsCard()
        return true
    }
}
