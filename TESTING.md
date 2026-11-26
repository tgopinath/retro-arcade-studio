# Testing — Retro Arcade Studio

## How to run

```bash
cd ~/Documents/Practice/retro-arcade-studio
G=~/Applications/Godot.app/Contents/MacOS/Godot
$G --headless --path . --import                                       # refresh the class cache
$G --headless --path . res://tests/test_runner.tscn                   # all suites
$G --headless --path . res://tests/test_runner.tscn -- --only=tank    # unit tests + one game
$G --path . res://tests/test_runner.tscn -- --screens                 # windowed, saves tests/screenshots/
```

The process exit code is the number of failed checks. A 15-minute watchdog stops a hung run.

## Latest result

**405 checks passed, 0 failed** (headless, Godot 4.7.2, macOS).

Headless runs use a wide landscape viewport, while windowed runs use the portrait 405×720 phone
window. Every game is therefore exercised at two very different aspect ratios.

| Suite | What it verifies |
|---|---|
| All scripts compile | Every `.gd` under `framework/` and `games/` loads |
| Framework units | Save/load/corruption/cloud merge, score tables, coins, shop, equip, upgrades, achievements, daily seeds, payouts and streaks, level unlocks, missions, monetization rules, audio synthesis |
| Screens | Every visible button on every screen is wired to an action. The suite claims the bonus, buys and equips a skin, takes a rewarded ad, flips settings toggles and choices, adjusts volume and opens the reset confirm |
| Framework gameplay (Pop Lab) | Tutorial on first run, countdown, touch scoring, back button → pause, resume, auto-pause when backgrounded, game over, saved score, play again, quit, levels, next level, daily payout, interstitial only between runs |
| 01 Snake | Turning, no reversing, eating and growth, wall death, wrap-around in Endless, tail rules, obstacle layout, clock food, time-up, deterministic daily, d-pad on/off |
| 02 Blocks | Gravity, moving, walls, rotation with kicks, hard drop, line clear, combos, quads, on-screen buttons, top-out, time mode, daily garbage and piece order |
| 03 Bricks | All 50 levels valid, 5 bosses, paddle drag, launch, bounces, brick HP, steel, explosive chains, all 5 power-ups and capsule pickup, lives, level clear with stars, Continue, boss defeat, Endless |
| 04 Highway | Upgrades screen, lanes and road edges, distance scoring, boost, coins, near misses, shield, environments, night, crash, missions, never-blocked traffic, on-screen controls |
| 05 Balloon | Rise and fall, ceiling, combo targets, shield, gold, stars, gate and ground deaths, Pop rush timer, difficulty ramp, environments, all obstacle types |
| 06 Maze Runner | All 100 mazes solvable (exit and stars reachable without secrets), deterministic, difficulty ramp, secrets only the player can pass, patrol→chase on sight, catch and respawn, freeze, ghost, power-up pickup, treasure nook, exit, 3-star unlock, worlds, time trial |
| 07 Tank Battle | All 50 stages have a reachable core from every spawn, mirror symmetry, 5 bosses, joystick drive and stop, brick crack→destroy, steel vs power shells, water, barrels, spawning, enemy detection, turn and fire, obstacle avoidance, kills, all 6 power-ups, life loss and respawn shield, core loss, stage clear, survival waves |
| 08 Circus Jump | **An autopilot bot clears the trampoline, tightrope, hoops and dodge acts on the real physics without losing a life**, which proves the generated layouts are fair. Also covers platform landing and riding, pit death, hoop rim collision, level mapping and environments, and Grand Show chaining |
| 09 Bomb Maze | All 75 levels: exit hidden under a crate and reachable, start corner clear, an off-axis escape for the first bomb, 5 bosses. Also joystick walking and stopping, bomb limit, blast preview stopping at crates and stone, crate break, hidden loot, chain reactions, damage and invulnerability, enemy death, exit unlock, boss HP, Endless carry-over |
| 10 Gold Escape | All 75 levels: all gold and the door reachable under the player's movement rules, spikes avoidable, traps present, deterministic. Also run, collect, climb, locked door, dig both sides, gem reveal, hole refill, guard chase into a hole, walking over trapped guards, burying a guard, crumble and restore, spikes, unlock, worlds, timer challenge |

### Test levels

Each level-based game has a small handcrafted test layout that the suites load with `mode: "test"`:
- `BrickLevels.test_level()`
- `MazeLevels.test_level()`
- `TankLevels.test_stage()`
- `BombLevels.test_level()`
- `GoldLevels.test_level()`
- Circus Jump `act: 0..4`

## Android device testing (emulator, API 36, 1080×2400)

Every game was installed from the debug APK and played with real `adb` touch input (taps, swipes,
long-press holds and joystick drags):

| Game | Verified on device |
|---|---|
| Framework | Launch, theme, daily bonus, tutorial, pause and resume via back, auto-pause on Home and relaunch, game over, interstitial cap |
| Snake | Swipe turns, wall crash, game over |
| Block Master | Tap rotate, swipe move, hard drops stacking |
| Brick Breaker | Paddle drag, tap launch, brick broken |
| Retro Highway | Lane-change swipes, traffic, coins |
| Balloon Pop | Hold to rise, release to fall |
| Maze Runner | Swipe run collecting coins, d-pad turn |
| Tank Battle | Joystick drive, held fire cracking a brick, enemies spawning |
| Circus Jump | Taps on the trampoline act cleared level 1; a mistimed bounce failed and restarted correctly |
| Bomb Maze | Joystick to the safe pocket, bomb drop, step out of the blast, crate destroyed, player unharmed |
| Gold Escape | Joystick run, guard descending a ladder to chase |

## Bugs found and fixed by testing

| Bug | Found by | Fix |
|---|---|---|
| Native crash in Android's audio thread when a music loop started | Emulator | Padded tails on all synthesized buffers (`Audio.PAD_FRAMES`) |
| One Android back press delivered twice (pause, then instant resume) | Emulator | `Router.BACK_DEBOUNCE_MS` |
| Theme missing on modals, HUD and toasts (CanvasLayers) | Screenshots | Theme merged into Godot's default theme |
| Bomb Maze: the first bomb at the start could be unescapable | Device review → new test | Guaranteed off-axis escape pocket |
| Circus tightrope birds impossible to hop over | Autopilot test | Higher hop, lower bird bob |
| Trampoline gaps not matched to bounce distance | Physics review | Trampolines placed at computed landing points |
| Balloon felt sluggish on release | Test | Releasing cuts upward momentum |
| Gold Escape "ladder forests" | Screenshots | Reachability fixer limited to the door's route |
| Toasts covering the in-game score, overlapping banners, unreadable HUD on bright backgrounds | Screenshots | Toast offset, single banner, HUD scrim |

## Not covered yet

- Real low-end hardware frame rate (the emulator uses a software GPU).
- Real ad and billing SDKs (stub provider only).
- Mini Tank Battle local two-player (listed as a later feature).
