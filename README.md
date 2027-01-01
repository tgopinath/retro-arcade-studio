# Retro Arcade Studio

A portfolio of **ten original Android arcade games** inspired by 8-bit console gameplay, built in
**Godot 4.7 / GDScript** on one shared framework. Every character, sprite, icon, level, sound
effect and music loop is original and generated in code. The project ships no third-party art,
audio or level layouts.

> **Status: v1.3 (depth pass) on top of v1.2, v1.1, Batch 1 and Batch 2.** Ten playable games plus **Pop Lab**, a framework test
> game that only appears in debug builds. Latest automated run: **1550 checks passed, 0 failed**.
> The v1.0 games were played on the Android emulator; v1.1 features are tested headless. See [TESTING.md](TESTING.md).

## Games

| # | Game | Modes | Controls | Highlights |
|---|---|---|---|---|
| 01 | **Snake Evolution** | Classic, Endless (wrap), Obstacles, Time challenge, Rivals, Challenge tower · 30 floors, 2 players, Daily | Swipe / d-pad (one swipe half or d-pad per player in 2P) | Interpolated movement, 6 food types, AI rival snakes you trap and eat, boss snake with hearts (every 20 bites in Rivals, every 5th tower floor), tower floors with eat/length/survive/boss goals, 5 skins |
| 02 | **Block Master** | Classic, Time challenge, Puzzles · 32 levels, Daily puzzle | Swipe ←/→, tap rotate, ↓ soft / ↑ hard drop, buttons | 7 core + 3 original shapes, 7-bag, wall kicks, ghost, combos, preview, 32 hand-designed puzzles (set board, fixed pieces, one goal; each ships with a solution the tests replay), 4 block themes + 4 backgrounds |
| 03 | **Brick Breaker** | Continue, Endless, Level editor, Daily · 500 levels | Drag paddle, tap launch, optional tilt | Hand-made + generated levels, 1–3-hit/steel/explosive/moving bricks, 5 power-ups incl. multi-ball and laser, boss every 10, level editor with 6 save slots and copy/paste share codes (`BB1-…`, checksummed) |
| 04 | **Retro Highway** | Endless, Night drive, Time trial, Police chase, Daily | Swipe lanes, hold to boost, optional tilt | 5 traffic types, near misses, 37 vehicles × 7 paints × 5 wheel styles, 4 upgrades, 4 environments × day/night, 9 rotating missions, 3 km time trial with checkpoints |
| 05 | **Balloon Pop** | Endless, Pop rush, Sky courses · 40 levels, Daily | Hold to rise, release to fall | Vine gates, pinwheels, birds, combo targets, gold/rainbow bonus balloons, shield and magnet power-ups, 8 missions and ranks, 4 environments, 6 skins |
| 06 | **Maze Runner** | Continue, Time trial, Endless lava run, Daily · 100 mazes | Swipe / d-pad, action button | Patrol→chase AI (line of sight + BFS), 3 enemy types, 15 stored power-ups (freeze, ghost, boots, magnet, key, reverse…), spike traps, rising lava in Endless, coin combos up to x5, secret passages, treasure, 5 worlds |
| 07 | **Mini Tank Battle** | Continue, Survival waves, Co-op (2 players), Daily · 250 stages | Joystick + fire button (one set per player in co-op) | Destructible bricks, steel, water, bushes, chain barrels, base defence, 5 tank types incl. boss, 17 collectable player tanks with their own abilities, 7 power-ups, 6 weapons (cannon, spread, rapid, rockets, ricochet, mines), 4 upgrades |
| 08 | **Circus Jump** | Continue, Grand show, Practice, Show editor, Ghost race, Circus camp, Daily · 40 levels | Tap / hold jump, swipe duck, hold sides or tilt to balance | 5 acts: trampoline, tightrope, hoops, moving platforms, dodge; 4 power-ups (spring shoes, safety net, slow time, star magnet); 6 missions; checkpoints in Practice; 4 performers + 4 costumes; show editor with `CJ1-` share codes |
| 09 | **Bomb Maze** | Continue, Endless, Battle, 2 players, Crate rush, Gem dash, Daily · 75 levels | Joystick / swipe + bomb button (one set per player in 2P), gamepad | Fizz bombs with blast preview, chain reactions, hidden exit and power-ups, 4 enemy types, boss every 15, 3 upgrades, a free 30-tier season pass, best-of-3 bomber battles vs 1–3 CPU bombers (by difficulty) or a second player, two 60 s mini-games |
| 10 | **Gold Escape** | Continue, Timer challenge, Daily · 150 levels, all open in level select | Joystick / swipe + dig button, zoom button (1x/1.5x/2x) | Ladders, ropes, temporary digging, crumbling and spike traps, hidden gems, path-finding guards that pick up and carry gold, star rating, 5 worlds |

