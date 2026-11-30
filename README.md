# Retro Arcade Studio

A portfolio of **ten original Android arcade games** inspired by 8-bit console gameplay, built in
**Godot 4.7 / GDScript** on one shared framework. Every character, sprite, icon, level, sound
effect and music loop is original and generated in code. The project ships no third-party art,
audio or level layouts.

> **Status: Batch 1 and Batch 2 complete.** Ten playable games plus **Pop Lab**, a framework test
> game that only appears in debug builds. Latest automated run: **445 checks passed, 0 failed**.
> All ten games were also played on the Android emulator. See [TESTING.md](TESTING.md).

## Games

| # | Game | Modes | Controls | Highlights |
|---|---|---|---|---|
| 01 | **Snake Evolution** | Classic, Endless (wrap), Obstacles, Time challenge, Daily | Swipe / d-pad | Interpolated movement, 6 food types (golden star, ice slow-mo, clock), 5 skins, rising speed |
| 02 | **Block Master** | Classic, Time challenge, Daily puzzle | Swipe ←/→, tap rotate, ↓ soft / ↑ hard drop, buttons | 7 core + 3 original shapes, 7-bag, wall kicks, ghost, combos, preview, 4 block themes + 4 backgrounds |
| 03 | **Brick Breaker** | Continue, Endless, Daily · 50 levels | Drag paddle, tap launch, optional tilt | Hand-made + generated levels, 1–3-hit/steel/explosive/moving bricks, 5 power-ups incl. multi-ball and laser, boss every 10 |
| 04 | **Retro Highway** | Endless, Night drive, Daily | Swipe lanes, hold to boost, optional tilt | 5 traffic types, near misses, 5 vehicles, 4 upgrades, 4 environments × day/night, 7 rotating missions |
| 05 | **Balloon Pop** | Endless, Pop rush, Daily | Hold to rise, release to fall | Vine gates, pinwheels, birds, combo targets, gold/rainbow bonus balloons, 4 environments, 6 skins |
| 06 | **Maze Runner** | Continue, Time trial, Daily · 100 mazes | Swipe / d-pad, action button | Patrol→chase AI (line of sight + BFS), 3 enemy types, stored power-ups (freeze/ghost/boots), secret passages, treasure, 5 worlds |
| 07 | **Mini Tank Battle** | Continue, Survival waves, Daily · 50 stages | Joystick + fire button | Destructible bricks, steel, water, bushes, chain barrels, base defence, 5 tank types incl. boss, 6 power-ups, 4 upgrades |
| 08 | **Circus Jump** | Continue, Grand show, Daily · 40 levels | Tap / hold jump, swipe duck, hold sides to balance | 5 acts: trampoline, tightrope, hoops, moving platforms, dodge; 4 performers + 4 costumes; 4 circus environments |
| 09 | **Bomb Maze** | Continue, Endless, Daily · 75 levels | Joystick / swipe + bomb button | Fizz bombs with blast preview, chain reactions, hidden exit and power-ups, 4 enemy types, boss every 15, 3 upgrades |
| 10 | **Gold Escape** | Continue, Timer challenge, Daily · 75 levels | Joystick / swipe + dig button | Ladders, ropes, temporary digging, crumbling and spike traps, hidden gems, path-finding guards, star rating, 5 worlds |

Every game has a first-run tutorial, pause and resume (with countdown), restart, game over, high
scores per mode, coins, achievements, skins and a daily challenge. All of these come from the
shared framework.

## Asset list

The repo contains no image, audio or font files apart from `icon.svg`. Everything else is
generated at runtime.

| Asset | Source |
|---|---|
| Launcher icon | `icon.svg` (hand-written SVG) |
| UI and game icons (45+) | `framework/ui/components/arcade_icon.gd`, vector primitives |
| Characters, enemies, tiles, vehicles, scenery | Each game's `_draw()` |
| Sound effects (20) | `framework/autoload/audio.gd`, oscillator synthesis |
| Music (menu + one loop per game) | Note patterns in each `descriptor.gd`, rendered on a worker thread |
| Fonts | System font (Roboto/Noto on Android) |

