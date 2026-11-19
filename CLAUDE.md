# CLAUDE.md

Guidance for Claude Code in this repository.

## Project status — read first

**Keepfall**: a mobile 2D castle-siege game (KAG-like team PvP, Terraria-like pixel look), Godot 4.7.2 + GDScript, GL Compatibility, Android first. The pivot from the old "Piatra și Apele" water-puzzle prototype is **confirmed**. The master plan is [docs/PLAN_TOTAL_DEZVOLTARE.md](docs/PLAN_TOTAL_DEZVOLTARE.md) (Romanian), and phases with gates are in its §22. **Phase 0 (foundation) is done** (see [CHANGELOG.md](CHANGELOG.md)). Next is Phase 1, "the toy": Knight, Archer, bots, Conquest 3v3 offline, simulation lab.

The owner decided that Claude does all development **and all art** (via Pixel Forge, no AI-generated images in the game), the setting is global (no Romanian folklore), and in-game text is English. Talk to the user in Romanian; code, identifiers and comments are in English. Ask the user only for non-delegable things: accounts, payments, publishing, testing on a real phone.

The old v0.7 code lives in `_legacy/` (has `.gdignore`, not loaded) and in git tag `arhiva-piatra-si-apele-v0.7`. Don't extend it. The `docs/*_V0x.md` files and the old plan are archive material.

Process: ship a playable build every week, prove a feature is fun before polishing, name tests after rules (not versions), and keep one living plan plus a short changelog instead of long per-version reports.

## Commands

The engine is a portable copy in `.tools/godot/` (gitignored). Use `Godot_v4.7.2-stable_win64_console.exe` for anything headless, so output reaches stdout and exit codes are kept.

```powershell
.\Teste.cmd                         # all rule tests (auto-discovers game/tests/test_*.gd)
.\Teste.cmd --only=structure        # one suite (substring match on file name)
python tools/pixelforge/build.py    # regenerate ALL art into game/assets/generated/ (commit the output)
.\tools\build_android.cmd           # art -> import -> tests -> debug-signed APK in builds/
.\Joaca.cmd                         # play on PC
# After adding class_name scripts or new PNGs, run an import so the class cache updates:
.\.tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import
# Visual check (needs a window, not --headless). --frames counts SIMULATION ticks:
.\.tools\godot\Godot_v4.7.2-stable_win64_console.exe --path . --resolution 1480x720 -- --demo=collapse --capture=out.png --frames=44
```

`main.gd` user args (after `--`): `--seed=`, `--touch-ui` (force touch controls on PC), `--capture=PATH --frames=N`, `--demo=collapse|dig|build`, `--teleport=X,Y` (cell coords).

Android emulator: AVD `FridgeChef_API_36` (x86_64 with ARM translation). **Start it with `-gpu host`.** With SwiftShader, Godot's canvas shader fails to link (uniform limit) and the screen stays black. `adb shell settings put secure immersive_mode_confirmations confirmed` skips the full-screen dialog.

## Architecture

Strict layering. `game/sim/` must never reference presentation, UI or nodes.

- **`game/content/blocks.gd` (`KFBlocks`)**: block ids (stable, append-only; they'll go over the network), per-block tables (SOLID, NATURAL, PLACED, HP, SPAN, ATLAS_ROW, COSTS, DROPS, DEBRIS) and `joins()` for autotiling.
- **`game/sim/`**, pure `RefCounted` simulation:
  - `world_grid.gd` (`KFWorldGrid`): `PackedByteArray` cells/walls/damage. Out of bounds reads as BEDROCK. Changes are collected as dirty cells and drained by presentation (`take_dirty()`).
  - `world_gen.gd` (`KFWorldGen`): deterministic. It uses its own FNV hash and xorshift RNG so maps don't change with engine versions. **Bump `VERSION` when output changes.** Trees are kept ≥4 columns from the spawn column 40, and the demo structures sit at x=51..66; tests rely on both.
  - `structure.gd` (`KFStructure`): support strength per placed block. Natural terrain anchors. Support passes up for free and costs 1 sideways or down, capped by the block's SPAN. Ladders only support ladders. Only the touched component is recomputed, and the unsupported cells come back as chunks.
  - `body.gd` (`KFBody`): kinematic AABB vs grid, positions are **feet** (bottom centre). Per-pixel stepping, one-tile auto step-up, one-way surfaces (platforms and the top rung of a ladder).
  - `player_sim.gd`, `falling_chunk.gd`, `intent.gd` (device-independent input), `session.gd` (`KFSession`): owns the rules (`can_place`/`can_dig` return enum reasons), the smart cursor, tool timing, the placement-drag queue, tree felling and chunk spawning. It emits `events` that presentation drains.
- **`game/presentation/`**: `pixel_viewport.gd` renders the world into a SubViewport scaled by an integer (target ~228 art px tall). `world_view.gd` owns the terrain (TileMapLayers, mask-based autotile), the parallax background, characters (sheets + JSON from Pixel Forge), chunk views, particles, the target marker, the camera and lighting. `light_map.gd` is pure logic, recomputed in a window around changes; a test proves it equals a full recompute. It is drawn via `light_view.gd` + `light.gdshader` (multiply).
- **`game/ui/`**: `KFUIRoot` is a CanvasLayer at the same integer scale. `touch_router.gd` is pure logic: one owner per finger from press to release, so UI touches never reach the world. `touch_controls.gd` handles raw multi-touch and converts to world cells (Bresenham line for drags). The hotbar accepts clicks only on its slots (`_has_point`).
- **`game/input/input_router.gd`**: keyboard + mouse + touch → one `KFIntent` per physics tick.
- **`tools/pixelforge/`** (Python + Pillow): `tiles.py` (atlas: column = 4-bit exposed-side mask, row = material*3 + variant; material order must match `KFBlocks.ATLAS_ROW`), `characters.py` (modular layers, per-layer outline, tool rotated around the shoulder), `ui.py`, `backgrounds.py`. Use `stable_seed()` (crc32), never Python `hash()`, which is salted per process.

## Conventions and gotchas

- Use strict static typing everywhere (typed vars, params, returns, typed loop variables). A ternary that yields an array literal is untyped at runtime; assign it with if/else when the target is `Array[T]`.
- Packed arrays stored inside an `Array` are copy-on-write. Use plain nested `Array`s for buckets you append to through an index.
- Player-facing strings are English (global game).
- Export: `include_filter="*.json"` is required (character metadata). `_legacy/`, `docs/`, `art/`, `tools/` and `game/tests/` are excluded. Package `com.keepfall.game`, target API 36, minSdk 24. Bump `version/code` and `version/name` in `export_presets.cfg` per build. AAB, Gradle build and a release keystore are still to do (needed for Play).
- `.cmd` files must stay CRLF (enforced by `.gitattributes`).
