# Testing — Retro Arcade Studio

## How to run

```bash
cd ~/Documents/Practice/retro-arcade-studio
G=~/Applications/Godot.app/Contents/MacOS/Godot
$G --headless --path . --import                                       # refresh the class cache
$G --headless --path . res://tests/test_runner.tscn                   # all suites
$G --headless --path . res://tests/test_runner.tscn -- --only=tank    # unit tests + one game
$G --path . res://tests/test_runner.tscn -- --screens                 # windowed, saves tests/screenshots/
$G --path . res://tests/perf_probe.tscn -- --secs=15 --uncapped       # performance probe, all games
$G --path . res://tests/perf_probe.tscn -- --layouts                  # 4 screen sizes, contact sheets
```

Performance probe on a device (debug build exported with `tests/` included):

```bash
adb shell run-as com.retroarcadestudio.arcade sh -c 'echo --secs=15 > files/perf_probe.flag'
adb shell am start -n com.retroarcadestudio.arcade/com.godot.game.GodotAppLauncher
adb logcat -s godot:V | grep "fps "
```

The process exit code is the number of failed checks. A 45-minute watchdog stops a hung run (the full v1.3 suite took about 16 minutes on an M1 Pro; the suite has grown since, so split it with `--only=` and `--save=` on slower machines).

## Latest result

**3431 checks passed, 0 failed** (headless, Godot 4.7.2, macOS, 31 Dec 2026, with online multiplayer: 366 online checks in `--only=online`, 20 rules tests + 5 splicer tests on the Database emulator, two-client e2e for 5 games + host leaving + crews, and a web check in headless Chrome).

Headless runs use a wide landscape viewport, while windowed runs use the portrait 405×720 phone
window. Every game is therefore exercised at two very different aspect ratios.

| Suite | What it verifies |
|---|---|
| All scripts compile | Every `.gd` under `framework/` and `games/` loads |
| Framework units | Save/load/corruption/cloud merge, score tables, coins, shop, equip, upgrades, achievements, daily seeds, payouts and streaks, level unlocks, missions, monetization rules and caps (new-player grace, 3-minute gap, per-session cap, Remove Ads, safe restore), audio synthesis |
| Screens | Every visible button on every screen is wired to an action. The suite claims the bonus, buys and equips a skin, takes a rewarded ad, flips settings toggles and choices, adjusts volume and opens the reset confirm |
| Touch drag scrolling | A finger drag that starts on a button scrolls the list and doesn't press the button, even at the end of the list. A plain tap still presses it |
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

### v1.1 suites (`tests/extra/*.gd`)

Extra suites are picked up automatically. `--only=<key>` runs the ones whose file name starts with
that key, and `--save=<name>` gives parallel runs separate save files.

| Suite | What it verifies |
|---|---|
| framework_features | Difficulty default/remembered/score keys, hub selector, daily forced to Normal, per-difficulty score tabs; seasonal event dates, year keys, tiers paid once, badge, game-over line; gamepad + P1/P2 input map, Start pauses, two-player swipe zones |
| snake_features | Difficulty speeds and rocks, rival snakes (roam, trapped → food, respawn, biting a rival ends the run), boss hearts and defeat, 30 tower floors (deterministic, boss every 5th, unlocks), 2 players (halves, d-pads, P2 keys, winner, draw, unranked); joystick scheme (nearest-of-4 mapping, dead zone, no reversal, hub setting saved, 2P unchanged); profile frames/titles (unlock rules from achievements, tower floors, boss kills, high scores, event badge; picks saved; hub card, profile screen, game-over card) |
| blocks_features | All 32 puzzles solved within par by their stored solutions on the real rules, fail when pieces run out, stars, unlocks, difficulty; avatars (pick saved, shown on hub and game-over card) |
| bricks_features | Levels 51–100 valid with bosses, difficulty, share-code round trip and rejection of corrupted/truncated codes, editor painting, slots, test-play as practice |
| highway_features | Paint and wheels, time trial checkpoints and scoring, police chase, difficulty |
| balloon_features | 40 courses, finish and stars, missions, magnet, difficulty |
| maze_features | Endless lava run, magnet, spike traps, combos, difficulty |
| tank_features | Stages 51–100, 6 weapons and ammo, co-op controls and shared lives, difficulty |
| tank_custom | Map rules (one core, one start, 1–3 spawns kept away from both, core reachable from every spawn via `TankLevels.core_reachable`), `TK1-` share-code round trip and rejection of corrupted/truncated/foreign codes, editor painting/erasing/markers/slots/copy/paste, playing a custom map as practice, boat over water, expiry (stranded tank can only leave the water) and the hit it absorbs, all 6 chassis' stats applied, Daily forced to the Ranger, co-op sharing one chassis, buying and equipping tanks in the shop |
| circus_features | Practice checkpoints and level stepping, 4 power-ups, missions, tilt path, difficulty |
| bomb_features | Battle vs CPU bombers (dodging, best of 3), 2 players, Crate rush, Gem dash, controller walking and bombing, difficulty |
| gold_features | Levels 76–150 reachable, free level select, zoom and camera, guards carry and drop gold, difficulty |

