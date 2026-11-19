# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project status — read first

The code is the **v0.7 "Piatra și Apele" prototype**: a single-player, offline 2D medieval build/dig/water-puzzle game for Android, built with Godot 4.7.2 and GDScript.

[docs/PLAN_TOTAL_DEZVOLTARE.md](docs/PLAN_TOTAL_DEZVOLTARE.md) (working name **Keepfall**) proposes replacing this direction with a KAG-like mobile team PvP siege game. Under that plan, v0.7's `main.gd`, `game_hud.gd`, `character_visual.gd`, the AI-painted atlases and the version-named tests are to be archived, and a new `sim/` / `presentation/` / `net/` layout is to be built (plan §16.2, §24). Before you do substantial work, check whether the user has confirmed the pivot (plan §23). Don't add features to the v0.7 systems unless asked. The older plan, `docs/PLAN_DEZVOLTARE_PIATRA_SI_APELE.md`, and the per-version reports `docs/*_V0x.md` are archive material.

Process preferences recorded in the new plan: ship a playable build every week, check that a feature is fun before polishing it, keep one living design document plus a short changelog instead of a long verification report per version, and name tests after rules, not versions.

This folder is **not a git repository yet**; creating one is step 1 of plan §24.

## Commands

The Godot engine is a portable copy in `.tools/godot/` (gitignored). Use the `_console.exe` build for anything headless, so output reaches stdout and the exit code is kept.

```powershell
# Run the game (launches the main scene with the portable engine)
.\Joaca.cmd

# Run the full test suite (stops at the first failing script)
.\Teste.cmd

# Run a single test script
.\.tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://game/tests/test_hydraulics.gd

# Re-bake the character visual caches (game/assets/*-visual-v6.res)
.\.tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/bake_character_visuals.gd
```

- `Teste.cmd` contains a hard-coded list of test names. **A new test file isn't run until you add it to that list.**
- Each test is a `SceneTree` script. It prints `<Name>: N checks, M failures`, reports each failure with `push_error`, and exits with `quit(1)` if anything failed.
- `main.gd` reads these user args (passed after `--`): `--play-test` starts the seed `MOARA-2026`, `--capture=<path>` saves a screenshot after 12 physics frames, `--capture-mobile` forces the touch HUD profile, and `--capture-puzzle` sets up a staged puzzle state.
- Export presets in `export_presets.cfg`: "Android" (APK; ARMv7 + ARM64; signed; `permissions/internet=false`) and "Windows Desktop". The export path and `version/code` / `version/name` are hard-coded to v0.7, so bump them for each new build. Signing credentials belong in the gitignored `export_credentials.cfg`. Exports exclude `docs/`, `art/`, `game/tests/`, `tools/`, `builds/` and `.tools/`.

## Architecture (v0.7)

**`game/main.tscn`** is the only scene. It is just a `Node2D` with `game/main.gd` attached. Everything else (tilemap, camera, canvas layers, HUD, background) is built in code in `_ready()`. Don't look for `.tscn` files for the subsystems; there are none.

**`game/main.gd`** is a ~1,700-line monolithic controller. It owns player state and physics, keyboard input, combat, projectiles, quests, saving and loading, the camera, effects, and most of the world drawing (`_draw()`). Key points:
- Player movement is custom AABB-vs-tile-grid collision (`_move_body`, `_blocked`, `_floor_contact`). It does not use `CharacterBody2D` or the physics engine. One-way wooden platforms and ladders are handled there too (`_drop_support_y`, `_on_ladder`).
- Enemies and arrows are plain `Array[Dictionary]`s, not nodes. `PAEnemyDirector.update(game, delta)` receives `main.gd` itself and reads and changes its fields through duck typing.
- The water simulation runs on a fixed 0.2 s accumulator (5 Hz) inside `_physics_process`, separate from the 60 Hz physics.
- `Engine.max_fps` is capped at 30 on mobile.