Every game has a first-run tutorial, pause and resume (with countdown), restart, game over, high
scores per mode, coins, achievements, skins and a daily challenge. All of these come from the
shared framework.

**Added in v1.1 (all offline, on one phone):**
- **Difficulty modes.** Every game has Easy / Normal / Hard on its hub, remembered per game
  (`framework/game/difficulty.gd`). Normal plays exactly as before. Easy and Hard keep their own
  high-score tables (`classic@hard`), so existing scores stay where they were. Coins are ×0.75 on
  Easy and ×1.35 on Hard. Daily challenges and two-player matches always play on Normal.
- **Seasonal events** (`framework/game/seasons.gd`): Winter Festival (1 Dec–15 Jan), Spring Bloom
  (1 Mar–15 Apr), Summer Splash (1 Jun–15 Jul) and Festival of Lights (15 Oct–20 Nov), from the
  phone's date. Each game shows an event card on its hub. Points from every run fill three reward
  tiers (60 / 120 / 250 coins, scaled to the game), and the top tier earns that event's badge.
- **Local two-player** on one phone: Snake (2 players, one swipe half each), Mini Tank Battle
  (Co-op, one joystick and fire button each) and Bomb Maze (2 players, best of 3). Keyboard: WASD + Space vs
  arrows + Enter. Matches aren't recorded in high scores.
- **Game controllers.** Any gamepad drives every game (d-pad / left stick, A or X = action,
  Start = pause, B = back). A second gamepad drives player 2. With a controller connected, menu
  buttons take focus and show a ring, so menus work without touch.

**Added in v1.2 (all offline, tested headless):**
- **Snake Evolution:** Swipe / D-pad / Joystick control choice; a profile card with 8 frames and 13 titles earned by play, plus 10 avatars.
- **Block Master:** 10 avatars on the shared profile card (hub and game-over).
- **Brick Breaker:** 5 brick themes (Classic, Neon, Candy, Temple stone, Kolam) and 2 more balls.
- **Retro Highway:** Two-way mode with oncoming lanes, 12 vehicles with their own stats (incl. auto rickshaw, heritage taxi, intercity coach), and a 30-mission career.
- **Balloon Pop:** 5 rides with real traits (glider, hot-air basket, kite, rocket pack) and 3 gadgets (gust dash, slow time, pop burst). Daily always uses the classic balloon.
- **Maze Runner:** 6 more power-ups (shield, x-ray, doubler, decoy, bomb, dash; 10 in all), a passive ability for each runner, and paired teleporter pads from maze 21.
- **Mini Tank Battle:** map editor with 6 slots and `TK1-` share codes, a boat power-up, and 6 tanks with their own stats. Daily uses the starter tank.
- **Circus Jump:** 3 hidden golden tickets per level, counted on the level select, with an act reward.
- **Gold Escape:** 5 colour palettes and a Stick / D-pad / Swipe control choice.

**Added in v1.3 (depth pass, all offline, tested headless):**
- **Mini Tank Battle:** 250 stages (from 100). Stages 1–100 are unchanged (a test compares them with a v1.2
  fingerprint). Stages 101–250 add more terrain and more heavies and snipers, keep a boss every 10 and
  bring twin bosses on 150, 200 and 250. Every new stage passes the same checks: core reachable from every
  spawn, mirror symmetry, a clear start.
- **Brick Breaker:** 250 levels (from 100). Levels 1–100 are unchanged (fingerprint test). Levels 101–250
  add 4 new patterns (chevron, big checker, cross, towers; 16 in all), walls up to 12 rows and more 3-hit
  bricks, sliders and explosives. Every level is checked as before: well-formed, breakable, a boss every 10.
- **Maze Runner:** 15 power-ups (from 10). Slow-mo halves mazeling speed, a Heart adds a life (up to 5;
  +10 s in Time trial), a Key opens the wall that most shortens your route to the exit (a passage only you
  can use), Coin rain fills the floor around you with coins, and Reverse makes mazelings flee so you can tag
  them for 200 points. They unlock from mazes 30, 40, 50, 60 and 70 as extra pickups with their own seed,
  so the 100 mazes themselves are unchanged. New achievement: Turn the tables.
