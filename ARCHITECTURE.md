# Architecture

Source lives under `Fizz sort/`, strictly grouped by architectural layer:

```
App            App lifecycle, window, root controller, coordinator bootstrap
Presentation   Scenes, Coordinators, Components, Art & Design Systems
Services       Persistence, Actor Level Prefetcher, Audio, Game Center, Networking,
               Ads, Purchases, Remote Config, Push Notifications
Domain         Pure Models, Protocols, Rules, Solvers, Game Sessions
Support        Leaf utilities, SVG parser, PRNG, Haptics
```

Imports strictly go down that list and never back up. The rules, generator and solver do no
rendering, so `Tools/regenerate_par_table.sh` can compile them into a command-line tool on their own.

---

## Clean Architectural Folder Structure

```
Fizz sort/
├── App/
│   ├── AppDelegate.swift
│   ├── SceneDelegate.swift
│   └── GameViewController.swift
│
├── Domain/
│   ├── Models/
│   │   ├── Board.swift
│   │   ├── GameMode.swift
│   │   ├── Level.swift
│   │   └── SodaColor.swift
│   ├── Protocols/
│   │   └── ParResolving.swift
│   ├── Rules/
│   │   ├── LevelGenerator.swift
│   │   ├── MasterLevelGenerator.swift
│   │   ├── ParIndex.swift
│   │   ├── ParTable.swift
│   │   └── Solver.swift
│   └── Session/
│       └── GameSession.swift
│
├── Services/
│   ├── Ads/
│   │   ├── AdUnits.swift
│   │   └── AdsService.swift
│   ├── Analytics/
│   │   └── GameAnalytics.swift   (Firebase Analytics; every event name lives here)
│   ├── Audio/
│   │   └── AudioService.swift
│   ├── GameCenter/
│   │   └── GameCenterManager.swift
│   ├── Generation/
│   │   └── LevelPrefetcher.swift
│   ├── Logging/
│   │   └── Logger.swift
│   ├── Networking/
│   │   └── IconShapeService.swift
│   ├── Notifications/
│   │   └── PushNotificationManager.swift
│   ├── Persistence/
│   │   ├── EconomyStore.swift
│   │   └── ProgressStore.swift
│   ├── Purchases/
│   │   └── StoreKitService.swift
│   └── RemoteConfig/
│       ├── AppAttestService.swift
│       ├── AppUpdatePrompt.swift
│       ├── RemoteConfigCrypto.swift
│       ├── RemoteConfigManager.swift
│       └── Secrets.swift        (gitignored)
│
├── Presentation/
│   ├── Coordinators/
│   │   └── SceneCoordinator.swift
│   ├── Scenes/
│   │   ├── Splash/
│   │   │   └── SplashScene.swift
│   │   ├── LevelSelect/
│   │   │   └── LevelSelectScene.swift
│   │   ├── Home/
│   │   │   ├── HomeScene.swift
│   │   │   ├── Tabs/
│   │   │   │   ├── HomeScene+PlayTab.swift
│   │   │   │   ├── HomeScene+WorldsTab.swift
│   │   │   │   ├── HomeScene+StatsTab.swift
│   │   │   │   ├── HomeScene+SettingsTab.swift
│   │   │   │   ├── HomeScene+MasterTab.swift
│   │   │   │   └── HomeScene+LevelGrid.swift
│   │   │   ├── Navigation/
│   │   │   │   ├── HomeScene+TabBar.swift
│   │   │   │   ├── HomeScene+TabBadges.swift
│   │   │   │   └── HomeScene+Pager.swift
│   │   │   └── Components/
│   │   │       ├── HomeScene+Background.swift
│   │   │       ├── HomeScene+UIStyle.swift
│   │   │       └── HomeScene+Input.swift
│   │   └── Game/
│   │       ├── GameScene.swift
│   │       ├── Gameplay/
│   │       │   ├── GameScene+Pour.swift
│   │       │   ├── GameScene+Deadlock.swift
│   │       │   ├── GameScene+Actions.swift
│   │       │   ├── GameScene+Tutorial.swift
│   │       │   ├── GameScene+TargetBlueprint.swift
│   │       │   └── GameScene+Finish.swift
│   │       ├── UI/
│   │       │   ├── GameScene+HUD.swift
│   │       │   ├── GameScene+Pause.swift
│   │       │   └── GameScene+Background.swift
│   │       └── Layout/
│   │           ├── GameScene+Layout.swift
│   │           └── GameScene+Input.swift
│   ├── Components/
│   │   ├── BottleNode.swift
│   │   ├── LiquidStream.swift
│   │   ├── ButtonNode.swift
│   │   ├── LevelTile.swift
│   │   └── WinCelebration.swift
│   └── Design/
│       ├── Theme.swift
│       ├── UIArt.swift
│       ├── ShelfArt.swift
│       ├── BottleArt.swift
│       ├── GlassMouth.swift
│       ├── LiquidGeometry.swift
│       ├── VesselShape.swift
│       └── GameMode+Style.swift
│
├── Support/
│   ├── HapticFeedback.swift
│   ├── SVGPathParser.swift
│   └── SeededRandom.swift
│
├── Resources/
│   ├── Assets.xcassets/
│   └── (Artworks & Icons)
├── Base.lproj/
│   ├── LaunchScreen.storyboard
│   └── Main.storyboard
└── Info.plist
```

---

## Layer Responsibilities

1. **App**: Initializes window lifecycle and delegates scene presentation to `SceneCoordinator`.
2. **Presentation**: SpriteKit rendering, UI layouts, modular scene concerns, visual themes, custom bottle art geometry, and animations.
3. **Services**: Single-responsibility domain services isolated behind protocols and modern actors:
   - `AudioService`: Centralized sound effects and player preferences.
   - `LevelPrefetcher`: Actor-isolated level generator and cache.
   - `ProgressStore`: Fast in-memory cached player progress and settings.
   - `GameCenterManager`: Apple Game Center leaderboard and achievement sync.
   - `IconShapeService`: Background SVG vector shape fetching and caching.
   - `RemoteConfigManager`: Ad switches, minimum version and links, fetched from
     the Cloudflare Worker and cached so launch never waits on the network.
   - `AppAttestService` / `RemoteConfigCrypto`: Prove a request came from a real
     install — a Secure Enclave assertion, or an HMAC signature as fallback — and
     decrypt the AES-GCM response.
   - `PushNotificationManager`: Notification consent and App Attest-gated
     registration of the APNs device token.
4. **Domain**: Pure business rules, puzzle generation algorithms, board representation, solver graph traversal, and game session state tracking.
5. **Support**: Cross-cutting mathematical and procedural generation primitives.