**`game/ui/game_hud.gd`** (`PAGameHUD`) is one `Control` that builds the menu and the touch controls in code and draws the touch buttons itself in `_draw()`. It talks to `main.gd` only through signals, which are connected in `main._ready()`. It handles multi-touch pointer ownership itself (`_begin_pointer`, `_end_pointer`). `main.gd` reads `hud.touch_move` every physics frame.

**`game/core/`** holds pure data and rules, with no rendering. Every class is a `RefCounted` with a `PA*` `class_name`, and the code loads them with `preload` constants, not by class name.
- `world_state.gd` (`PAWorld`): the tile grid, stored as a `PackedInt32Array`, with the `Cell` enum, build costs, inventory and the `metadata` dictionary. All build and dig validation lives in `placement()`, `removal_preview()` and `remove_cell()`. Each returns `{valid, reason, ...}`, and `reason` is a Romanian message shown in the UI. `serialize()` and `restore()` are versioned and strictly validated, so corrupt saves are rejected rather than partly loaded.
- `world_generator.gd` (`PAWorldGenerator`): a deterministic world generated from a seed string, using `stable_hash` and its own `StableRng`. `validate()` checks reachability with a traversal graph built from the player's jump and run constants. **`BODY`, `JUMP_SPEED`, `GRAVITY` and `RUN_SPEED` are duplicated in `main.gd` and `world_generator.gd`, so keep them in sync, or validation will approve routes the player can't actually travel.** Bump `VERSION` when the generated output changes; tests assert its value.
- `expedition_generator.gd` / `expedition_layout.gd`: the v0.7 mines (8 layout variants picked by seed) and the optional objectives.
- `hydraulics.gd` (`PAHydraulics`): basins, valves, the wheel gate and the float platform, using integer volumes. It is deterministic and conserves volume, and it has its own versioned `serialize()` / `restore()`.
- `character_roles.gd`: the stats for the `builder`, `sword` and `archer` roles.

**`game/render/`** holds the drawing helpers: the procedural pixel background, the fort and cave detail, the world-art tile atlas, and `character_visual.gd`, a procedural rig of ~1,000 lines that slices and animates the AI-generated character atlases.
- Character frame analysis, which scans each atlas's alpha at load, is slow. It is therefore **baked offline** into `game/assets/<role>-visual-v6.res` by `tools/bake_character_visuals.gd`. `character_assets.gd` is the single source of asset paths for the game, the baker and the tests.
- At load, the cache is checked only against `BAKE_SCHEMA_VERSION` and each atlas's path and size. If you change the frame analysis in `character_visual.gd`, or swap an atlas for one of the same size, bump `BAKE_SCHEMA_VERSION` and re-bake. Otherwise the stale cache loads silently. If the cache is invalid, the game falls back to slow runtime analysis.

**Saves** go to `user://world_v1.json` (`main.SAVE_PATH`). The game saves automatically when it is paused, loses focus or is closed (`_notification`), and F5/F9 save and load manually. Integration tests instantiate `main.tscn`, set `game.save_path` to a dedicated `user://…-test.json` before or right after adding it to the tree, call `set_physics_process(false)`, drive private methods directly (`_change_mode`, `primary_action`, …), and delete their files afterwards. Follow the same pattern so tests never overwrite the player's save.

## Conventions

- Use strict static typing everywhere: typed `var` and parameters, return types, and typed loop variables (`for role_id: String in …`).
- Code, identifiers and comments are in English. **Player-facing strings are hard-coded Romanian** (HUD labels, toasts, validation `reason` messages); there is no localization layer.
- Rendering uses `gl_compatibility` for both desktop and mobile, nearest-neighbour texture filtering, and a 1280×720 base viewport with `canvas_items` stretch and `expand` aspect. The reference device is a Samsung Galaxy J4+ (Android 7+, OpenGL ES 3.0); performance on it has never been measured.
- `.tools/` holds the portable engine plus hundreds of old logs, fixtures and capture scripts from earlier versions. It is scratch space, not source. `builds/` holds the APKs and preview videos and carries a `.gdignore`. `art/` holds the concept art, screenshots and the exact image-generation prompts per version.