- **Circus Jump:** a **Show editor** modelled on Brick Breaker's. Paint up to 40 columns of platforms,
  moving platforms, trampolines, tightrope, hoops, hazards (a pot on a platform, a bird on a rope) and
  stars; 6 save slots; Play; checksummed `CJ1-` share codes. **Check** runs an autopilot that steps the
  game's own physics (with safety margins) and searches runs, jumps, hops and super bounces. Only shows it
  can finish can be copied as a code. Tests replay its plans in the real game with the existing autopilot
  bot (`circus_bot`).
- **Bomb Maze:** an offline **season pass** on the `seasons.gd` event dates (Winter Festival, Spring Bloom,
  Summer Splash, Festival of Lights). Every finished run earns XP (20 per run, +1 per 40 points up to 60,
  +20 for a win). 30 free tiers pay coins, and tiers 5–30 (every 5th) unlock 3 bomb paints and 3 pass-only
  bombers. Free track only: nothing is sold and no tier can be skipped. A cosmetic you already own pays 150
  coins instead. Shown as a hub card and a pass screen; earn-only items show how to earn them in Skins.
- **Retro Highway:** 20 vehicles (from 12), each with its own body drawing and a stat set no other vehicle
  shares: Zippy scooter, Pebble hatchback, Sunset roadster, Trail 4x4 (1 shield), Gala limousine, Parcel box
  truck (1 shield), Bastion armored car (2 shields) and the Comet hypercar (fastest in the garage).

**Added in v1.4 (content pass, all offline, tested headless):**
- **Retro Highway:** 37 vehicles (from 20). 17 new ones, each with its own body drawing, its own stat set and
  a price of 320–2,200 coins: Kei microvan, Bubble classic, Kart sprint, Estate wagon, Field tractor
  (1 shield), Scoop ice-cream truck, Sidecar bike, Wanderer camper, Rapid ambulance (1 shield), Rally hatch,
  Fuel tanker (1 shield, the longest), Blaze fire engine (1 shield), Volt EV, Stomper monster truck
  (1 shield), Streak sport bike, Grand tourer and the Nitro dragster. The Comet stays the fastest.
- **Mini Tank Battle:** 17 tanks (from 6), each with its own drawing and stats. 7 new coin tanks add
  abilities: Aegis (8 s spawn shield), Carom (shells ricochet once), Blaster (every life starts with
  rockets), Janus (fires forward and backward), Mender (repairs 1 armour every 10 s), Lancer (shells pierce
  the first tank) and Howitzer (blast shells). 4 tanks are earned only, by clearing stages 50, 100, 150 and
  250 in Continue: Otter (drives on water), Frostbite (freeze shells), Titan (+3 armour, heavy shells) and
  Phantom (fastest, piercing shells). Saves already past a milestone get the tank on the next start.
- **Brick Breaker:** 500 levels (from 250). Levels 1–250 are unchanged (fingerprint test). Levels 251–500
  add 4 new patterns (nested rings, hourglass, rocket, lattice; 20 in all), 10–12-row walls and a second,
  gentler ramp in 3-hit bricks, explosives, steel and sliders. Boss HP grows half as fast past 250 (500 on
  level 500). Stars count out of 1,500.

**Added after v1.4 (accessibility and languages, tested headless):**
- **Circus Jump: one-touch mode.** A *One-touch controls* switch on the Circus hub (off by default,
  `Settings "circus_one_touch"`) makes every act playable with a single tap anywhere: tap to jump (a hop on the
  tightrope), tap again while rising to jump higher, tap in the air (or at the edge of a trampoline) to ready
  a super bounce. Tightrope balance and ducking under pies are automatic; swipes and holding a side do
  nothing. `tests/extra/circus_one_touch.gd` clears all five acts (test layouts and levels 6–10) and the
  editor's sample shows with a bot that only taps.
- **Circus Jump: ghost races (async, no server).** A *Ghost race* mode records a run on any level you've
  reached as a compact input log on fixed-step physics (60 Hz, fixed seed, fixed world floor line), shared as a
  `CJR1-` code (base64url: version, level, flags, score, length, tick-stamped events, FNV checksum; about
  20–200 characters). A friend pastes it to race your translucent performer on the same level with the live
  lead/lag, and the result card shows both scores and offers their own code to send back. Codes are checked
  for prefix, version, structure and checksum, then **replayed headless**: a code whose replay doesn't reach
  the score it claims is refused. One-touch runs record and race too. There is no OS share sheet in the
  framework yet, so sharing is *Copy code* / *Copy invite text* (`circus_race.gd`, `circus_race_screen.gd`).
