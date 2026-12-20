<div align="center">

<img src="docs/icon.png" width="120" alt="Fizz Sort icon" />

# Fizz Sort

**A liquid-sorting puzzle for iOS where every level is generated, solved and checked by code.**

[![Platform](https://img.shields.io/badge/platform-iOS%2016%2B-black?logo=apple)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5-orange?logo=swift&logoColor=white)](https://swift.org)
[![SpriteKit](https://img.shields.io/badge/engine-SpriteKit-blue)](https://developer.apple.com/spritekit/)
[![Backend](https://img.shields.io/badge/backend-Cloudflare%20Workers-f38020?logo=cloudflare&logoColor=white)](https://workers.cloudflare.com)
[![License](https://img.shields.io/badge/code-MIT-green)](LICENSE)

<img src="docs/screenshots/home.png" width="240" alt="Home screen" />
<img src="docs/screenshots/game.png" width="240" alt="Level 113, with frozen bottles and hidden layers" />
<img src="docs/screenshots/worlds.png" width="240" alt="Chapter picker" />

</div>

---

## The game

Pour soda between bottles until each one holds a single flavour. The twist is in the name: every pour stirs up the bottle it lands in, and a bottle stirred too often foams over and costs you two moves.

- **8 chapters, 960 levels.** Each chapter has its own glassware, from soda bottles to six-layer decanters.
- **180 Master levels** that change the goal: match a target recipe, or dig out a buried key.
- **Frozen bottles** that thaw when you finish another one, **hidden layers** that show only when uncovered, and oversized vessels that accept liquid but never give it back.

## What's interesting in the code

### No level files

A level number seeds the random generator, so level 37 is the same board on every device and the app ships no level data. The generator walks backwards from a solved board, measures many candidates for difficulty and keeps one. The walk itself proves the board can be finished.

> [`LevelGenerator.swift`](Fizz%20sort/Domain/Rules/LevelGenerator.swift) · [`LevelPrefetcher.swift`](Fizz%20sort/Services/Generation/LevelPrefetcher.swift)

### Targets that are actually optimal

Being told the target is nine moves and then finishing in seven feels broken. So the target comes from an A\* search with an admissible heuristic: the first solution it finds is the shortest one.

That search is too slow to run while someone waits, so a command-line tool runs it ahead of time and writes a lookup table keyed by a fingerprint of the board. **890 of the 960 levels are proven optimal.** If the generator changes, the fingerprints stop matching and the lookup misses instead of giving a wrong answer.

> [`Solver.swift`](Fizz%20sort/Domain/Rules/Solver.swift) · [`generate_par_table.swift`](Tools/generate_par_table.swift)

### Knowing when you're stuck

After each pour, a background search asks whether the board can still be won. It has three answers, not two: *solvable*, *dead* and *unknown*. Running out of search budget is never treated as proof, so the game only steps in when there is provably no way out.

A bottle is packed into a single 64-bit word, seven one-byte slots plus a count, which keeps hashing large numbers of positions cheap.

> [`Board.swift`](Fizz%20sort/Domain/Models/Board.swift) · [`GameSession.swift`](Fizz%20sort/Domain/Session/GameSession.swift)

### Liquid that stays level

Tilt a bottle and the soda stays horizontal. The inside of each glass is a polygon clipped by a level plane, and the plane's height is solved so the enclosed area matches the volume. The same maths works for every bottle shape at every angle.

> [`LiquidGeometry.swift`](Fizz%20sort/Presentation/Design/LiquidGeometry.swift)

## Security

The app talks to a small Cloudflare Worker for remote settings and push notifications. The endpoint is public, so the design assumes attackers know its address.

| Layer | What it does |
|---|---|
| **App Attest** | A key created in the Secure Enclave signs each request over a single-use server challenge. The Worker verifies Apple's certificate chain itself. Push registration requires it, with no fallback. |
| **HMAC-SHA256** | Signs settings requests within a 5-minute window, for the Simulator and devices without App Attest. |
| **AES-256-GCM** | Encrypts settings responses. A tampered response is rejected and the cached settings stay in use. |
| **Webhook secret** | The Telegram admin panel accepts only updates carrying Telegram's secret header, so nobody can forge a message from the owner. |

The HMAC secret ships inside the app, and a determined person can extract it. It raises the effort needed; App Attest is the real authentication.

No credentials are stored in this repository. Keys, server addresses, ad units and account identifiers live in gitignored files, each with a template.

> [`appattest.js`](cloudflare-worker/appattest.js) · [`AppAttestService.swift`](Fizz%20sort/Services/RemoteConfig/AppAttestService.swift) · [Worker guide](cloudflare-worker/README.md)

## Getting started

You need Xcode 26 and iOS 16 or later.

```bash
git clone https://github.com/themoein100/fizz-sort.git
cd fizz-sort
cp "Fizz sort/Services/RemoteConfig/Secrets.swift.template" \
   "Fizz sort/Services/RemoteConfig/Secrets.swift"
open "Fizz sort.xcodeproj"
```

Press Run. The puzzle works without a backend; ads use Google's public test units, and analytics stays off.

To run it on a device or connect your own services:

| For | Do this |
|---|---|
| A real device | Choose your team and bundle identifier in Signing & Capabilities |
| Remote settings and push | Deploy the [Worker](cloudflare-worker/README.md), then fill in `Secrets.swift` |
| Analytics | Add your own `GoogleService-Info.plist` to `Fizz sort/` |
| Live ads | Set your units in `Secrets.swift` and the app ID in `Info.plist` |

## Project layout

```
Fizz sort/
├── App/             Lifecycle and window setup
├── Presentation/    SpriteKit scenes, bottle art, liquid, animation
├── Services/        Saving, audio, ads, purchases, Game Center, remote settings
├── Domain/          Boards, rules, generator, solver, game session
└── Support/         SVG parser, seeded random numbers, haptics
Tools/               Optimal-move table and UI sprite generators
cloudflare-worker/   Remote settings, App Attest, push, admin panel
```

Imports go down that list and never back up. More in [ARCHITECTURE.md](ARCHITECTURE.md).

After changing the generator, board or solver, rebuild the table with `Tools/regenerate_par_table.sh`.

## License

The code is under the [MIT License](LICENSE). The app icon, background artwork and the Fizz Sort name are not included; please use your own if you publish a version.