### v1.3 suites (`tests/extra/*.gd`)

| Suite | What it verifies |
|---|---|
| tank_depth | 250 stages; stages 1–100 identical to v1.2 (md5 fingerprint); stages 101–250: core reachable from every spawn, mirror-symmetric, core present and start/spawns clear, a boss every 10 with twin bosses on 150/200/250, 150 distinct arenas, deterministic, more heavies and snipers; stage 250 loads in the game |
| bricks_depth | 250 levels; levels 1–100 identical to v1.2 (fingerprint); 101–250 well-formed and breakable, fit 12 rows, a boss every 10, 150 distinct layouts, deterministic, more 3-hit bricks, all 16 patterns used; levels 187 and 250 load (the existing 1–N check in bricks_features now covers all 250) |
| maze_depth | 15 power-ups with timing/colour/icon; mazes 1–100 identical to v1.2 (fingerprint); none of the new ones before maze 30, 1 bonus pickup per maze from 30 and 2 from 70, all 5 kinds spawn, unlock order respected, placed on reachable floor away from start/exit/stars/power-ups/treasure/traps/pads, deterministic; in play: Slow-mo halves mazeling speed, Heart (+1 life, cap 5, +10 s in Time trial), Coin rain (coins on open floor; bonus coins when full), Reverse (mazelings flee, tagging scores and sends them home), Key (opens the shortcut wall as a runner-only passage; bonus when there's no shortcut); tutorial and achievement |
| circus_show_editor | Physics constants shared with the game; placement rules; `CJ1-` codes round-trip, compact, whitespace, corrupted/truncated/garbage/foreign/impossible-piece codes rejected; world building (merged surfaces, hazards, finish); the autopilot solves 5 hand-made and 4 generated shows and **the game's `circus_bot` replays each plan in the real game without losing a life**; impossible and empty shows are rejected; tap/hop rules on a tightrope; editor UI (hub mode, 6 slots, 8 brushes, tap and drag painting, refused mid-air hoop, paging, saved slots, Check, copy only when passable, paste into a slot, Play as practice, win, Menu returns to the editor, back to the hub) |
| circus_ghost_race | `CJR1-` codes round-trip (level, score, length, flags, events), every single changed character refused, truncated/extended/garbage/show codes refused, newer versions named, impossible contents with a valid checksum refused, a forged score refused by the replay; one-touch runs on 6 levels (all five acts) and two-hand runs (holds, side changes, releases, hop swipes) recorded live on variable frames and **replayed headless to the same score, length and finish, identically twice**; racing a ghost (rival replayed first, live lead/lag both ways, result by score with both scores, own code offered, counted), a damaged ghost param doesn't crash; race screen (code box, damaged code explained and refused, rival preview, Race!, Record, level limit, Menu returns) |
| circus_camp | 5 structures / 14 levels with rising costs; coins spent, star gates (needed, not spent), max level, unknown ids; full-camp perks and caps (also with an edited save); written to the save file, cloud merge never lowers a level; perks only in Continue / Grand show: +1 life, +15% power-ups, +8% coins and +15 per act (result line), Grand show net, none in Practice or races; camp screen (cards, build, captions, refusal, buttons wired) |
| bomb_season_pass | 30 tiers with rising XP (3,975 in all), 25 coin tiers and 6 cosmetic tiers, cosmetics are earn-only (never sold, no store product), run XP rule; seasons from `seasons.gd` dates (none off-season, next event named, fresh pass per event key); coins and cosmetics paid on reaching a tier, nothing past 30, Season legend stat, saved per season; next season starts at 0 and owned cosmetics pay 150 coins; Skins shows how to earn locked items and never offers to buy them; game over pays XP and lists it, test mode doesn't; hub card and pass screen (30 tiers, rules, no buy buttons, off-season text) |
| highway_garage20 | 20 vehicles, 8 new ones, 20 distinct stat sets and body shapes, every shape drawn; Comet fastest, Zippy nimblest/slimmest, Bastion alone with 2 shields, Gala long and slow to turn; on the road: shields, Comet out-runs Apex, scooter changes lanes fastest and limousine slowest |

Existing suites were updated where they pinned old totals (tank_features and bricks_features read the
count from the level data; maze_gap_features accepts more than 10 power-ups).

### v1.4 suites (`tests/extra/*.gd`)

| Suite | What it verifies |
|---|---|
| highway_garage37 | 37 vehicles, 17 new ones with unique ids, body shapes (all drawn) and stat sets; new stats stay in range (Comet fastest, Zippy nimblest, Bastion alone with 2 shields); prices between 300 and the Comet's, quicker/tougher costs more; tanker longest, kart shortest; buying with coins; the Garage lists them; every new vehicle drives with its own stats, size and shields and draws; Nitro out-runs the tractor |
| tank_collection | 17 tanks in the shop and CHASSIS, every new one drawn, 9 shell types; 13 coin tanks in rising price, 4 earned at stages 50/100/150/250; clearing stage 50 earns the Otter only, older saves past 150 get Frostbite and Titan, earned tanks show how to earn them and can't be bought; abilities in play: piercing, freeze (and its wear-off), ricochet off steel, blast shells clear steel, rear shells, self-repair up to full armour, amphibious vs Ranger on water, Aegis/Phantom spawn shields, Blaster rockets every life |
| bricks_levels500 | 500 levels (now part of 1,500); 1–250 identical to v1.3 (fingerprint); 251–500 well-formed and breakable, fit 12 rows, 25 bosses, 250 distinct layouts, deterministic, all 20 patterns used; toughness keeps rising (201–250 < 301–350 < 451–500) without a steeper ramp; levels 251, 433 and 500 load, the boss on 500 is tougher than on 250; unlock 499→500, star totals, level select shows 1–500 and "/ 1500 stars", hub too |

highway_garage20, tank_custom and bricks_depth were updated to accept the larger totals (and tank_custom
checks the new shell types).

### Events, community levels and Weekly Cup (`tests/extra/*.gd`)

| Suite | What it verifies |
|---|---|
| balloon_events | `WeekClock`: ISO week keys across year ends (2026-W53, 2027-W01, 2025-W01, 2020-W53), weekdays, Mondays, 800 days of week numbers, countdown to Monday 00:00, stable FNV-1a hash checked against values computed outside Godot. Sky events: 5 events with rules, rising tiers and a badge; one event per Monday–Sunday week, a new one on Monday, time of day irrelevant, each event once per 5 weeks and equally often over 10 years, deterministic, schedule of the next 4; tiers pay once per week, the top tier earns the badge (counted again in a later week). In play: Night Flight (night sky, x1.5 pops), Wind Storm (warning then gust push), Reverse Gravity (release rises, hold sinks, soft ground, spiky ceiling), Golden Rush (75 s timer, only gold, +1 coin each), Boss Kite (fires thorn seeds that pop you, every pop hits it, bringing it down wins +1000); events force Normal and the Classic balloon; hub card, events screen (title, live countdown, tiers, schedule, badges, buttons wired), Play starts this week's event and Menu comes back |
| bricks_community | `BB1-` codes: 300 random walls with every brick type and sliding rows round-trip (≤ 110 chars), codes found inside the share message or split over lines; every single changed character refused, truncated/extended/garbage/foreign (`TK1-`) refused, a `BB2-` code asks for an update, forged codes with a valid checksum but a bad version, brick type, row flag or row count refused, steel-only walls refused with a reason. Editor: every brick type and a sliding row painted and saved, Share sends the code, Import dialog explains a bad code, confirms a good one and loads it into the slot, test-play uses every type. Level of the day: same wall for the same date, fixed seed hash, 730 days all pass the reachability/quality check without the fallback, 730 different walls, never the same two days running; the checker finds sealed bricks, steel on sliders, too many bombs, malformed rows; the run plays today's wall on Normal, pays the first clear once a day and offers the code |
| blocks_cup | Weekly Cup: one cup and seed per ISO week (Mon–Sun), a fixed hash of the week key, 104 weeks all different; 3 attempts then none, best counts, a new week resets and files last week's best, a run that started last week counts for last week; two attempts get the same 40 pieces whatever seed is asked for, next week differs; `ra-block-cup` (week period, optional) gets the week's best even after a weaker attempt, a missing board fails quietly with nothing queued and the local best kept, offline posts still queue; Play again after the last attempt goes back, a 4th attempt can't start; hub card, cup screen (countdown, best, pips, wired buttons, "No attempts left"), board button |

### Tank Cup, 1,500 brick levels and 19 languages (`tests/extra/*.gd`)

| Suite | What it verifies |
|---|---|
| tank_cup | Tank Cup: one cup, seed and arena per ISO week (Mon–Sun), its own hash (not the Block cup's), 104 weeks all different with 60+ different arenas, arenas are stages 21–250 and never boss stages; the most any of those weeks can score is under the 100,000 cap of `ra-tank-cup`; waves fixed per week, 6→20 tanks, bosses on waves 5 and 10, heavier later; 3 attempts, best counts, own save section, new week files last week's best, late runs count for their week. In play: Normal, the week's arena, stock Ranger with no upgrades, 3 lives, wave 1 is the week's wave 1, clearing a wave pays 500 × its number, the next attempt gets the same arena whatever seed is asked for, clearing wave 10 wins (+5,000 + lives bonus), next week differs. Board: weekly, optional, cap; posts the week's best, missing board fails quietly, nothing queued, over-cap refused, no 4th attempt; hub card, cup screen (arena, countdown, best, pips, wired buttons), board button |
| bricks_worlds | 1,500 levels; 1–500 identical to the 500-level build (fingerprint); all 1,000 pack levels 501–1500 pass the Level of the day check (boss walls included), fit 12 rows, 100 bosses, steel ≤ a quarter, ≤ 10 bombs, 3+ kinds; packs fingerprinted (same on every run) and generated twice identically; 1,500 distinct layouts; later packs tougher; 30 named worlds of 50, an old save at level 500 keeps its stars and opens world 11 on clearing 500, stars per world; levels 501 and 1500 load (1500's boss 600 hp, 500's unchanged); Level select → world picker (30 worlds, locks, stars out of 4,500, wired buttons), locked world stays shut, a world opens its own 50 levels and starts one |
| highway_languages | 19 languages (18 .po files): device locales map to each, no missing or empty keys in any language, format markers kept, every character of every translation and every language name has a bundled font (never only a system font, for the web), fonts for 9 scripts bundled under 1.5 MB, titles switch to Nunito for ru/tr/vi; language screen lists Auto + 19 in their own scripts with the machine-translation note, picking Malayalam saves it and the hub rebuilds in it, Arabic mirrors the layout, Japanese doesn't; each language switches the hub |
| highway_text_fit | Every Retro Highway screen (hub, career, language picker, garage, awards, high scores, upgrades, leaderboards, how to play, the run's HUD, pause, restart confirm, game over) in all 19 languages at a 360 px phone: no visible text is still English (checked against the same screen in English; vehicle names, the game's name, language names, numbers and deliberately identical words such as French "Missions" allowed). Menu screens also at a portrait tablet (768×1024) and a landscape tablet (1024×768, two columns): no Label is wider than its rect without wrapping, has hidden wrapped lines, or spills out of the card or button it sits on (the old mode cards pushed titles above the card and cut descriptions). `-- --langs=ml,ta` limits it while working on a language |

The test runner now also fails a run when an extra suite doesn't load (a parse error used to skip it silently).

### Online multiplayer (`tests/extra/online_*.gd`, `--only=online`; rules and two-client e2e)

| Suite | What it verifies |
|---|---|
| online_core (159) | Snapshot codec (u8/u16/s16/u32/bit sets, bad and non-base64 input refused, never past the end); room codes (no I/O, cleaning, share links), generated nicknames only; room state machine (`RaRoom`: seats, join errors for unknown / closed / other game / started / full, members coming back, who may start, 2v2 even teams and seat teams, players leaving, host gone by leaving or 6 s without snapshots, race finish order, result pack/unpack, quick-match list filtering); input gate (same / older sequence numbers dropped, per player); interpolation buffer (refuses old frames, half-way frames, stays behind the newest, snaps after a stall); online save sanitizing, New name, friends from matches with per-friend wins/losses, crew points kept per week and offline, crew board, crew names and seats; online hub for all 5 games at 360×780 and 1024×768 (quick match, make a room, join, practice, clans only where they exist, every button wired, 60 px targets, nothing off-screen), each game's lobby, 2v2 lobby Start rules, team screen, hub cards |
| online_snake (43) | Arena rules on the host (moving, queued double turns, no reversing, eating and golden food, wall and body crashes, +5 for the snake bumped into, head-on, respawn as a ghost, passing through as a ghost, leaving, 2-minute end and tied winners, deterministic), snapshots (every decoded keyframe/delta equals the host's arena, 2 of 5 lost still rebuilt exactly, damaged ones ignored, ~150 chars for 6 snakes), host + 5 guests over a lossy jittery fake network ending on the host's exact arena, the match screen vs 5 bots at 360 px |
| online_tank (36) | 60 seeds: half-turn-symmetric arenas with every spawn reachable, same map from the seed; driving, steel, half-tile turn snap, one shell at a time, hits/lives/kills, respawn shield blocking shells, bricks breaking, no friendly fire in 2v2, shells cancelling, team out / time / draw / 2v2 on time / leaving; snapshots; a 2v2 bot match over a lossy network; 2v2 practice screen |
| online_bomb (46) | Seeded maze (stone grid, clear corners, crates), lane walking with corner sliding, crates block, speed power-up, bombs (placed where you stood, one at a time, walk off but not back), fuse and range, crates stop blasts and score, power-ups, chain reactions, +5 knock-outs, start shield, last standing / time up / leaving; snapshots; 4-bot match over a lossy network; match screen, clan screen (with and without a clan) and clan points from matches |
| online_highway (38) | Same seeded road for both, always a free lane; countdown, speed, one lane per press, road edge, crashes slow you down (never out), nitro strips, finish and progress strings; winner by server finish order, distance, crashes, draw; ghost gliding; a whole bot race under 2 minutes, deterministic drives; all 69 online strings in all 18 translations; race screen at 360 px and the online hub in Tamil |
| online_brick (34) | Same seeded wall, 2-hit bricks; countdown, paddle, auto launch, brick hits, 3 lost balls out, clearing the wall; full rows send garbage rows (one gap), the other wall moves down, no double counting, the red line; winner by first clear / other out / fewer bricks / draw, clamped progress; two bots play a whole match with garbage both ways; the versus screen |
| online_team (10) | Block Master lines from Classic (and Time / Cup) go to the team week and show on the game-over card, puzzles don't, nothing without a team; the team screen offline and with a team (goal bar, members, board, cheers, share, leave) |

Rules: `sh tools/rules/test-rules.sh` runs 5 splicer tests and **20 rules tests** on the Database emulator
(stand-in shared rules + `firebase/ra.rules.jsonc`): signed-out visitors, room creation and refused bad rooms
(per-game caps, teams only for tanks, expiry window, no pre-filled seats / started rooms / snapshots), no
overwriting live rooms, member-only reads, seats, six snakes but not seven, no joining a started match, host-only
state transitions and one result, snapshots (host only, while playing, growing tick, 40 ms, size, server time),
inputs (own slot, growing sequence, 30 ms, size, not after leaving), emotes, race finishes, rematch pointer,
quick-match entries, invites, the clock, crews (creation, seats, leaving cleanly, names fixed) and crew points
(own, members only, steps, never down, week keys), other apps untouched.

End-to-end (`sh tests/e2e/run_online_e2e.sh <game> [full|host_leaves|crew]`): two headless Godot processes
sign in on the Auth emulator, the host makes a public room, the guest finds it in the quick-match list, a wrong
code is refused, the guest joins by code, the host starts, both play the real match screen with finger-like
presses, emotes arrive, and the script compares what both saw: **snake_evolution, tank_battle, bomb_maze**
(guest's last snapshot equals the host's final state, same winners; 160–200 snapshots at 8–10/s, all used),
**retro_highway, brick_breaker** (same winners and scores), **tank_battle host_leaves** (the guest ends with no
winner), **block_master crew / bomb_maze crew** (create, join by code, points in rule-sized steps, both read the
same weekly total, cheers, leaving). All passed on 31 Dec 2026. A debug web export was also played by two
headless Chrome pages against the emulators (`?emu=1&online_selftest=host|guest`): streams worked in the
browser, 159/160 snapshots arrived, both pages agreed on the result.

### Global boards suite (`tests/extra/boards_global.gd`, `--only=boards`)

| Suite | What it verifies |
|---|---|
| boards_global | With a fake JS bridge: 16 `ra-*` boards on real, recorded modes (no practice, editor, ghost race, two-player or Circus camp-perk modes), daily boards keep today only; which runs post (board's own mode, Normal only, not under the Assist slow-down), zero and over-cap scores never reach the bridge; a finished Snake Classic run posts 340 to `ra-snake-classic`, an Easy run and a Grand show post nothing, Circus Daily posts with today's date; Highway/Tank/Bomb dailies ignore vehicles and upgrades; offline posts queue (best per board) and go out once a request gets through; a request that never answers falls back after the timeout; web build with the SDK missing queues and says offline, Android/desktop say boards are on the web version; hub tile, leaderboard screen (board and period tabs, own rank and row highlighted, nothing off-screen, screenshots at 360×640 and 768×1024), game-over Leaderboard button and status line; the Web preset loads the SDK and shim |

The web path itself (shim → SDK → Firestore) is checked by hand against the emulator; see README §10b.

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
| Brick test: the sliding brick could pass under the target brick and catch the ball first (flaky in long runs) | Full v1.1 run | The check re-aims up to 4 times |
| Trampoline gaps not matched to bounce distance | Physics review | Trampolines placed at computed landing points |
| Balloon felt sluggish on release | Test | Releasing cuts upward momentum |
| Gold Escape "ladder forests" | Screenshots | Reachability fixer limited to the door's route |
| Toasts covering the in-game score, overlapping banners, unreadable HUD on bright backgrounds | Screenshots | Toast offset, single banner, HUD scrim |

## Not covered yet

- Real phone frame rate. The emulator renders with SwiftShader (a CPU-only GPU) and only has 2 GB of RAM, so its numbers are not representative. Run the device probe above on a real low-end phone before release.
- Real ad and billing SDKs (stub provider only).
- v1.1 features on a device: two fingers on the 2P controls at once, real tilt (headless tilt is always 0), physical gamepads, and how new screens look (headless runs take no screenshots).
- Balance of the new content: Tank stages 51–250, Gold Escape 76–150, Brick Breaker 51–250, Balloon courses and Snake tower floors are checked for solvability only.
- v1.3 on a device: the Circus show editor's touch painting and paging, the season pass screens and the new vehicles' drawings were only exercised headless.
- A known timing flake remains in the Brick Breaker core suite: "ball breaks a brick and bounces off it" failed once in three full v1.3 runs (the sliding brick can still intercept the ball); it passes on rerun and in `--only=bricks`.

## On-device ad and consent verification (emulator, Gradle debug build, Google test ads)

Run on 27 Nov 2026 on the Medium Phone API 36.1 emulator:

| Check | Result |
|---|---|
| Plugins load | `GodotGooglePlayBilling` and `AdmobPlugin` initialise |
| Consent, non-EEA | UMP status NOT_REQUIRED → SDK initialises → test interstitial and rewarded ads load |
| Consent, EEA (Simulate EEA) | Consent form shown at launch. "Do not consent" → OBTAINED → ads still load (non-personalised) |
| Privacy choices | Re-opens the consent form from Settings |
| Rewarded ad | Skins → Watch → Google test ad plays → reward callback → +40 coins → next ad preloads |
| Interstitial | Google test interstitial shown after a finished run (Play again), never mid-run. Closing it returns to the next run's countdown. Caps are unit-tested with a fake provider |
| Play Billing | Emulator has no Play account: "API not supported". Store reports unavailable and the purchase buttons stay hidden. **A real purchase and restore must be tested from a Play Console internal-testing track.** |
| Finger scrolling | Main menu and Settings scroll by drag. Drags never press buttons |

## Performance audit (27 Nov 2026)

`tests/perf_probe.gd` plays each game for 12–15 s with random taps and swipes, restarting on game over, and records frame times, draw calls, memory and leaks.

**Desktop (M1 Pro, windowed 405×720, vsync and FPS cap off)**

| Game | FPS | Avg frame | p99 | Draw calls avg/max |
|---|---|---|---|---|
| Snake Evolution | 637 | 1.6 ms | 4.2 ms | 58 / 59 |
| Block Master | 556 | 1.8 ms | 4.2 ms | 53 / 102 |
| Brick Breaker | 555 | 1.8 ms | 3.0 ms | 40 / 75 |
| Retro Highway | 538 | 1.9 ms | 3.7 ms | 58 / 103 |
| Balloon Pop | 489 | 2.0 ms | 3.0 ms | 124 / 124 |
| Maze Runner | 318 | 3.1 ms | 4.2 ms | 129 / 134 |
| Mini Tank Battle | 410 | 2.4 ms | 3.7 ms | 131 / 143 |
| Circus Jump | 457 | 2.2 ms | 3.1 ms | 80 / 87 |
| Bomb Maze | 448 | 2.2 ms | 3.7 ms | 144 / 159 |
| Gold Escape | 375 | 2.7 ms | 3.3 ms | 111 / 148 |

- **Memory:** about 47 MB at the menu and 60–72 MB after all 10 games, then flat. Music is generated once per track and cached.
- **Leaks:** 0 nodes leaked and 0 orphan nodes after every game, on desktop and on the emulator. The object count stays within ±50, which is cached resources.
- **Load time:** 170–210 ms per game on desktop, 220–1360 ms on the emulator (the first game includes compiling shaders).
- **Emulator** (API 36, SwiftShader, 1080×2400): 14–20 fps for every game, no matter how many draw calls it makes. That shows the software renderer is the limit, not the games. No crashes over 10 games plus restarts.

**Resolutions and aspect ratios** (`--layouts`, 360×800 20:9, 405×720 16:9, 480×640 4:3, 560×620 foldable): every HUD button and label stays on screen, no board runs under the top bar, and safe-area insets are applied. Block Master's 10×20 well and Maze Runner's tall mazes are limited by height on wide screens, which is expected. Contact sheets are saved in `tests/screenshots/layouts/`.

**Fixed during the audit**

| Issue | Fix |
|---|---|
| No FPS cap, so 90/120 Hz phones rendered up to 120 fps | `application/run/max_fps=60` |
| Screen kept awake on every screen, including menus | Kept awake only during countdown and play (`DisplayServer.screen_set_keep_on`) |
| Menus and pause redrew every frame | `OS.low_processor_usage_mode` outside play: the engine only redraws when something changes. Full rate during play |
| "Play again" or Restart turned the power mode back off, because the old run leaves after the new one starts | Only the run that set the power mode may reset it. Tests added, and checked on the emulator with `dumpsys window` |
| Audio could keep playing in the background | Master bus muted on app pause or focus loss, restored on resume |
| Sound effects synthesised on the main thread on first use, a stall of tens of ms on a phone at the first explosion | All effects are rendered on a worker thread at startup |
| Mini Tank Battle: "triangulation failed" error every frame while an enemy spawns (zero-size star) | `ArcadeIcon.paint` skips shapes smaller than 1 px |
| Maze Runner redrew about 600 wall rectangles every frame | Walls are on a cached layer, redrawn only when the maze or the layout changes |

**Pause and resume on the emulator:** pressing Home mid-run pauses the game and Android shows its audio stream as paused. Returning shows the Pause menu with the run intact. Resume runs the 3-2-1 countdown and continues. `KEEP_SCREEN_ON` is set during the countdown and play, and cleared on pause, game over and menus.

**Input:** handled in the same frame as the event, with no input queue or polling delay. Taps are 60 px or larger everywhere (unit-tested), and drags scroll lists without pressing buttons.
