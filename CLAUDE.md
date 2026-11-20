# CLAUDE.md

Guidance for Claude Code in this repository.

## Project status — read first

**Keepfall**: a mobile 2D castle-siege game (KAG-like team PvP, Terraria-like pixel look), Godot 4.7.2 + GDScript, GL Compatibility, Android first. The pivot from the old "Piatra și Apele" water-puzzle prototype is **confirmed**. The master plan is [docs/PLAN_TOTAL_DEZVOLTARE.md](docs/PLAN_TOTAL_DEZVOLTARE.md) (Romanian), and phases with gates are in its §22. **Phases 0 and 1 are built** (v0.2.0, see [CHANGELOG.md](CHANGELOG.md)): Conquest 3v3 offline vs bots with Knight/Archer/Builder, blueprints, team doors and the simulation lab. Phase 1's gate (human playtests: 7 of 10 want another match, 30 FPS on a Galaxy J4+) is still open. v0.3.0 adds LAN multiplayer and a dedicated server (Phase 1b, free: no hosted backend), Sound Forge audio and offline progression (profile, titles, daily quests). The owner asked (2026-11-20) to continue through all phases with Claude making the decisions and **zero monetary cost**: prefer free tools, free tiers and self-hosting; the Google Play fee is the only unavoidable cost and is raised only when needed.

The owner decided that Claude does all development **and all art** (via Pixel Forge, no AI-generated images in the game), the setting is global (no Romanian folklore), and in-game text is English. Talk to the user in Romanian; code, identifiers and comments are in English. Ask the user only for non-delegable things: accounts, payments, publishing, testing on a real phone.

The old v0.7 code lives in `_legacy/` (has `.gdignore`, not loaded) and in git tag `arhiva-piatra-si-apele-v0.7`. Don't extend it. The `docs/*_V0x.md` files and the old plan are archive material.

Process: ship a playable build every week, prove a feature is fun before polishing, name tests after rules (not versions), and keep one living plan plus a short changelog instead of long per-version reports.

Source of truth: private GitHub repo `r-k-blank/keepfall` (`origin`, branch `main`), pushed with the `gh` CLI (installed at `C:\Program Files\GitHub CLI\gh.exe`, logged in). GitHub Actions (`.github/workflows/ci.yml`) runs the rule tests and a 4-match lab with `--strict` on every push, within the free minutes.

## Commands

The engine is a portable copy in `.tools/godot/` (gitignored). Use `Godot_v4.7.2-stable_win64_console.exe` for anything headless, so output reaches stdout and exit codes are kept.

```powershell
.\Teste.cmd                         # all rule tests (auto-discovers game/tests/test_*.gd)
.\Teste.cmd --only=structure        # one suite (substring match on file name)
.\Lab.cmd --matches=10              # simulation lab: all-bot matches, balance, stuck bots (--strict for CI)
.\Server.cmd                        # headless dedicated server (UDP 24750); clients use JOIN LAN / JOIN IP
python tools/pixelforge/build.py    # regenerate ALL art into game/assets/generated/ (commit the output)
.\tools\build_android.cmd           # art -> import -> tests -> debug-signed APK in builds/
.\Joaca.cmd                         # play on PC
# After adding class_name scripts or new PNGs, run an import so the class cache updates:
.\.tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import
# Visual check (needs a window, not --headless). --frames counts SIMULATION ticks:
.\.tools\godot\Godot_v4.7.2-stable_win64_console.exe --path . --resolution 1480x720 -- --demo=collapse --capture=out.png --frames=44
```

`main.gd` user args (after `--`): `--match` (`--class=knight|archer|builder`, `--difficulty=0..2`, `--build-time=`, `--war-time=`), `--spectate` (`--follow=ID`), `--sandbox`, `--seed=`, `--touch-ui` (force touch controls on PC), `--capture=PATH --frames=N`, `--demo=collapse|dig|build` (sandbox), `--teleport=X,Y` (cell coords), `--host` (with `--match`: also host on the LAN), `--join[=ADDRESS]` (find a LAN host or connect to one), `--server` (with `--headless`), `--siege`/`--duel` (with `--match`), `--screen=pause|help` (open a screen for captures). Without args the menu opens over a live all-bot match.

Android emulator: AVD `FridgeChef_API_36` (x86_64 with ARM translation). **Start it with `-gpu host`.** With SwiftShader, Godot's canvas shader fails to link (uniform limit) and the screen stays black. `adb shell settings put secure immersive_mode_confirmations confirmed` skips the full-screen dialog.

