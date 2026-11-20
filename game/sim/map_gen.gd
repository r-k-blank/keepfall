class_name KFMapGen
extends RefCounted
## Conquest maps: the left half is generated from the seed and mirrored, so
## both teams get exactly the same terrain. Each base is a flat plateau with
## an indestructible flag stand (keystone) and a spawn point. Gold sits in the
## middle of the map. Deterministic like KFWorldGen: bump VERSION when output changes.

const VERSION: int = 2
const WIDTH: int = 160
const HEIGHT: int = 64
const BASE_GROUND: int = 30
const BASE_END: int = 34          ## last flat column of the red base
const FLAG_X: int = 12
const SPAWN_X: int = 6
const MIN_H: int = 21
const MAX_H: int = 38


static func mirror_x(x: int) -> int:
	return WIDTH - 1 - x


## Fills `world` and returns {"seed", "version", "flags": [Vector2, Vector2],
## "spawns": [Vector2, Vector2], "stands": [Vector2i, Vector2i], "mid_x": float, "ground": int}.
static func conquest(world: KFWorldGrid, seed_text: String) -> Dictionary:
	var normalized: String = seed_text.strip_edges().to_upper()
	var rng: KFWorldGen.Rng = KFWorldGen.Rng.new(KFWorldGen.stable_hash("CONQUEST:%s:%d" % [normalized, VERSION]))
	world.setup(WIDTH, HEIGHT)
	var half: int = WIDTH / 2
	var big: PackedFloat32Array = KFWorldGen._lattice(rng, 64)
	var small: PackedFloat32Array = KFWorldGen._lattice(rng, 64)
	var dirt_noise: PackedFloat32Array = KFWorldGen._lattice(rng, 64)

	var heights: PackedInt32Array = PackedInt32Array()
	heights.resize(WIDTH)
	for x: int in half:
		var h: float = BASE_GROUND
		if x > BASE_END:
			var raw: float = BASE_GROUND + (KFWorldGen._noise(big, x, 16.0) - 0.5) * 16.0 \
					+ (KFWorldGen._noise(small, x, 5.0) - 0.5) * 3.0
			var t: float = clampf((x - BASE_END) / 10.0, 0.0, 1.0)
			h = lerpf(BASE_GROUND, raw, t)
		heights[x] = clampi(roundi(h), MIN_H, MAX_H)
	# Keep slopes walkable: at most 2 rows per column (a jump clears 2).
	for x: int in range(1, half):
		heights[x] = clampi(heights[x], heights[x - 1] - 2, heights[x - 1] + 2)
	for x: int in half:
		heights[mirror_x(x)] = heights[x]

	for x: int in half:
		var top: int = heights[x]
		var dirt_depth: int = 4 + roundi(KFWorldGen._noise(dirt_noise, x, 7.0) * 3.0)
		for column: int in [x, mirror_x(x)]:
			world.surface[column] = top
			for y: int in range(top, HEIGHT):
				var block: int = KFBlocks.DIRT if y - top < dirt_depth else KFBlocks.STONE
				if y >= HEIGHT - 2:
					block = KFBlocks.BEDROCK
				world.cells[y * WIDTH + column] = block
				if y > top:
					world.walls[y * WIDTH + column] = KFBlocks.Wall.DIRT if y - top < dirt_depth else KFBlocks.Wall.STONE

	_carve_caves(world, rng, heights)
	_place_ore(world, rng, heights)
	_place_trees(world, rng, heights)
	_place_stands(world)
	world.take_dirty()
	var t: float = KFBlocks.TILE
	return {
		"seed": normalized,
		"version": VERSION,
		"flags": [Vector2(FLAG_X * t + t * 0.5, (BASE_GROUND - 1) * t), Vector2(mirror_x(FLAG_X) * t + t * 0.5, (BASE_GROUND - 1) * t)],
		"spawns": [Vector2(SPAWN_X * t + t * 0.5, BASE_GROUND * t), Vector2(mirror_x(SPAWN_X) * t + t * 0.5, BASE_GROUND * t)],
		"stands": [Vector2i(FLAG_X, BASE_GROUND - 1), Vector2i(mirror_x(FLAG_X), BASE_GROUND - 1)],
		"mid_x": WIDTH * t * 0.5,
		"ground": BASE_GROUND,
		"biome": biome_for(normalized),
	}


## Duel arena: a small walled pit with low stone cover on each side and a
## low hill in the middle, mirrored like Conquest maps.
const DUEL_WIDTH: int = 64
const DUEL_HEIGHT: int = 36
const DUEL_GROUND: int = 26


