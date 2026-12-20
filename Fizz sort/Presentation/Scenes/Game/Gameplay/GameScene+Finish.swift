//
//  GameScene+Finish.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension GameScene {

    // MARK: - Finishing

    func finishLevel() {
        let stars = session.stars
        let isMaster = masterChapter != nil
        let previousStars: Int

        if let ch = masterChapter {
            let lvl = masterLevel ?? session.level.number
            previousStars = ProgressStore.shared.masterStars(forLevel: lvl, chapter: ch)
            ProgressStore.shared.recordMasterCompletion(level: lvl, stars: stars, chapter: ch)
        } else {
            previousStars = ProgressStore.shared.stars(forLevel: session.level.number, mode: gameMode)
            ProgressStore.shared.recordCompletion(level: session.level.number, stars: stars, mode: gameMode)
        }

        // Economy: reward only new or improved records; Master rewards more.
        let reward = EconomyStore.shared.recordWin(isMaster: isMaster,
                                                   previousStars: previousStars,
                                                   stars: stars)
        GameAnalytics.shared.levelWon(session: session, isFirstWin: previousStars == 0)
        GameAnalytics.shared.coinsEarned(reward.coinsEarned, from: "level_win")

        // Ads: every 3 level wins trigger an interstitial ad
        AdsService.shared.recordLevelWin()

        AudioService.shared.play(.celebrate)
        notificationHaptics.fizzNotificationOccurred(.success)
        clearHint()

        // Each filled bottle pops in turn, hero vessels last on a hero level.
        let order = bottles
            .filter { !session.board[$0.index].isEmpty }
            .sorted { lhs, rhs in
                let lhsIsHero = session.level.heroIndices.contains(lhs.index)
                let rhsIsHero = session.level.heroIndices.contains(rhs.index)
                if !lhsIsHero && rhsIsHero { return true }
                return false
            }
        for (position, bottle) in order.enumerated() {
            bottle.run(.sequence([
                .wait(forDuration: Double(position) * 0.04),
                .run { bottle.playCompleted() }
            ]))
        }

        // The bottle that finished the level is still being sealed — sparks
        // winding up it, cork dropping in.
        let sealRemaining = max(0, (bottles.map(\.sealEndsAt).max() ?? 0) - CACurrentMediaTime())
        let popSweep = Double(order.count) * 0.04 + 0.18

        run(.sequence([
            .wait(forDuration: max(popSweep, sealRemaining + 0.08)),
            .run { [weak self] in self?.showWinOverlay(stars: stars, reward: reward) }
        ]))
    }

    private func showWinOverlay(stars: Int, reward: (coinsEarned: Int, heartEarned: Bool)) {
        let finished = session.level.masterLevelInChapter ?? masterLevel ?? (((session.level.number - 1) % MasterLevelGenerator.levelsPerChapter) + 1)
        let celebration = WinCelebration(
            size: size,
            level: finished,
            moves: session.totalMoves,
            par: session.parMoves,
            penalty: session.penaltyMoves,
            rank: WinCelebration.Rank(stars: stars),
            coinsEarned: reward.coinsEarned,
            heartEarned: reward.heartEarned,
            onNext: { [weak self] in
                guard let self else { return }
                self.childNode(withName: "winOverlay")?.removeFromParent()
                self.handleWinAction {
                    self.advanceToNextLevel(finishedLevel: finished)
                }
            },
            onRetry: { [weak self] in
                guard let self else { return }
                self.childNode(withName: "winOverlay")?.removeFromParent()
                self.handleWinAction {
                    self.loadLevel(finished)
                }
            },
            onMap: { [weak self] in
                guard let self else { return }
                self.childNode(withName: "winOverlay")?.removeFromParent()
                self.handleWinAction {
                    self.showLevelMap()
                }
            })
        celebration.name = "winOverlay"
        addChild(celebration)
    }

    private func handleWinAction(_ action: @escaping () -> Void) {
        if AdsService.shared.shouldShowInterstitialAfterWin {
            AdsService.shared.showInterstitialIfReady(onFinish: action)
        } else {
            action()
        }
    }

    private func advanceToNextLevel(finishedLevel: Int) {
        if masterChapter != nil {
            let nextLevel = finishedLevel + 1
            masterLevel = nextLevel
            loadLevel(nextLevel)
        } else {
            startingLevel = finishedLevel + 1
            loadLevel(finishedLevel + 1)
        }
    }
}