- **Circus Jump: Circus camp (base building).** Spend coins on 5 structures (big top tent, grandstands, snack
  stalls, animal pens, spotlights; 14 levels in all), each level also needing some Circus stars. The camp is
  drawn on its screen and grows with each build. Perks are small and capped (at most +8% coins, +15 coins per
  act cleared, +1 life, a Grand show safety net, power-ups 15% longer) and only apply in Continue and Grand
  show, never in Daily, Practice, custom shows or races. Saved in the `circus_camp` save section
  (`circus_camp.gd`, `circus_camp_screen.gd`).
- **Retro Highway: 7 languages.** English, Tamil, Hindi, Spanish, Portuguese (Brazil), Indonesian and French
  for Highway's screens (hub, modes, how-to, career, garage/paint/wheels, upgrades, missions, awards, in-run
  banners and results) and the shared screens it shows (pause, game over, tutorial, skins, upgrades). A
  *Language* button on the Highway hub cycles Auto → English → தமிழ் → हिन्दी → Español → Português (Brasil) →
  Bahasa Indonesia → Français; Auto (the default) follows the phone's language. Other games stay in English
  for now (`framework/autoload/lang.gd`, `Lang.SCOPED`). Vehicle names stay in English as product names.
  > **The translations were machine-written (by an AI model) and need review by native speakers before
  > release.** Strings live in `i18n/<lang>.po`, generated from the table in `tools/i18n_highway.py`.
- **Retro Highway: 19 languages.** Added Telugu, Kannada, Malayalam, Bengali, Marathi, Gujarati, Arabic,
  German, Japanese, Russian, Turkish and Vietnamese (all 254 strings each, same scope as above). The *Language*
  button now opens a language screen listing Auto and all 19, each in its own script. Arabic is right to left:
  Godot's text server shapes it and menu screens mirror their layout (`Lang.is_rtl()`); the game field itself
  isn't mirrored. Titles switch from Fredoka to Nunito for Russian, Turkish and Vietnamese (Fredoka lacks
  those letters). Fonts are bundled so the web build has no tofu: subset Noto Sans Tamil, Devanagari, Telugu,
  Kannada, Malayalam, Bengali, Gujarati, Arabic and JP (Bold, whole script block; Japanese: kana plus the kanji
  in `ja.po`), about 1.1 MB in all, built by `tools/subset_fonts.py`. The new languages' tables are
  `tools/i18n_highway/<code>.json`.
  > **Also machine-written (by an AI model); every language needs native review before release.**
- **Retro Highway: text fits in every language.** Mode cards, garage cards and hub tiles now grow with their
  text (`ArcadeButton` sizes itself to its content) and keep their content below a fixed top highlight band,
  so titles no longer ride up over the card's top edge and descriptions are never cut off (Malayalam, Tamil,
  Telugu, Kannada, Bengali, Marathi, Gujarati, German and Russian were the worst). Text buttons are at least
  as wide as their label, screen titles wrap instead of ending in "…", High scores' mode tabs flow onto a
  second row, and the garage keeps 2 columns on tablets. 33 more strings were translated into all 18
  languages (machine-written, same caveat): the *Leaderboards* tile and screen, garage stats
  (Spd · Acc · Grip · shield), the game-over online-board lines, *NEW BEST!*, the HUD's *Score*, *GO!*, *MAX*
  and the achievement/mission toasts (now 287 strings per language).
- **Mini Tank Battle: Tank Cup.** A weekly tournament like Block Master's Weekly Cup: one seed per ISO week
  picks the arena (a generated stage 21-250, never a boss stage) and 10 enemy waves (6 to 20 tanks, bosses
  on waves 5 and 10), the same for everyone. 3 attempts a week, the best counts; Normal, stock Ranger, no
  upgrades. Cup points = tank kills at their usual values + 500 × wave number per wave cleared + 3,000 and
  500 per life left (up to 5) for clearing wave 10; the most any week allows is about 66,000-73,000 (cap
  100,000). Hub card, cup screen with countdown (`WeekClock`), weekly board `ra-tank-cup`
  (`tank_cup.gd`, `tank_cup_screen.gd`, save section `tank_cup`).
