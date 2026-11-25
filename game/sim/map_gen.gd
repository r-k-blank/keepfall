class_name KFMapGen
extends RefCounted
## Conquest maps: the left half is generated from the seed and mirrored, so
## both teams get exactly the same terrain. Each base is a flat plateau with
## an indestructible flag stand (keystone) and a spawn point. The seed picks a
## land form (LANDS), a biome (BIOMES: palette and trees) and a sky (SKIES,
## visual only). Underground there are worm caves, mine shafts with ladders and
## torches, crystal caverns and ores by depth. Deterministic like KFWorldGen:
## bump VERSION when output changes.

const VERSION: int = 3
const WIDTH: int = 160
const HEIGHT: int = 64
const BASE_GROUND: int = 30
const BASE_END: int = 34          ## last flat column of the red base
const FLAG_X: int = 12
const SPAWN_X: int = 6
const MIN_H: int = 15
const MAX_H: int = 44
const LANDS: PackedStringArray = ["rolling", "valley", "peaks", "mesa", "canyon", "terraces"]
const BIOMES: PackedStringArray = ["greenvale", "emberwood", "frostpeak", "sunscar", "gloomfen"]
const SKIES: PackedStringArray = ["day", "dawn", "dusk", "overcast", "night"]


static func mirror_x(x: int) -> int:
	return WIDTH - 1 - x


static func normalize(seed_text: String) -> String:
	return seed_text.strip_edges().to_upper()


## The biome, land form and sky are pure functions of the (normalised) seed.
static func biome_for(seed_normalized: String) -> String:
	return BIOMES[KFWorldGen.stable_hash("BIOME:" + seed_normalized) % BIOMES.size()]


static func land_for(seed_normalized: String) -> String:
	return LANDS[KFWorldGen.stable_hash("LAND:" + seed_normalized) % LANDS.size()]


static func sky_for(seed_normalized: String) -> String:
	return SKIES[KFWorldGen.stable_hash("SKY:" + seed_normalized) % SKIES.size()]


## Fills `world` and returns {"seed", "version", "flags": [Vector2, Vector2],
## "spawns": [Vector2, Vector2], "stands": [Vector2i, Vector2i], "mid_x": float,
## "ground": int, "biome", "land", "sky"}.
static func conquest(world: KFWorldGrid, seed_text: String) -> Dictionary:
	var normalized: String = normalize(seed_text)
	var rng: KFWorldGen.Rng = KFWorldGen.Rng.new(KFWorldGen.stable_hash("CONQUEST:%s:%d" % [normalized, VERSION]))
	var land: String = land_for(normalized)
	var biome: String = biome_for(normalized)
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
			var raw: float = _raw_height(land, x, half, big, small)
			h = lerpf(BASE_GROUND, raw, clampf((x - BASE_END) / 10.0, 0.0, 1.0))
		heights[x] = clampi(roundi(h), MIN_H, MAX_H)
	_limit_slopes(heights, half)
	# Mine shafts need a level spot; the land is flattened before it is filled.
	var mines: Array[int] = [rng.range_i(43, 48), rng.range_i(57, 62)]
	for mine_x: int in mines:
		for x: int in range(mine_x - 1, mine_x + 5):
			heights[x] = heights[mine_x]
	_limit_slopes(heights, half)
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

	if land == "canyon":
		_place_arch(world, heights, half)
	_carve_caves(world, rng, heights)
	_place_ores(world, rng, heights)
	var torches: Array[Vector2i] = []
	for i: int in mines.size():
		var end_x: int = mines[i + 1] - 4 if i + 1 < mines.size() else half - 9
		_place_mine(world, rng, heights, mines[i], i, end_x, torches)
	for spot: Vector2i in torches:
		if world.get_block(spot.x, spot.y) == KFBlocks.AIR and KFBlocks.is_natural(world.get_block(spot.x, spot.y - 1)):
			_set_mirrored(world, spot.x, spot.y, KFBlocks.TORCH)
	_place_ruins(world, rng, heights, land)
	_place_trees(world, rng, heights, biome, mines, land)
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
		"biome": biome,
		"land": land,
		"sky": sky_for(normalized),
	}