static func duel(world: KFWorldGrid, seed_text: String) -> Dictionary:
	var normalized: String = seed_text.strip_edges().to_upper()
	world.setup(DUEL_WIDTH, DUEL_HEIGHT)
	var w: int = DUEL_WIDTH
	for x: int in w:
		var top: int = DUEL_GROUND
		if x < 3 or x >= w - 3:
			top = 8
		elif (x >= 28 and x <= 35):
			top = DUEL_GROUND - 2 if x >= 30 and x <= 33 else DUEL_GROUND - 1
		world.surface[x] = top
		for y: int in range(top, DUEL_HEIGHT):
			var block: int = KFBlocks.DIRT if y - top < 4 else KFBlocks.STONE
			if y >= DUEL_HEIGHT - 2:
				block = KFBlocks.BEDROCK
			if x < 3 or x >= w - 3:
				block = KFBlocks.STONE if y < DUEL_HEIGHT - 2 else KFBlocks.BEDROCK
			world.cells[y * w + x] = block
			if y > top:
				world.walls[y * w + x] = KFBlocks.Wall.STONE
	# Low stone cover (two high: jumpable) on each side.
	for x: int in range(12, 14):
		for y: int in range(DUEL_GROUND - 2, DUEL_GROUND):
			world.cells[y * w + x] = KFBlocks.STONE
			world.cells[y * w + (w - 1 - x)] = KFBlocks.STONE
	world.take_dirty()
	var t: float = KFBlocks.TILE
	var far: Vector2 = Vector2(-1000, -1000)
	return {
		"seed": normalized, "version": VERSION,
		"flags": [far, far], "stands": [Vector2i(-100, -100), Vector2i(-100, -100)],
		"spawns": [Vector2(6 * t + t * 0.5, DUEL_GROUND * t), Vector2((w - 7) * t + t * 0.5, DUEL_GROUND * t)],
		"mid_x": w * t * 0.5, "ground": DUEL_GROUND, "biome": biome_for(normalized),
	}


## Visual biome picked from the seed: Greenvale or Frostpeak (snow).
static func biome_for(seed_normalized: String) -> String:
	return "frostpeak" if KFWorldGen.stable_hash("BIOME:" + seed_normalized) % 2 == 1 else "greenvale"


static func _set_mirrored(world: KFWorldGrid, x: int, y: int, block: int) -> void:
	world.cells[y * WIDTH + x] = block
	world.cells[y * WIDTH + mirror_x(x)] = block


static func _carve_caves(world: KFWorldGrid, rng: KFWorldGen.Rng, heights: PackedInt32Array) -> void:
	var half: int = WIDTH / 2
	for worm: int in 5:
		var x: float = float(rng.range_i(BASE_END + 8, half - 4))
		var y: float = float(rng.range_i(heights[int(x)] + 9, HEIGHT - 7))
		var angle: float = rng.randf() * TAU
		var length: int = rng.range_i(24, 50)
		for step: int in length:
			angle += (rng.randf() - 0.5) * 0.9
			x = clampf(x + cos(angle), BASE_END + 6.0, half - 1.0)
			y = clampf(y + sin(angle) * 0.6, 8.0, HEIGHT - 5.0)
			var radius: int = 1 if rng.randf() < 0.7 else 2
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius - 1, radius + 2):
					var cx: int = int(x) + dx
					var cy: int = int(y) + dy
					if cx < BASE_END + 4 or cx >= half or cy >= HEIGHT - 3 or cy < 0:
						continue
					if cy <= heights[cx] + 5:
						continue
					_set_mirrored(world, cx, cy, KFBlocks.AIR)


static func _place_ore(world: KFWorldGrid, rng: KFWorldGen.Rng, heights: PackedInt32Array) -> void:
	var half: int = WIDTH / 2
	for vein: int in 9:
		var x: int = rng.range_i(half - 34, half - 1)
		var y: int = rng.range_i(heights[x] + 6, HEIGHT - 4)
		for k: int in rng.range_i(2, 5):
			var cx: int = clampi(x + rng.range_i(-1, 1), 0, half - 1)
			var cy: int = y + rng.range_i(-1, 1)
			if world.get_block(cx, cy) == KFBlocks.STONE:
				_set_mirrored(world, cx, cy, KFBlocks.GOLD_ORE)


static func _place_trees(world: KFWorldGrid, rng: KFWorldGen.Rng, heights: PackedInt32Array) -> void:
	var half: int = WIDTH / 2
	var x: int = BASE_END + 5
	while x < half - 4:
		var flat: bool = heights[x - 1] == heights[x] and heights[x + 1] == heights[x]
		if flat:
			var ground: int = heights[x]
			var trunk_h: int = rng.range_i(4, 6)
			var top: int = ground - trunk_h
			for y: int in range(top, ground):
				_set_mirrored(world, x, y, KFBlocks.TRUNK)
			for dy: int in range(-3, 1):
				for dx: int in range(-2, 3):
					if absi(dx) == 2 and (dy == -3 or dy == 0):
						continue
					var cx: int = x + dx
					var cy: int = top + dy
					if cy >= 0 and cx < half and world.get_block(cx, cy) == KFBlocks.AIR:
						_set_mirrored(world, cx, cy, KFBlocks.LEAVES)
			x += rng.range_i(6, 11)
		else:
			x += 1


## A three-wide keystone pedestal for the flag, anchored three rows deep so the
## stand can never be undermined.
static func _place_stands(world: KFWorldGrid) -> void:
	for x: int in range(FLAG_X - 1, FLAG_X + 2):
		for y: int in range(BASE_GROUND - 1, BASE_GROUND + 3):
			_set_mirrored(world, x, y, KFBlocks.KEYSTONE)
