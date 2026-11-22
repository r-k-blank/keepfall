class_name KFLightMap
extends RefCounted
## Tile light levels (0..15) in two channels: `levels` is sky light, which
## falls down each column until the first natural solid block (buildings do
## not cast shadows into the soil) and then spreads with per-block decay;
## `glow` is light given off by torches and crystals (KFBlocks.LIGHT). Edits
## recompute only a window around them: a level-15 source can reach at most 15
## cells, so cells farther away are provably unaffected.

const MAX_LEVEL: int = 15
const MARGIN: int = MAX_LEVEL + 1

var world: KFWorldGrid
var levels: PackedByteArray = PackedByteArray()
var glow: PackedByteArray = PackedByteArray()
var sky_depth: PackedInt32Array = PackedInt32Array()


func setup(grid: KFWorldGrid) -> void:
	world = grid
	levels.resize(world.width * world.height)
	levels.fill(0)
	glow.resize(world.width * world.height)
	glow.fill(0)
	sky_depth.resize(world.width)
	for x: int in world.width:
		sky_depth[x] = _scan_sky(x)
	recompute(Rect2i(0, 0, world.width, world.height), false)


func level_at(x: int, y: int) -> int:
	if not world.in_bounds(x, y):
		return MAX_LEVEL
	return levels[y * world.width + x]


func glow_at(x: int, y: int) -> int:
	if not world.in_bounds(x, y):
		return 0
	return glow[y * world.width + x]


static func decay(block: int) -> int:
	if KFBlocks.is_natural(block):
		return 3
	if KFBlocks.is_solid(block):
		return 2
	return 1


## Recomputes light for cells changed inside `changed`; returns the updated rect.
func recompute(changed: Rect2i, expand: bool = true) -> Rect2i:
	var w: int = world.width
	var h: int = world.height
	var x0: int = changed.position.x - (MARGIN if expand else 0)
	var x1: int = changed.end.x - 1 + (MARGIN if expand else 0)
	var y0: int = changed.position.y - (MARGIN if expand else 0)
	var y1: int = changed.end.y - 1 + (MARGIN if expand else 0)
	x0 = clampi(x0, 0, w - 1)
	x1 = clampi(x1, 0, w - 1)
	for x: int in range(x0, x1 + 1):
		var old_depth: int = sky_depth[x]
		var new_depth: int = _scan_sky(x)
		sky_depth[x] = new_depth
		if old_depth != new_depth:
			y1 = maxi(y1, maxi(old_depth, new_depth) + MARGIN)
	y0 = clampi(y0, 0, h - 1)
	y1 = clampi(y1, 0, h - 1)
	var window: Rect2i = Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
	_spread(window, true)
	_spread(window, false)
	return window


## Floods one channel inside `window`, with the light entering from outside
## as fixed border sources.
func _spread(window: Rect2i, sky: bool) -> void:
	var w: int = world.width
	var x0: int = window.position.x
	var y0: int = window.position.y
	var x1: int = window.end.x - 1
	var y1: int = window.end.y - 1
	var field: PackedByteArray = levels if sky else glow
	# Plain Arrays (reference types): packed arrays stored inside an Array are
	# copy-on-write, so appending through buckets[lvl] would be lost.
	var buckets: Array = []
	for i: int in MAX_LEVEL + 1:
		buckets.append([])
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var i: int = y * w + x
			var lvl: int = (MAX_LEVEL if y < sky_depth[x] else 0) if sky else KFBlocks.LIGHT[world.cells[i]]
			field[i] = lvl
			if lvl > 0:
				buckets[lvl].append(i)
	for y: int in range(y0, y1 + 1):
		for x: int in [x0 - 1, x1 + 1]:
			_seed_border(buckets, field, x, y)
	for x: int in range(x0, x1 + 1):
		for y: int in [y0 - 1, y1 + 1]:
			_seed_border(buckets, field, x, y)

	for lvl: int in range(MAX_LEVEL, 0, -1):
		var bucket: Array = buckets[lvl]
		var k: int = 0
		while k < bucket.size():
			var i: int = bucket[k]
			k += 1
			if field[i] != lvl:
				continue
			var cx: int = i % w
			var cy: int = i / w
			for dir: int in 4:
				var nx: int = cx + (1 if dir == 0 else -1 if dir == 1 else 0)
				var ny: int = cy + (1 if dir == 2 else -1 if dir == 3 else 0)
				if nx < x0 or nx > x1 or ny < y0 or ny > y1:
					continue
				var j: int = ny * w + nx
				var nl: int = lvl - decay(world.cells[j])
				if nl > field[j]:
					field[j] = nl
					buckets[nl].append(j)
	if sky:
		levels = field
	else:
		glow = field


func _seed_border(buckets: Array, field: PackedByteArray, x: int, y: int) -> void:
	if not world.in_bounds(x, y):
		return
	var i: int = y * world.width + x
	var lvl: int = field[i]
	if lvl > 0:
		buckets[lvl].append(i)


func _scan_sky(x: int) -> int:
	for y: int in world.height:
		if KFBlocks.is_natural(world.cells[y * world.width + x]):
			return y
	return world.height