## Level data

| Game | Levels | Data | Test level |
|---|---|---|---|
| Brick Breaker | 50 | `games/brick_breaker/brick_levels.gd` (10 hand-made, 40 generated) | `BrickLevels.test_level()` |
| Maze Runner | 100 | `games/maze_runner/maze_levels.gd` (seeded maze + braiding, secrets, treasure nooks) | `MazeLevels.test_level()` |
| Mini Tank Battle | 50 | `games/tank_battle/tank_levels.gd` (mirrored arenas, enemy rosters) | `TankLevels.test_stage()` |
| Circus Jump | 40 | `games/circus_jump/circus_game.gd` `_build_act()` (5 acts × 8 rounds) | `mode: "test", act: 0-4` |
| Bomb Maze | 75 | `games/bomb_maze/bomb_levels.gd` | `BombLevels.test_level()` |
| Gold Escape | 75 | `games/gold_escape/gold_levels.gd` (validated with the same movement rules the player uses) | `GoldLevels.test_level()` |

Levels are generated deterministically from the level number, so level *n* is identical on every
device. Automated tests check every level for solvability (see TESTING.md). Daily modes reuse the
same generators with a date seed.

---

## 1. Requirements

| Tool | Version used | Notes |
|---|---|---|
| Godot | **4.7.2-stable** (standard build, not .NET) | `~/Applications/Godot.app` |
| Export templates | 4.7.2 | `~/Library/Application Support/Godot/export_templates/4.7.2.stable/` |
| Android SDK | build-tools 35–37, platform 36 | `~/Library/Android/sdk` |
| JDK | 17+ | Android Studio's bundled JBR (`/Applications/Android Studio.app/Contents/jbr/Contents/Home`) |

No internet connection is needed to play or to build.

## 2. Running

```bash
~/Applications/Godot.app/Contents/MacOS/Godot --path ~/Documents/Practice/retro-arcade-studio -e   # editor
~/Applications/Godot.app/Contents/MacOS/Godot --path ~/Documents/Practice/retro-arcade-studio      # play
```

On desktop, the mouse stands in for touch. Arrows/WASD swipe or steer, Space taps, holds or fires,
P pauses and Esc acts as the Android back button.

## 3. Tests

```bash
cd ~/Documents/Practice/retro-arcade-studio
G=~/Applications/Godot.app/Contents/MacOS/Godot
$G --headless --path . --import                                        # once after adding a class_name
$G --headless --path . res://tests/test_runner.tscn                    # everything (exit code = failures)
$G --headless --path . res://tests/test_runner.tscn -- --only=maze     # unit tests + one game
$G --path . res://tests/test_runner.tscn -- --screens                  # windowed + screenshots
```

`--only=` accepts `snake, blocks, bricks, highway, balloon, maze, tank, circus, bomb, gold`.
Full details and results are in **[TESTING.md](TESTING.md)**.

## 4. Project structure

```
retro-arcade-studio/
├── project.godot / export_presets.cfg / icon.svg
├── framework/
│   ├── app/boot.tscn            # entry → splash
│   ├── autoload/                # SaveManager, Settings, Analytics, Audio, Scores, Economy (coins,
│   │                            # cosmetics, upgrades), Achievements, Daily, Progression, Missions,
│   │                            # Monetization, Games (registry), UI (theme/toasts), Router
│   ├── ui/                      # tokens, UI kit, icons, modals, tutorial, 10 menu screens (incl. Upgrades)
│   ├── game/                    # BaseGame lifecycle, HUD, pause/game-over cards, GameDescriptor,
│   │   └── grid_kit.gd          # shared maze generator, BFS, line of sight, grid Mover, seeded shuffle
│   ├── input/                   # SwipeInput (swipe/tap/hold/drag/tilt), TouchControls (DPad, Joystick, ActionButton)
│   └── fx/particle_pool.gd      # pooled bursts, floating text, rings
├── games/
│   ├── registry.gd              # descriptor list (menu order)
│   ├── snake_evolution/  block_master/  brick_breaker/  retro_highway/  balloon_pop/
│   ├── maze_runner/  tank_battle/  circus_jump/  bomb_maze/  gold_escape/
│   └── sandbox/                 # Pop Lab (debug builds only)
├── tests/test_runner.gd         # 400+ automated checks (excluded from exports)
├── README.md / TESTING.md
└── build/                       # APK output (git-ignored)
```