## Ground row of a land form before slopes are limited (smaller = higher).
static func _raw_height(land: String, x: int, half: int, big: PackedFloat32Array, small: PackedFloat32Array) -> float:
	var n: float = KFWorldGen._noise(big, x, 16.0) - 0.5
	var d: float = KFWorldGen._noise(small, x, 5.0) - 0.5
	var u: float = float(x - BASE_END) / float(half - BASE_END)
	match land:
		"valley":
			return BASE_GROUND + 9.0 * smoothstep(0.15, 1.0, u) + n * 5.0 + d * 2.0
		"peaks":
			var k: float = (u - 0.6) / 0.27
			return BASE_GROUND - 12.0 * exp(-k * k) + 3.0 * u + n * 4.0 + d * 2.0
		"mesa":
			return BASE_GROUND - 8.0 * smoothstep(0.42, 0.75, u) + n * 3.0 + d * 1.5
		"canyon":
			return BASE_GROUND - 3.0 * smoothstep(0.15, 0.55, u) + 14.0 * smoothstep(0.8, 0.98, u) + n * 2.5 + d
		"terraces":
			return BASE_GROUND - 2.0 * floorf(u * 4.99) + n * 1.2
	return BASE_GROUND + n * 16.0 + d * 3.0


## Keep slopes walkable: at most 2 rows per column (a jump clears 2).
static func _limit_slopes(heights: PackedInt32Array, half: int) -> void:
	for x: int in range(1, half):
		heights[x] = clampi(heights[x], heights[x - 1] - 2, heights[x - 1] + 2)


## Duel arena: a small walled pit with low stone cover on each side and a
## low hill in the middle, mirrored like Conquest maps.
const DUEL_WIDTH: int = 64
const DUEL_HEIGHT: int = 36
const DUEL_GROUND: int = 26


static func duel(world: KFWorldGrid, seed_text: String) -> Dictionary:
	var normalized: String = normalize(seed_text)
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
		"mid_x": w * t * 0.5, "ground": DUEL_GROUND, "biome": biome_for(normalized), "land": "duel",
		"sky": sky_for(normalized),
	}


# ------------------------------------------------------------------ training
## The training course: a corridor of obstacles, then one section per class
## (see KFTraining.lessons_for). Not mirrored.
static func training(world: KFWorldGrid, cls: int) -> Dictionary:
	var w: int = 130
	var h: int = 40
	var g: int = KFTraining.COURSE_GROUND
	world.setup(w, h)
	var tops: PackedInt32Array = PackedInt32Array()
	tops.resize(w)
	tops.fill(g)
	for x: int in range(0, 3):
		tops[x] = 4
	for x: int in range(w - 3, w):
		tops[x] = 4
	for x: int in [18, 19]:
		tops[x] = g - 2                          # jump over
	for x: int in range(34, 41):
		tops[x] = g - 7                          # plateau reached by a ladder
	for x: int in [46, 47]:
		tops[x] = g - 3                          # wall hop
	match cls:
		KFClasses.ARCHER:
			for x: int in range(89, 100):
				tops[x] = g - 9                  # cliff for the rope arrow
		KFClasses.BUILDER:
			for x: int in range(57, 61):
				tops[x] = g - 5                  # mound to dig through
			for x: int in range(66, 71):
				tops[x] = g + 7                  # pit to bridge
	for x: int in w:
		world.surface[x] = tops[x]
		for y: int in range(tops[x], h):
			var block: int = KFBlocks.DIRT if y - tops[x] < 4 else KFBlocks.STONE
			if y >= h - 2:
				block = KFBlocks.BEDROCK
			world.cells[y * w + x] = block
			if y > tops[x]:
				world.walls[y * w + x] = KFBlocks.Wall.DIRT if y - tops[x] < 4 else KFBlocks.Wall.STONE
	for y: int in range(g - 7, g):
		world.cells[y * w + 33] = KFBlocks.LADDER
	match cls:
		KFClasses.KNIGHT:
			for y: int in range(g - 3, g):
				world.cells[y * w + 64] = KFBlocks.WOOD_BLOCK
			for y: int in range(g - 5, g):
				for x: int in [79, 80, 81]:
					world.cells[y * w + x] = KFBlocks.STONE
			for y: int in range(g - 9, g - 3):
				world.cells[y * w + 92] = KFBlocks.STONE
			for y: int in range(g - 3, g):
				world.cells[y * w + 92] = KFBlocks.DOOR_BLUE
		KFClasses.ARCHER:
			for c: Vector3i in KFTreeGen.build(KFTreeGen.Kind.OAK, KFWorldGen.Rng.new(7), 11):
				var x: int = 75 + c.x
				var y: int = g + c.y
				if world.get_block(x, y) == KFBlocks.AIR or c.z == KFBlocks.TRUNK:
					world.cells[y * w + x] = c.z
		KFClasses.BUILDER:
			for y: int in range(g - 5, g):
				for x: int in [112, 113]:
					world.cells[y * w + x] = KFBlocks.STONE_BLOCK
	world.take_dirty()
	var t: float = KFBlocks.TILE
	return {
		"seed": "TRAINING", "version": VERSION, "biome": "greenvale", "land": "training", "sky": "day",
		"flags": [Vector2(-1000, -1000), Vector2(-1000, -1000)], "stands": [Vector2i(-100, -100), Vector2i(-100, -100)],
		"spawns": [Vector2(5 * t + t * 0.5, g * t), Vector2(118 * t + t * 0.5, g * t)],
		"mid_x": w * t * 0.5, "ground": g,
	}


