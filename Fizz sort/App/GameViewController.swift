//
//  GameViewController.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import UIKit
import SpriteKit

class GameViewController: UIViewController {

    private var skView: SKView { view as! SKView }

    override func viewDidLoad() {
        super.viewDidLoad()

        skView.ignoresSiblingOrder = true
        skView.shouldCullNonVisibleNodes = true
        skView.preferredFramesPerSecond = 120
        skView.showsFPS = false
        skView.showsNodeCount = false

        SceneCoordinator.shared.attach(to: skView)

        // Authenticate with Apple Game Center on app launch
        GameCenterManager.shared.authenticateLocalPlayer(presentingVC: self)

        // Two triggers, because either one alone leaves a gap: the notification
        // covers a first launch, where the answer only arrives once the Worker
        // has replied, and becoming active covers every later launch, where the
        // cached config already knows the answer before the network does.
        for name in [Notification.Name.remoteConfigDidChange, UIApplication.didBecomeActiveNotification] {
            NotificationCenter.default.addObserver(
                forName: name, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    AppUpdatePrompt.presentIfNeeded(from: self)
                }
            }
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        // The scene is built in code rather than loaded from a .sks file: its
        // whole layout is driven by the real view size, so it is created here,
        // once that size is actually known.
        guard skView.scene == nil else { return }
        SceneCoordinator.shared.presentSplash(in: skView)
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        .portrait
    }

    override var prefersStatusBarHidden: Bool {
        true
    }
}