## Architecture

Strict layering. `game/sim/` must never reference presentation, UI or nodes.

- **`game/content/blocks.gd` (`KFBlocks`)**: block ids (stable, append-only; they'll go over the network), per-block tables (SOLID, NATURAL, PLACED, HP, SPAN, ATLAS_ROW, WOODEN, COSTS, DROPS, DEBRIS) and `joins()` for autotiling. Team doors (`DOOR_RED/BLUE`) are solid only for the other team: always use `blocks_team(id, team)` for collision, never `SOLID` alone. `classes.gd` (`KFClasses`: health in half hearts, speeds, specials, hotbars), `items.gd` (`KFItems`: tools are negative ids, blueprints at -100 and below), `blueprints.gd` (`KFBlueprints`: text shapes, bottom-up build order, mirrored for blue), `teams.gd`.
- **`game/sim/`**, pure `RefCounted` simulation:
  - `world_grid.gd` (`KFWorldGrid`): `PackedByteArray` cells/walls/damage. Out of bounds reads as BEDROCK. Changes are collected as dirty cells and drained by presentation (`take_dirty()`).
  - `world_gen.gd` (`KFWorldGen`): deterministic. It uses its own FNV hash and xorshift RNG so maps don't change with engine versions. **Bump `VERSION` when output changes.** Trees are kept ≥4 columns from the spawn column 40, and the demo structures sit at x=51..66; tests rely on both.
  - `structure.gd` (`KFStructure`): support strength per placed block. Natural terrain anchors. Support passes up for free and costs 1 sideways or down, capped by the block's SPAN. Ladders only support ladders. Only the touched component is recomputed, and the unsupported cells come back as chunks.
  - `body.gd` (`KFBody`): kinematic AABB vs grid, positions are **feet** (bottom centre). Per-pixel stepping, one-tile auto step-up, one-way surfaces (platforms and the top rung of a ladder).
  - `player_sim.gd` (movement incl. the wall hop, health, class state), `falling_chunk.gd`, `intent.gd` (device-independent input; bots produce intents too), `session.gd` (`KFSession`): owns the rules (`can_place`/`can_dig` return enum reasons), damage (`hit_player`: friendly fire off, shields, phases), deaths/respawns, projectiles, temporary blocks (rope, scaffold), blueprints, the smart cursor, tree felling and chunk spawning. It emits `events` that presentation drains.
  - `combat.gd` (`KFCombat`): class actions (sword charge levels, shield, bombs, Shield Rush, bow stages and auto-aim, dagger, Rope Arrow, pickaxe strikes, hammer repair, Scaffold). `projectile.gd`. Bombs never damage natural terrain (craters trapped everyone).
  - `conquest.gd` (`KFConquest`, held weakly by the session): phases, build barrier, flags, captures, no-build zones, kill tie-breaker. `map_gen.gd` (`KFMapGen`): mirrored maps; bump `VERSION` when output changes.
  - `match.gd` (`KFMatch`): session + bots; used by the game, the tests and the lab. `bots/nav.gd` (A* over feet cells, edges generated from the grid, so no graph rebuilds), `bots/bot.gd` (decisions at 4 Hz, motor control every tick, castle plan, waves, escorts, shield logic, trapped-bot respawn), `bots/heap.gd`. Bots never tunnel through natural ground and approach far goals through surface waypoints.
- **`game/presentation/`**: `pixel_viewport.gd` renders the world into a SubViewport scaled by an integer (target ~228 art px tall). `world_view.gd` owns the terrain (TileMapLayers, mask-based autotile, plus a decoration layer: `KFTerrainView.deco_for()` picks a deterministic tuft/flower/pebble for open-sky air above natural ground), the parallax background (`background_view.gd`: linear-filtered sky gradient, sun, six 512 px layers, drifting clouds; fill colours must match the bottom rows in `backgrounds.py`), characters (`character_view.gd`: class sheets + JSON from Pixel Forge, rotating bow, carried flag), projectiles, `props_view.gd` (tents, flags, build barrier, explosion flashes), chunk views, particles, the target marker (cell, blueprint ghost, arrow arc), the camera and lighting. `light_map.gd` is pure logic, recomputed in a window around changes; a test proves it equals a full recompute. It is drawn via `light_view.gd` + `light.gdshader` (multiply).
- **`game/ui/`**: `KFUIRoot` is a CanvasLayer at the same integer scale. `touch_router.gd` is pure logic: one owner per finger from press to release, so UI touches never reach the world. `touch_controls.gd` handles raw multi-touch and converts to world cells (Bresenham line for drags). The hotbar accepts clicks only on its slots (`_has_point`). `overlay.gd` (menus, respawn class picker, pause, results) registers its buttons in the touch router (`buttons`, `modal`, `release_at`) so the same buttons work with mouse and touch. `hud.gd` consumes session events for the kill feed and announcements. Frames come from `ui_skin.gd` (`KFUISkin`: nine-slice panel/plate/button textures drawn with `canvas_item_add_nine_patch`; margins mirror `NINE` in `uikit.py`). `KFPixelText` has the dense 3x5 font (`draw`) and the 5x7 variable-width display font (`draw_big`, widths in `font_big.json`). `test_visuals.gd` checks that menu buttons fit and never overlap on common screen sizes: rerun it after layout changes.
- **`game/input/input_router.gd`**: keyboard + mouse + touch → one `KFIntent` per physics tick.
- **`game/net/`**: `net_codec.gd` (binary messages, unit-tested), `net_host.gd` (authoritative host: remote players replace bots, intent queues with redundancy, 30 Hz snapshots, reliable block deltas read from `world._dirty` before presentation drains it, UDP broadcast discovery, `restart()` for server rotation), `net_client.gd` (replica session rebuilt from the seed + live cells, own movement predicted and reconciled by replaying unacknowledged inputs). Remote intents enter through `KFMatch.external_intents`.
- **`game/meta/profile.gd`** (`KFProfile`): offline XP/levels/titles/mastery, daily quests rolled from the date, tips seen; JSON in `user://profile.json`.
- **`game/presentation/audio.gd`** (`KFAudio`): pooled players, distance fade from the focus, event → sound mapping, music per phase, settings in `user://settings.cfg`.
- **`tools/pixelforge/`** (Python + Pillow): `tiles.py` (atlas: column = 4-bit exposed-side mask, row = material*3 + variant; material order must match `KFBlocks.ATLAS_ROW`), `characters.py` (all classes: modular layers, per-layer outline, tool rotated around the shoulder; the bow is a separate sheet rotated in-game), `props.py` (arrows, bombs, flags, tents), `ui.py` (3x5 font, touch rings, hearts, icons), `uikit.py` (display font, logo, nine-slice frames, mode icons), `deco.py` (surface decorations, one sheet per biome with the same layout), `backgrounds.py` (every biome from its palette), `sfx.py` (Sound Forge: numpy-synthesised WAV effects), `music.py` (composed loops, encoded to OGG with ffmpeg). Use `stable_seed()` (crc32), never Python `hash()`, which is salted per process.

## Conventions and gotchas

- Use strict static typing everywhere (typed vars, params, returns, typed loop variables). A ternary that yields an array literal is untyped at runtime; assign it with if/else when the target is `Array[T]`.
- Packed arrays stored inside an `Array` are copy-on-write. Use plain nested `Array`s for buckets you append to through an index.
- Player-facing strings are English (global game).
- Export: `include_filter="*.json"` is required (character metadata). `_legacy/`, `docs/`, `art/`, `tools/` and `game/tests/` are excluded. Package `com.keepfall.game`, target API 36, minSdk 24. Bump `version/code` and `version/name` in `export_presets.cfg` per build. AAB, Gradle build and a release keystore are still to do (needed for Play).
- `.cmd` files must stay CRLF (enforced by `.gitattributes`).
- The simulation ticks at **30 Hz** (`physics_ticks_per_second`). Never hard-code 1/60: use the dt passed in (`session.last_dt` for bots). Motion uses trapezoidal integration (average of start and end velocity) so heights and arcs don't depend on the tick rate; presentation draws `prev_pos.lerp(pos, Engine.get_physics_interpolation_fraction())`.
- Performance budget is a Galaxy J4+ (measured 22 FPS on v0.3.0, before the 30 Hz work). `--bench=SECONDS` prints frame/sim/bot costs; the lab prints worst tick. Bot path searches are sliced (`KFPathSearch`, one shared slot per tick) and `KFNav` reads `world.cells` directly: keep hot paths free of cross-object calls.
- If `--import` (or `toolsuild_android.cmd`) hangs after "Loading docks", a stuck `adb`/emulator is blocking the editor's Android plugin: kill `adb.exe` (and the emulator) and retry.
