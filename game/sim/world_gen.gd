class_name KFWorldGen
extends RefCounted
## Deterministic test map: hills, dirt over stone, caves, gold veins, trees and
## two demo structures near the spawn. Uses its own hash and RNG so the same
## seed and VERSION produce the same map on every engine version and device.

const VERSION: int = 1
const WIDTH: int = 200
const HEIGHT: int = 64
const SPAWN_X: int = 40
const PLATEAU: Vector2i = Vector2i(28, 72)


class Rng:
	extends RefCounted
	var state: int = 1

	func _init(seed_value: int) -> void:
		state = seed_value & 0xFFFFFFFF
		if state == 0:
			state = 0x9E3779B9

	func next_u32() -> int:
		var x: int = state
		x = (x ^ (x << 13)) & 0xFFFFFFFF
		x = x ^ (x >> 17)
		x = (x ^ (x << 5)) & 0xFFFFFFFF
		state = x
		return x

	func randf() -> float:
		return float(next_u32()) / 4294967296.0

	func range_i(lo: int, hi_inclusive: int) -> int:
		return lo + int(next_u32() % (hi_inclusive - lo + 1))


static func stable_hash(text: String) -> int:
	var h: int = 2166136261
	for b: int in text.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return h


static func _lattice(rng: Rng, count: int) -> PackedFloat32Array:
	var values: PackedFloat32Array = PackedFloat32Array()
	values.resize(count)
	for i: int in count:
		values[i] = rng.randf()
	return values


static func _noise(values: PackedFloat32Array, x: float, scale: float) -> float:
	var f: float = x / scale
	var i: int = floori(f)
	var t: float = f - i
	t = (1.0 - cos(t * PI)) * 0.5
	var n: int = values.size()
	return values[posmod(i, n)] * (1.0 - t) + values[posmod(i + 1, n)] * t


## Fills `world` and returns metadata: {"spawn": Vector2, "seed": String, "version": int}.
static func generate(world: KFWorldGrid, seed_text: String) -> Dictionary:
	var normalized: String = seed_text.strip_edges().to_upper()
	var rng: Rng = Rng.new(stable_hash("%s:%d" % [normalized, VERSION]))
	world.setup(WIDTH, HEIGHT)
	var big: PackedFloat32Array = _lattice(rng, 64)
	var small: PackedFloat32Array = _lattice(rng, 64)
	var dirt_noise: PackedFloat32Array = _lattice(rng, 64)

	var heights: PackedInt32Array = PackedInt32Array()
	heights.resize(WIDTH)
	for x: int in WIDTH:
		var h: float = 27.0 + (_noise(big, x, 18.0) - 0.5) * 12.0 + (_noise(small, x, 5.0) - 0.5) * 3.0
		heights[x] = clampi(roundi(h), 18, 36)
	var plateau_h: int = heights[SPAWN_X]
	for x: int in range(PLATEAU.x, PLATEAU.y + 1):
		heights[x] = plateau_h
	# soften the plateau edges so they stay walkable
	for side: int in [-1, 1]:
		var edge: int = PLATEAU.x if side < 0 else PLATEAU.y
		for k: int in range(1, 6):
			var x: int = edge + side * k
			if x >= 0 and x < WIDTH:
				heights[x] = clampi(heights[x], plateau_h - k, plateau_h + k)

	for x: int in WIDTH:
		var top: int = heights[x]
		world.surface[x] = top
		var dirt_depth: int = 4 + roundi(_noise(dirt_noise, x, 7.0) * 3.0)
		for y: int in range(top, HEIGHT):
			var block: int = KFBlocks.DIRT if y - top < dirt_depth else KFBlocks.STONE
			if y >= HEIGHT - 2:
				block = KFBlocks.BEDROCK
			world.cells[y * WIDTH + x] = block
			if y > top:
				world.walls[y * WIDTH + x] = KFBlocks.Wall.DIRT if y - top < dirt_depth else KFBlocks.Wall.STONE

	_carve_caves(world, rng, heights)
	_place_ore(world, rng)
	_place_trees(world, rng, heights)
	_build_demo_structures(world, plateau_h)
	world.take_dirty()
	return {
		"spawn": Vector2(SPAWN_X * KFBlocks.TILE + KFBlocks.TILE * 0.5, plateau_h * KFBlocks.TILE),
		"seed": normalized,
		"version": VERSION,
	}


