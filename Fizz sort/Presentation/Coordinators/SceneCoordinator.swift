//
//  SceneCoordinator.swift
//  Fizz sort
//
//  Created by Moein on 27/08/2026.
//

import SpriteKit
import UIKit

/// Centralized navigation coordinator for managing SpriteKit scene presentations,
/// standardizing transition animations, and handling state handoff between screens.
@MainActor
final class SceneCoordinator {
    static let shared = SceneCoordinator()

    private weak var currentView: SKView?

    private init() {}

    func attach(to view: SKView) {
        self.currentView = view
    }

    // MARK: - Scene Presentations

    func presentSplash(in view: SKView? = nil) {
        guard let skView = view ?? currentView else { return }
        let scene = SplashScene(size: skView.bounds.size)
        scene.scaleMode = .resizeFill
        skView.presentScene(scene)
    }

    func presentHome(in view: SKView? = nil,
                     mode: GameMode = .classic,
                     selectedTab: HomeScene.Tab = .play,
                     transition: SKTransition? = nil) {
        guard let skView = view ?? currentView else { return }
        let scene = HomeScene(size: skView.bounds.size)
        scene.scaleMode = .resizeFill
        scene.selectedMode = mode
        scene.selectedTab = selectedTab

        let trans = transition ?? SKTransition.fade(with: Theme.backgroundTop, duration: 0.35)
        skView.presentScene(scene, transition: trans)
    }

    func presentGame(in view: SKView? = nil,
                     mode: GameMode = .classic,
                     levelNumber: Int,
                     masterChapter: Int? = nil,
                     masterLevel: Int? = nil,
                     transition: SKTransition? = nil) {
        guard let skView = view ?? currentView else { return }
        let scene = GameScene(size: skView.bounds.size)
        scene.scaleMode = .resizeFill
        scene.gameMode = mode
        scene.startingLevel = levelNumber
        scene.masterChapter = masterChapter
        scene.masterLevel = masterLevel

        let trans = transition ?? SKTransition.fade(with: Theme.backgroundTop, duration: 0.30)
        skView.presentScene(scene, transition: trans)
    }

    func presentLevelSelect(in view: SKView? = nil,
                            mode: GameMode = .classic,
                            transition: SKTransition? = nil) {
        guard let skView = view ?? currentView else { return }
        let scene = LevelSelectScene(size: skView.bounds.size)
        scene.scaleMode = .resizeFill
        scene.gameMode = mode

        let trans = transition ?? SKTransition.push(with: .left, duration: 0.28)
        skView.presentScene(scene, transition: trans)
    }
}