- **Brick Breaker: 1,500 levels in 30 worlds.** Levels 1-500 are unchanged; 501-1500 are 20 themed packs of
  50 (Neon Gardens ... Grand Finale) generated from the level number, each level passing the same check as
  the Level of the day (every brick reachable past steel, 3+ brick kinds, steel at most a quarter and never
  on sliders, at most 10 bombs). Level select opens a world picker; a world opens when its first level is
  unlocked, so saves keep their progress (`brick_packs.gd`, `brick_worlds_screen.gd`).

## Asset list

The repo contains no image or audio files apart from `icon.svg`, and only SIL-OFL fonts. Everything
else is generated at runtime.

| Asset | Source |
|---|---|
| Launcher icon | `icon.svg` (hand-written SVG) |
| UI and game icons (45+) | `framework/ui/components/arcade_icon.gd`, vector primitives |
| Characters, enemies, tiles, vehicles, scenery | Each game's `_draw()` |
| Sound effects (20) | `framework/autoload/audio.gd`, oscillator synthesis |
| Music (menu + one loop per game) | Note patterns in each `descriptor.gd`, rendered on a worker thread |
| Fonts | Bundled OFL Nunito and Fredoka (`framework/ui/fonts`); Tamil and Devanagari fall back to the phone's own script fonts (Noto Sans Tamil / Devanagari on Android; see `UI.SCRIPT_FONTS`) |
| Translations | `i18n/*.po` (machine-written, need native review), from `tools/i18n_highway.py` |

## Level data

| Game | Levels | Data | Test level |
|---|---|---|---|
| Brick Breaker | 500 | `games/brick_breaker/brick_levels.gd` (10 hand-made, 490 generated) | `BrickLevels.test_level()` |
| Maze Runner | 100 | `games/maze_runner/maze_levels.gd` (seeded maze + braiding, secrets, treasure nooks) | `MazeLevels.test_level()` |
| Mini Tank Battle | 250 | `games/tank_battle/tank_levels.gd` (mirrored arenas, enemy rosters) | `TankLevels.test_stage()` |
| Circus Jump | 40 + custom | `games/circus_jump/circus_game.gd` `_build_act()` (5 acts × 8 rounds); custom shows in `circus_custom.gd` | `mode: "test", act: 0-4` |
| Bomb Maze | 75 | `games/bomb_maze/bomb_levels.gd` | `BombLevels.test_level()` |
| Snake Evolution | 30 | `games/snake_evolution/snake_tower.gd` (Challenge tower floors: goal, rocks, rivals, boss every 5th) | — |
| Block Master | 32 | `games/block_master/block_puzzles.gd` (hand-designed, each with a stored solution) | — |
| Balloon Pop | 40 | `games/balloon_pop/balloon_game.gd` (Sky courses, fixed length, deterministic) | — |
| Gold Escape | 150 | `games/gold_escape/gold_levels.gd` (validated with the same movement rules the player uses) | `GoldLevels.test_level()` |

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

`--only=` accepts `snake, blocks, bricks, highway, balloon, maze, tank, circus, bomb, gold`, and the extra-suite keys such as `online`, `boards`.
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
├── tests/test_runner.gd         # 1550 automated checks with tests/extra/*.gd (excluded from exports)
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
- Circus Jump has a one-touch mode (every act with a single tap; auto-balance and auto-duck), which also works in ghost races.
- Retro Highway speaks 7 languages (machine-written, pending native review) and follows the phone's language.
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

## 10b. Global online leaderboards (web)