# ------------------------------------------------------------------ mirrored writes
static func _set_mirrored(world: KFWorldGrid, x: int, y: int, block: int) -> void:
	if x < 0 or x >= WIDTH or y < 0 or y >= HEIGHT:
		return
	world.cells[y * WIDTH + x] = block
	world.cells[y * WIDTH + mirror_x(x)] = block


static func _wall_mirrored(world: KFWorldGrid, x: int, y: int, wall: int) -> void:
	if x < 0 or x >= WIDTH or y < 0 or y >= HEIGHT:
		return
	world.walls[y * WIDTH + x] = wall
	world.walls[y * WIDTH + mirror_x(x)] = wall


# ------------------------------------------------------------------ underground
static func _carve_caves(world: KFWorldGrid, rng: KFWorldGen.Rng, heights: PackedInt32Array) -> void:
	var half: int = WIDTH / 2
	for worm: int in 6:
		var x: float = float(rng.range_i(BASE_END + 8, half - 4))
		var y: float = float(rng.range_i(heights[int(x)] + 9, HEIGHT - 7))
		var angle: float = rng.randf() * TAU
		var length: int = rng.range_i(24, 52)
		for step: int in length:
			angle += (rng.randf() - 0.5) * 0.9
			x = clampf(x + cos(angle), BASE_END + 6.0, half - 1.0)
			y = clampf(y + sin(angle) * 0.6, 8.0, HEIGHT - 5.0)
			var radius: int = 1 if rng.randf() < 0.7 else 2
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius - 1, radius + 2):
					_carve(world, heights, int(x) + dx, int(y) + dy)
	for cavern: int in 2:
		var cx: int = rng.range_i(BASE_END + 10, half - 8)
		var cy: int = rng.range_i(mini(heights[cx] + 14, HEIGHT - 11), HEIGHT - 10)
		_carve_cavern(world, heights, cx, cy, rng.range_i(4, 7), rng.range_i(2, 3))


## Opens one cell, keeping a roof of at least six rows and a solid floor.
static func _carve(world: KFWorldGrid, heights: PackedInt32Array, cx: int, cy: int) -> void:
	if cx < BASE_END + 4 or cx >= WIDTH / 2 or cy >= HEIGHT - 3 or cy < 0 or cy <= heights[cx] + 5:
		return
	_set_mirrored(world, cx, cy, KFBlocks.AIR)


static func _carve_cavern(world: KFWorldGrid, heights: PackedInt32Array, cx: int, cy: int, rx: int, ry: int) -> void:
	for dy: int in range(-ry, ry + 1):
		for dx: int in range(-rx, rx + 1):
			var nx: float = float(dx) / (rx + 0.4)
			var ny: float = float(dy) / (ry + 0.4)
			if nx * nx + ny * ny <= 1.0:
				_carve(world, heights, cx + dx, cy + dy)