Each game folder contains `descriptor.gd` (metadata, modes, tutorial, skins, achievements,
missions, upgrades, music), its gameplay script (`extends BaseGame`) and, for level-based games,
a `*_levels.gd` data file.

## 5. Shared framework capabilities

The Batch 2 games reused these without duplicating them:
- **Menus and screens:** splash, game selection, per-game hub, tutorial, pause, game over, high
  scores, skins, upgrades, achievements, level select and settings.
- **Sound, scores, saving, settings, achievements, rewards, missions, daily challenges and analytics.**
- **GridKit** (added for Batch 2, used by 4 games): mazes, BFS paths, line of sight, smooth grid movement.
- **TouchControls.Joystick** (added for Batch 2): a floating analog/4-way stick used by Tank Battle,
  Bomb Maze and Gold Escape.
- **Upgrades and Missions** (added in Batch 1 for Highway): declared in descriptors and surfaced
  automatically on the hub. Tank Battle and Bomb Maze reuse the upgrades.

### Adding a game
1. `games/<id>/descriptor.gd` with `static func make() -> Dictionary` (copy any existing one).
2. A gameplay script that `extends BaseGame` and overrides `_game_setup`, `_game_reset`,
   `_game_start`, `_game_update`, `_on_resize`, `_result_lines` and `_run_stats` as needed, then
   calls `add_score`, `add_bonus_coins`, `end_game` or `complete_level`.
3. Add the descriptor path to `games/registry.gd`.

## 6. Controls & accessibility

- Touch first: swipes, taps, holds, drags, a multi-touch d-pad, joystick and action buttons, and
  optional tilt.
- Settings: reduced motion, high contrast, colour-blind palette, text size 100/115/130%, game speed
  assist 100/85/70%, a left-handed layout, and on/off switches for on-screen controls and vibration.
- The Android back button closes dialogs, pauses during play, otherwise navigates back, and asks
  before quitting.

## 7. Android export & APK generation

The **"Android"** preset (`export_presets.cfg`):
- builds arm64-v8a and armeabi-v7a
- sets orientation per game at runtime
- runs in immersive mode
- uses a **Gradle build** (`android/build/`, the Godot 4.7.2 template). The AdMob and Play Billing
  plugins need it
- asks for VIBRATE, INTERNET and ACCESS_NETWORK_STATE. The AdMob SDK adds `AD_ID`

One-time editor setup (already done here): **Editor Settings → Export → Android**
- SDK: `~/Library/Android/sdk`
- JDK: **JDK 17** (`~/.gradle/jdks/eclipse_adoptium-17-…`). The template's Gradle 8.14 can't run on
  Android Studio's JBR 25
- Debug keystore: `~/.android/debug.keystore`

Build-template tweaks, which must be re-applied if the template is reinstalled:
- `android/build/gradle/wrapper/gradle-wrapper.properties` uses Gradle 8.14.3, the version cached
  locally
- `settings.gradle` and `build.gradle` list Google's Maven Central mirror
  (`maven-central.storage-download.googleapis.com`) before `mavenCentral()`, because repo1.maven.org
  is blocked on this network

```bash
cd ~/Documents/Practice/retro-arcade-studio
~/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-debug "Android" build/RetroArcadeStudio-debug.apk
~/Library/Android/sdk/platform-tools/adb install -r build/RetroArcadeStudio-debug.apk
```

**Release / Play Store**
1. Create an upload keystore once and keep it out of git:
   `keytool -genkeypair -v -keystore ~/keys/retroarcade-upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000`