Boards live on the Baniantree account (Firestore `bt_scores`, rules and SDK in the
[baniantree-games](https://github.com/tgopinath/baniantree-games) repo, `src/data/boards.json`, ids `ra-*`).
`framework/services/global_boards.gd` (autoload `GlobalBoards`) mirrors the table; `BaseGame.end_game()` calls
`GlobalBoards.report_run()`, the hub's **Leaderboards** tile and the game-over **Leaderboard** button open
`LeaderboardScreen` (Today / This week / All time, your rank, offline fallback to this device's best).

| Board | Game · mode | Periods | Cap |
|---|---|---|---|
| ra-snake-classic, ra-snake-time | Snake · Classic, Time challenge | day, week, all | 30,000 / 15,000 |
| ra-block-classic, ra-block-time, ra-block-daily | Block Master · Classic, Time, Daily puzzle | d/w/a, d/w/a, day | 5,000,000 / 200,000 / 5,000,000 |
| ra-block-cup | Block Master · Weekly Cup (posts the week's best of 3 attempts) | week | 5,000,000 |
| ra-brick-endless, ra-brick-daily | Brick Breaker · Endless, Daily wall | d/w/a, day | 1,000,000 / 15,000 |
| ra-highway-daily | Retro Highway · Daily (stock car, no upgrades) | day | 500,000 |
| ra-balloon-daily | Balloon Pop · Daily (classic balloon) | day | 500,000 |
| ra-maze-daily | Maze Runner · Daily (Scout) | day | 30,000 |
| ra-tank-daily | Mini Tank Battle · Daily (starter tank, no upgrades) | day | 20,000 |
| ra-tank-cup | Mini Tank Battle · Tank Cup (posts the week's best of 3 attempts; points = kills + wave bonuses) | week | 100,000 |
| ra-circus-daily | Circus Jump · Daily (no camp perks) | day | 10,000 |
| ra-bomb-daily, ra-bomb-battle | Bomb Maze · Daily (no upgrades), Battle | day, d/w/a | 30,000 / 15,000 |
| ra-gold-time, ra-gold-daily | Gold Escape · Timer challenge, Daily | d/w/a, day | 300,000 / 50,000 |

Posted only from that mode, on Normal (Daily is always Normal), when the run records scores, at full game speed,
with a score from 1 to the cap. Coins upgrades, vehicles, rides, tanks and Circus camp perks change scores, so
those modes have no board; Highway, Tank and Bomb dailies now ignore them (Balloon, Maze and Tank chassis
already did).

`ra-block-cup` and `ra-tank-cup` are marked `optional` in `BOARDS`: they are registered on the Baniantree side separately, and until
each exists a failed post is dropped quietly (not queued), the game-over card says the best is saved on this
device, and the leaderboard screen shows the local best. Offline/no-SDK posts still queue as usual.

**Web wiring:** the Web preset's `head_include` loads `https://games.baniantreee.com/sdk/baniantree.js` and a
small shim (`window.raBoards`); `GlobalBoards.JsBridge` calls it through `JavaScriptBridge`. If the SDK can't
load, posts are queued in the save and sent later.

**Local end-to-end check** (debug export only exposes `raBoardsDebug`):
1. In baniantree-games: `npx firebase-tools@13.29.1 emulators:start --only firestore,auth --project demo-bt --config firebase/emulator.json`
   (after `npm run test:rules` has written `firebase/test.rules`) and serve `public/` on port 8462.
2. Export **debug** Web to a folder and serve it on 127.0.0.1:8461.
3. Open `http://127.0.0.1:8461/index.html?game=snake_evolution&bt_sdk=http://127.0.0.1:8462/sdk/baniantree.js&bt_emulator=127.0.0.1`
   (`bt_sdk`/`bt_emulator` only work on localhost). In the console: `raBoardsDebug.run('submit','ra-snake-classic',4321,null)`,
   then open Snake → Leaderboards.

## 10c. Online multiplayer

Friends on different phones (or the web version) play together through rooms in the shared Firebase
project **gopinath-apps** (Realtime Database over REST, anonymous sign-in over REST, no plugin, no game
server), the same way [bubble-pop](https://github.com/tgopinath/bubble-pop) plays online. Everything lives
under its own `ra_*` keys and one rules block (`firebase/ra.rules.jsonc`). Code: `framework/online/`
(autoload `Online`) and `games/*/online/`.

| Game | Online mode | How it runs | Players |
|---|---|---|---|
| Snake Evolution | **Arena**: 2 minutes in one 28×28 arena, eat to grow, others bumping into you give +5, crashed snakes drop food and come back as a ghost after 2 s; most points wins | real time, host-authoritative, 8 ticks/s, snapshot every tick | 2–6 |
| Mini Tank Battle | **PvP**: seeded half-turn-symmetric arena, 3 lives each, respawn shield, bricks break; a team with no lives left loses, else most hits after 3 minutes | real time, host-authoritative, 20 ticks/s, snapshot every 2nd | 1v1, 2v2 |
| Bomb Maze | **Online battle**: seeded 13×11 maze, bombs, chains, power-ups, last bomber standing (2 minutes, survivors share) | real time, host-authoritative, 20 ticks/s, snapshot every 2nd | 2–4 |
| Bomb Maze | **Clans** (up to 8): weekly points from online matches (1 a match, +3 a win), clan board, cheers | async (crews) | – |
| Retro Highway | **1v1 race**: the same seeded road (traffic and nitro strips fixed in distance), first to 2,000 m by the server clock, else further after 2 minutes; crashes slow you down, never out | each phone drives, the other car is a ghost from its progress (5 updates/s) | 2 |
| Brick Breaker | **Versus**: the same seeded wall; a cleared row sends a grey garbage row (one gap) to the other wall; out at the red line or after 3 lost balls; first clear wins, else fewer bricks after 3 minutes | each phone plays its own wall, progress 5/s | 2 |
| Block Master | **Team goals**: teams of up to 10; lines from Classic, Time challenge and the Weekly Cup count toward a weekly goal of 1,000 lines; team board | async (crews) | – |

**Rooms.** *Play online* on a game's hub: a generated nickname (adjective + animal, never typed, *New name*
re-rolls it), **Quick match** (joins the newest open public room or opens one), **open rooms** list,
**Make a room** (private, 6-letter code without I/O, share link `retro-arcade-studio.vercel.app/?room=CODE`
which opens the right game on the web), **Join** by code or pasted link, invites to people you played with,
**Practice with bots** (the same match screen offline). Lobby: seats with colours, host/you badges, teams in
2v2, fixed emotes, Start for the host. No chat anywhere: only six drawn faces. Rooms expire after 2 hours.

**Real time without a server.** The host's phone runs the match (`RaRealtime`): it steps the game's sim at
its tick rate with everyone's latest input and publishes a compact snapshot (`RaCodec`, base64 bytes) about
10 times a second through a "latest value wins" writer (`RaFastWriter`, one kept-alive connection, `print=silent`).
Guests send their input only when it changes (≤ 20/s, sequence numbers, `RaRoom.InputGate` drops stale ones;
fire/bomb presses are counters so none is lost) and draw the snapshots through a jitter buffer ~2 snapshots
behind with interpolation. Snake snapshots carry full bodies in a keyframe every 2 s and otherwise the last
3 heads per snake, so up to 2 lost snapshots in a row are rebuilt exactly. Every phone builds the map from
the room seed, so maps are never sent. **Host leaves** (or no snapshot for 6 s): the match ends with no winner
for anyone. A guest who leaves (or stops heart-beating for 30 s) is taken out by the host.

**Transport and bandwidth.** One event stream per player, open only while in a room (polling 1/s as a
fallback, 0.15 s during a real-time match if a proxy buffers streams); streams work in the web export too
(checked in headless Chrome). Measured on the emulators (2 players, payload + HTTP/SSE overhead):

| Match | Host up | Host down | Guest up | Guest down |
|---|---|---|---|---|
| Snake arena, 20 s | 2.4 KB/s | 2.7 KB/s (incl. echo of its own snapshots) | 0.8 KB/s | 1.8 KB/s |
| Tank 1v1, 20 s | 3.1 KB/s | 3.3 KB/s | 0.7 KB/s | 2.1 KB/s |

A 6-snake snapshot averages ~150 characters (~1.2 KB/s at 8/s per listener). Rough budget against the
free tier (10 GB/month download, 100 simultaneous connections shared by every app of the project): a
2-minute 2-player snake match ≈ 0.55 MB, a 6-player arena ≈ 1.5 MB, a 3-minute tank 1v1 ≈ 1 MB, a race
≈ 0.1 MB, so roughly 7,000–20,000 real-time matches a month; ~1 counted connection per player in a room.

**Data** (all under `ra_*`):

```
ra_rooms/{CODE}   meta {game, host, max, seed, opt (2v2), pub, created, expires}
                  slots {"0": uid ...}  players {uid: {slot, nk {a,b}, seen, left}}
                  state {phase lobby|play|done, startAt, res {w, r, s}}     host only
                  snap {t, s, at}      host only        in {uid: {q, i, at}}   own slot only
                  emo {uid: {e, at}}   fin {uid: server time} (races)       next "CODE" (rematch)
ra_open/{game}/{CODE}        quick-match entry {n, max, nk, at}, written by the room's host
ra_inbox/{uid}/{fromUid}     invite {code, game, nk, at}
ra_clock/{uid}               server time read-back
ra_crews/{game}/{ID}         {nm {a,b}, owner, max, created, seats {"0": uid}, members {uid: {nk, seat}}, emo}
ra_crewpts/{game}/{week}/{ID}/{uid}   {p, at}   weekly points (2026-W53)
```

**Rules** (`firebase/ra.rules.jsonc`, between `RETRO ARCADE (begin)` / `(end)` markers): signed-in guests only;
room reads for members only (meta/slots/state readable to check a code); create only as host with one seat;
seats write-once below the per-game cap (snake 2–6, tank 2 or 4, bomb 2–4, highway/brick 2); only the host
writes `state` (lobby→play→done, never back, result once) and `snap` (tick grows, ≥ 40 ms apart, ≤ 1,600
chars); players write only their own `in` slot (sequence grows, ≥ 30 ms apart, ≤ 64 chars, not after leaving),
emotes from the fixed 6 (≥ 1.5 s apart), race finishes once with server time; every name is two word
indexes; quick-match entries only by the room's host (stale ones clearable by anyone); invites only from a
lobby member; crews: owner creates with one seat, seats per game (8 / 10), members write only their own
entry and points (never down, ≤ 5 / 400 a step, ≥ 5 s apart, capped). Tested on the Database emulator:
`sh tools/rules/test-rules.sh` (stand-in shared rules + our block; the real shared rules never go into this
public repo).

**Deploying** (not done by these commits):
1. Rules: `node tools/rules/merge-rules.mjs` (reads the live gopinath-apps rules with the signed-in Firebase
   CLI, swaps in only the RETRO ARCADE block, checks no other app changed, writes the git-ignored
   `firebase/.build/database.rules.merged.json` + a live backup), then the `database:set` command it prints.
   Anonymous sign-in is already on in gopinath-apps (bubble-pop uses it).
2. Web: export the Web preset and deploy with the Vercel CLI as usual (push does not deploy).
3. Android: rebuild and release the APK (it already has the INTERNET permission).

**Tests:** `--only=online` (offline: codec, room machine, input gate, interpolation, every sim, snapshots,
host + guests over a lossy fake network, screens at 360 px and tablets, translations), rules on the emulator,
and two headless Godot clients against the Auth + RTDB emulators:
`sh tests/e2e/run_online_e2e.sh <game> [full|host_leaves|crew]`. See TESTING.md.

## 10. Known issues / limitations

- **Online play is not deployed or phone-tested yet:** the ra_* rules block must be merged into the live
  rules (10c), and matches were tested on the emulators (headless Godot clients and headless Chrome), not on
  real phones over mobile networks. Race finishes are decided by the server clock, but each phone drives its
  own car / wall, so a modified client could report false progress (it's a kids' game, not an e-sport).
- **The ad and IAP providers are stubs.** Debug builds show a "simulated" sheet.
- **Cloud sync** has hooks (`SaveManager.export_blob` / `import_blob`) but no backend.
- **Global leaderboards are web-only.** The web build (retro-arcade-studio.vercel.app, and the same
  build inside games.baniantreee.com) posts fair runs to the Baniantree account boards (see 10b). The
  Android app keeps local high scores only; its leaderboard screen says the online boards are on the web version.
- **Snake boards depend a little on the screen:** the field's row count follows the screen height and the
  control scheme (16–40 rows), so Snake Classic and Time aren't perfectly identical across devices.
- **Gold Escape's Daily level has no clock,** so guards that respawn can be trapped for points; the board's
  cap (50,000) is generous for that reason.
- **Not on a real device yet:** the v1.1 features were tested headless only (no emulator or phone run), including two-finger 2P play, tilt and physical gamepads.
- **New levels are validated, not hand-tuned:** Tank stages 51–250, Gold Escape 76–150, Brick
  Breaker 51–250, Balloon courses and Snake tower floors pass solvability checks only.
- **Circus show checks are conservative:** the editor's autopilot keeps safety margins, so a very tight
  show a skilled player could finish may still be reported as not passable (and can't be shared).
- **Ghost race codes assume the same game build:** replays are exact on one build (tested), but a code made
  by a different version, or on a CPU whose maths library rounds `sin()` differently, may fail its replay
  check and be refused rather than raced. Tilt balancing is off in races (only touches are logged).
- **Season pass XP pacing** (3,975 XP for all 30 tiers, about 50–60 runs per event) is a first guess,
  not tuned from play data.
- **Translations are machine-written** (19 languages) and cover Retro Highway (plus the shared screens it
  shows) only; the other nine games and the main menu/settings stay English. The Japanese font holds only the
  kanji `ja.po` uses: re-run `tools/subset_fonts.py` after changing Japanese text.
- **Device coverage:** Android API 36 emulator (1080×2400, software GPU) only. The emulator runs at a
  low frame rate, so 60 FPS on low-end phones is not yet measured on real hardware.
- **Generated levels** are validated for solvability, not hand-tuned for difficulty curve. Some
  later levels may feel uneven.