## Coal near the surface (some under the own base), iron deeper, gold towards
## the middle, crystals only deep down.
static func _place_ores(world: KFWorldGrid, rng: KFWorldGen.Rng, heights: PackedInt32Array) -> void:
	var half: int = WIDTH / 2
	for i: int in 3:
		_vein(world, rng, rng.range_i(18, BASE_END), BASE_GROUND + rng.range_i(7, 13), KFBlocks.COAL_ORE, rng.range_i(4, 6))
	for i: int in 2:
		_vein(world, rng, rng.range_i(20, BASE_END), BASE_GROUND + rng.range_i(13, 22), KFBlocks.IRON_ORE, rng.range_i(3, 5))
	for i: int in 9:
		var x: int = rng.range_i(BASE_END, half - 1)
		_vein(world, rng, x, heights[x] + rng.range_i(6, 15), KFBlocks.COAL_ORE, rng.range_i(3, 6))
	for i: int in 8:
		var x: int = rng.range_i(BASE_END, half - 1)
		_vein(world, rng, x, heights[x] + rng.range_i(9, 24), KFBlocks.IRON_ORE, rng.range_i(3, 5))
	for i: int in 7:
		var x: int = rng.range_i(half - 34, half - 1)
		_vein(world, rng, x, rng.range_i(mini(heights[x] + 8, HEIGHT - 6), HEIGHT - 4), KFBlocks.GOLD_ORE, rng.range_i(2, 5))
	for i: int in 10:
		_vein(world, rng, rng.range_i(BASE_END, half - 1), rng.range_i(HEIGHT - 17, HEIGHT - 5), KFBlocks.CRYSTAL, rng.range_i(2, 4))


static func _vein(world: KFWorldGrid, rng: KFWorldGen.Rng, x: int, y: int, block: int, size: int) -> void:
	var cx: int = x
	var cy: int = y
	for k: int in size:
		if cx >= 0 and cx < WIDTH / 2 and world.get_block(cx, cy) == KFBlocks.STONE:
			_set_mirrored(world, cx, cy, block)
		if rng.randf() < 0.5:
			cx += rng.range_i(-1, 1)
		else:
			cy += rng.range_i(-1, 1)


## A shaft with a plank lid (walkable) and a ladder, leading to a gallery with
## timber posts and torches that ends in a small crystal cavern.
static func _place_mine(world: KFWorldGrid, rng: KFWorldGen.Rng, heights: PackedInt32Array, x0: int, index: int,
		end_x: int, torches: Array[Vector2i]) -> void:
	var half: int = WIDTH / 2
	var top: int = heights[x0]
	var depth: int = clampi(rng.range_i(11, 15), 8, HEIGHT - 9 - top)
	var bottom: int = top + depth
	for y: int in range(top, bottom + 1):
		for x: int in range(x0, x0 + 3):
			_set_mirrored(world, x, y, KFBlocks.AIR)
			_wall_mirrored(world, x, y, KFBlocks.Wall.DIRT if y - top < 5 else KFBlocks.Wall.STONE)
		_set_mirrored(world, x0 - 1, y, KFBlocks.DIRT if y - top < 4 else KFBlocks.STONE)
		_set_mirrored(world, x0 + 3, y, KFBlocks.DIRT if y - top < 4 else KFBlocks.STONE)
		if y > top:
			_set_mirrored(world, x0, y, KFBlocks.LADDER)
	for x: int in range(x0, x0 + 3):
		_set_mirrored(world, x, top, KFBlocks.PLATFORM)
	# gallery towards the middle, four rows high
	var length: int = maxi(4, mini(rng.range_i(12, 18), end_x - (x0 + 3) - (7 if index == 0 else 0)))
	for x: int in range(x0 + 3, x0 + 3 + length):
		for y: int in range(bottom - 3, bottom + 1):
			_set_mirrored(world, x, y, KFBlocks.AIR)
			if (x - x0) % 5 == 0:
				_wall_mirrored(world, x, y, KFBlocks.Wall.WOOD)
		_wall_mirrored(world, x, bottom - 3, KFBlocks.Wall.WOOD)
		_set_mirrored(world, x, bottom + 1, KFBlocks.STONE if world.get_block(x, bottom + 1) == KFBlocks.AIR else world.get_block(x, bottom + 1))
		if world.get_block(x, bottom - 4) == KFBlocks.AIR:
			_set_mirrored(world, x, bottom - 4, KFBlocks.STONE)
		if (x - x0) % 6 == 4:
			torches.append(Vector2i(x, bottom - 3))
	# the find at the end
	var ex: int = x0 + 3 + length + 3
	if ex < (end_x - 4 if index == 0 else half - 4):
		_carve_cavern(world, heights, ex, bottom - 1, 4 if index > 0 else 3, 2)
		for k: int in 4:
			var ox: int = ex + rng.range_i(-3, 3)
			var ore: int = KFBlocks.CRYSTAL if index == 1 and k < 2 else (KFBlocks.GOLD_ORE if k == 0 else KFBlocks.IRON_ORE)
			_vein(world, rng, ox, bottom + 2 + rng.range_i(0, 1), ore, rng.range_i(2, 4))