2. Set *Keystore → Release* in the preset, or use the `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars.
3. Set *Export Format* to AAB. Gradle Build is already on.
4. Bump `version/code`, then run
   `Godot --headless --path . --export-release "Android" build/RetroArcadeStudio.aab`.

Release builds hide Pop Lab. Ad and store buttons are shown only when an ad is loaded or the store is connected.

## 8. Ads, purchases and privacy

`Monetization` (framework/autoload/monetization.gd) is the single gate for every ad and purchase.

- **Rewarded ads** (`show_rewarded()`) are optional bonuses only: double coins after a run and
  bonus coins on the Skins screen. They are never offered during play.
- **Interstitials** (`maybe_show_interstitial()`) run only between runs, when the player leaves the
  result screen. They are capped: none in a player's first 5 runs, at most once every 4 runs, at
  least 3 minutes apart, at most 3 per session, and never after Remove Ads.
- **Remove Ads** is the one product, `remove_ads`, a one-time non-consumable purchase. Purchases
  are acknowledged, and pending purchases are granted only once they complete. Owned purchases
  are restored silently on every launch, and **Restore purchases** in Settings does the same on
  demand. A refunded purchase is revoked. A failed store query never revokes anything.
- **Consent** comes first. The Google UMP form is shown where required (EEA/UK), and ads initialise
  only after consent is resolved. Content is capped at rating G.
  Settings → Privacy offers **Privacy choices** (re-opens the form) and **Privacy policy**. Debug
  builds also show the consent status, **Reset consent** and **Simulate EEA consent**.

Providers (framework/monetization/):

| File | Used when | Purpose |
|---|---|---|
| `admob_provider.gd` | `AdmobPlugin` singleton present (Android export) | Google Mobile Ads + UMP via addons/AdmobPlugin v7.0 |
| `billing_provider.gd` | `GodotGooglePlayBilling` singleton present | Play Billing 9 via addons/GodotGooglePlayBilling v3.3.0 |
| stub (in monetization.gd) | desktop, tests | simulates in debug, "not available" in release |
| `ads_config.gd` | always | ad unit IDs. `USE_TEST_ADS = true` serves Google's public test ads |

**Going live:**
1. Create each app in AdMob.
2. Put its app ID and ad unit IDs in `ads_config.gd` (`REAL`), set `USE_TEST_ADS = false`, and set
   `is_real=true` and the real `app_id` in `addons/AdmobPlugin/android_export.cfg`.
3. Create the `remove_ads` in-app product in Play Console for each app.

Billing can only be tested end to end from a Play Console testing track, with a licence-tester
account.

No progression needs ads or purchases. Every cosmetic and upgrade can be earned with coins from play.

## 9. Performance notes

- GL Compatibility renderer, and every sprite is a vector draw, so there are no texture uploads
  (the APK is about 58 MB, almost all of it the Godot engine).
- Particles and effects are pre-allocated pools, so nothing allocates nodes during play.
- No physics engine: each game uses cheap tile, AABB or circle collision with sub-stepping where
  needed (ball, shells).
- Pathfinding runs on BFS over 13×15 to 19×25 grids, only at cell centres or AI think ticks.
- Audio is synthesized once. Music renders on a worker thread with padded buffers.

## 10. Known issues / limitations

- **The ad and IAP providers are stubs.** Debug builds show a "simulated" sheet.
- **Cloud sync** has hooks (`SaveManager.export_blob` / `import_blob`) but no backend.
- **Local two-player** for Mini Tank Battle isn't built. The brief listed it as a later feature.
- **System fonts.** A bundled display font would strengthen the identity.
- **Device coverage:** Android API 36 emulator (1080×2400, software GPU) only. The emulator runs at a
  low frame rate, so 60 FPS on low-end phones is not yet measured on real hardware.
- **Generated levels** are validated for solvability, not hand-tuned for difficulty curve. Some
  later levels may feel uneven.