static func _carve_caves(world: KFWorldGrid, rng: Rng, heights: PackedInt32Array) -> void:
	for worm: int in 8:
		var x: float = float(rng.range_i(10, WIDTH - 11))
		var y: float = float(rng.range_i(heights[int(x)] + 9, HEIGHT - 7))
		var angle: float = rng.randf() * TAU
		var length: int = rng.range_i(28, 60)
		for step: int in length:
			angle += (rng.randf() - 0.5) * 0.9
			x = clampf(x + cos(angle), 4.0, WIDTH - 5.0)
			y = clampf(y + sin(angle) * 0.6, 8.0, HEIGHT - 5.0)
			var radius: int = 1 if rng.randf() < 0.7 else 2
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius - 1, radius + 2):
					var cx: int = int(x) + dx
					var cy: int = int(y) + dy
					if not world.in_bounds(cx, cy) or cy >= HEIGHT - 3:
						continue
					if cy <= heights[cx] + 5:
						continue
					if cx >= PLATEAU.x - 2 and cx <= PLATEAU.y + 2 and cy <= heights[cx] + 9:
						continue
					world.cells[cy * WIDTH + cx] = KFBlocks.AIR


static func _place_ore(world: KFWorldGrid, rng: Rng) -> void:
	for vein: int in 16:
		var x: int = rng.range_i(4, WIDTH - 5)
		var y: int = rng.range_i(30, HEIGHT - 4)
		for k: int in rng.range_i(2, 5):
			var cx: int = x + rng.range_i(-1, 1)
			var cy: int = y + rng.range_i(-1, 1)
			if world.get_block(cx, cy) == KFBlocks.STONE:
				world.cells[cy * WIDTH + cx] = KFBlocks.GOLD_ORE


static func _place_trees(world: KFWorldGrid, rng: Rng, heights: PackedInt32Array) -> void:
	var x: int = 6
	while x < WIDTH - 6:
		var flat: bool = heights[x - 1] == heights[x] and heights[x + 1] == heights[x]
		var near_structures: bool = x >= 48 and x <= 70
		var near_spawn: bool = absi(x - SPAWN_X) < 4
		if flat and not near_structures and not near_spawn:
			var ground: int = heights[x]
			var trunk_h: int = rng.range_i(4, 6)
			var top: int = ground - trunk_h
			for y: int in range(top, ground):
				world.cells[y * WIDTH + x] = KFBlocks.TRUNK
			for dy: int in range(-3, 1):
				for dx: int in range(-2, 3):
					if absi(dx) == 2 and (dy == -3 or dy == 0):
						continue
					var cx: int = x + dx
					var cy: int = top + dy
					if world.get_block(cx, cy) == KFBlocks.AIR and cy >= 0:
						world.cells[cy * WIDTH + cx] = KFBlocks.LEAVES
			x += rng.range_i(7, 13)
		else:
			x += 1


## A wooden pillar with an overhanging bridge and a ladder, plus a crenellated
## stone wall: enough to try digging supports and watching collapses.
static func _build_demo_structures(world: KFWorldGrid, ground: int) -> void:
	for y: int in range(ground - 7, ground):
		for x: int in [52, 53]:
			world.cells[y * WIDTH + x] = KFBlocks.WOOD_BLOCK
		world.cells[y * WIDTH + 51] = KFBlocks.LADDER
	for x: int in range(54, 58):
		world.cells[(ground - 7) * WIDTH + x] = KFBlocks.WOOD_BLOCK
	for x: int in range(54, 57):
		world.cells[(ground - 4) * WIDTH + x] = KFBlocks.PLATFORM
	for y: int in range(ground - 5, ground):
		for x: int in range(63, 67):
			world.cells[y * WIDTH + x] = KFBlocks.STONE_BLOCK
	for x: int in [63, 65]:
		world.cells[(ground - 6) * WIDTH + x] = KFBlocks.STONE_BLOCK