# ------------------------------------------------------------------ surface features
## A natural stone arch spans the canyon, so the way across never breaks the
## walkable path; the pit below is optional.
static func _place_arch(world: KFWorldGrid, heights: PackedInt32Array, half: int) -> void:
	var rim: int = half - 1
	while rim > BASE_END + 12 and heights[rim - 1] > heights[rim - 2]:
		rim -= 1
	rim -= 1
	var row: int = heights[rim]
	for x: int in range(rim, half):
		var thick: int = 4 if x < rim + 3 else 2
		for y: int in range(row, mini(row + thick, heights[x])):
			_set_mirrored(world, x, y, KFBlocks.DIRT if y == row else KFBlocks.STONE)
		world.surface[x] = mini(row, heights[x])
		world.surface[mirror_x(x)] = world.surface[x]


## Crumbling towers drawn on the back wall: scenery that never blocks anyone.
static func _place_ruins(world: KFWorldGrid, rng: KFWorldGen.Rng, heights: PackedInt32Array, land: String) -> void:
	var half: int = WIDTH / 2
	for i: int in 2:
		var w: int = rng.range_i(6, 9)
		var x0: int = rng.range_i(BASE_END + 6, half - 12) if land == "canyon" else rng.range_i(BASE_END + 6, half - w - 1)
		var tall: int = rng.range_i(7, 12)
		var base: int = heights[x0]
		for x: int in range(x0, x0 + w):
			base = maxi(base, heights[x])
		for x: int in range(x0, x0 + w):
			var lost: int = rng.range_i(0, 3) + (2 if x == x0 or x == x0 + w - 1 else 0)
			for y: int in range(base - tall + lost, heights[x] + 1):
				var window: bool = (x - x0) % 4 == 2 and (base - y) % 5 == 3
				if y > 1 and not window and world.get_wall(x, y) == KFBlocks.Wall.NONE:
					_wall_mirrored(world, x, y, KFBlocks.Wall.BRICK)


static func _place_trees(world: KFWorldGrid, rng: KFWorldGen.Rng, heights: PackedInt32Array, biome: String,
		mines: Array[int], land: String) -> void:
	var half: int = WIDTH / 2
	var x: int = BASE_END + 6
	var last: int = half - 14 if land == "canyon" else half - 6
	while x < last:
		var near_mine: bool = false
		for mine_x: int in mines:
			near_mine = near_mine or (x >= mine_x - 3 and x <= mine_x + 6)
		var flat: bool = absi(heights[x - 1] - heights[x]) <= 1 and absi(heights[x + 1] - heights[x]) <= 1
		if near_mine or not flat:
			x += 1
			continue
		var ground: int = heights[x]
		for c: Vector3i in KFTreeGen.build(KFTreeGen.kind_for(biome, rng), rng, ground - 6):
			var cx: int = x + c.x
			var cy: int = ground + c.y
			if cy < 1 or cx < 0 or cx >= half:
				continue
			if c.z == KFBlocks.TRUNK or world.get_block(cx, cy) == KFBlocks.AIR:
				_set_mirrored(world, cx, cy, c.z)
		x += rng.range_i(7, 11) if rng.randf() < 0.75 else rng.range_i(5, 6)


## A three-wide keystone pedestal for the flag, anchored three rows deep so the
## stand can never be undermined.
static func _place_stands(world: KFWorldGrid) -> void:
	for x: int in range(FLAG_X - 1, FLAG_X + 2):
		for y: int in range(BASE_GROUND - 1, BASE_GROUND + 3):
			_set_mirrored(world, x, y, KFBlocks.KEYSTONE)
