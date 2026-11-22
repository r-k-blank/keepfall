class_name KFTreeGen
extends RefCounted
## Deterministic tree shapes for the map generators. A tree is one column of
## TRUNK cells (so one cut fells it) plus LEAVES; Archers climb the trunk and
## stand on the leaves.

enum Kind { OAK, BIRCH, PINE, PALM, WILLOW, DEAD }

## Species per biome, weighted by repetition.
const BIOME_KINDS: Dictionary = {
	"greenvale": [Kind.OAK, Kind.OAK, Kind.BIRCH, Kind.PINE],
	"emberwood": [Kind.OAK, Kind.BIRCH, Kind.BIRCH, Kind.OAK, Kind.DEAD],
	"frostpeak": [Kind.PINE, Kind.PINE, Kind.PINE, Kind.DEAD],
	"sunscar": [Kind.PALM, Kind.PALM, Kind.PALM, Kind.PALM, Kind.DEAD],
	"gloomfen": [Kind.WILLOW, Kind.WILLOW, Kind.OAK, Kind.OAK, Kind.DEAD],
}


static func kind_for(biome: String, rng: KFWorldGen.Rng) -> int:
	var kinds: Array = BIOME_KINDS.get(biome, BIOME_KINDS["greenvale"])
	return int(kinds[rng.range_i(0, kinds.size() - 1)])


## Cells as (dx, dy, block); dy is negative upwards and the lowest trunk cell
## is (0, -1), right above the ground row. `max_height` caps the trunk.
static func build(kind: int, rng: KFWorldGen.Rng, max_height: int) -> Array[Vector3i]:
	var h: int = 8
	match kind:
		Kind.OAK:
			h = rng.range_i(8, 12)
		Kind.BIRCH:
			h = rng.range_i(10, 14)
		Kind.PINE:
			h = rng.range_i(11, 15)
		Kind.PALM:
			h = rng.range_i(8, 11)
		Kind.WILLOW:
			h = rng.range_i(8, 10)
		Kind.DEAD:
			h = rng.range_i(6, 9)
	h = clampi(h, 4, maxi(4, max_height))
	var leaves: Dictionary = {}
	match kind:
		Kind.OAK:
			_ellipse(leaves, 0.0, -h - 0.6, 3.3, 2.5)
			_ellipse(leaves, -2.2, -h + 1.2, 2.2, 1.6)
			_ellipse(leaves, 2.2, -h + 0.8, 2.3, 1.7)
			_tuft(leaves, rng, -rng.range_i(int(h * 0.45), int(h * 0.6)))
		Kind.BIRCH:
			_ellipse(leaves, 0.0, -h + 0.6, 2.2, 4.2)
			_tuft(leaves, rng, -rng.range_i(int(h * 0.4), int(h * 0.5)))
		Kind.PINE:
			_pine(leaves, h)
		Kind.PALM:
			_palm(leaves, h)
		Kind.WILLOW:
			_ellipse(leaves, 0.0, -h + 0.0, 4.4, 2.3)
			for dx: int in [-4, -3, 3, 4]:
				for k: int in rng.range_i(2, 4):
					leaves[Vector2i(dx, -h + 1 + k)] = true
			for dx: int in [-2, 2]:
				leaves[Vector2i(dx, -h + 2)] = true
		Kind.DEAD:
			var side: int = 1 if rng.randf() < 0.5 else -1
			leaves[Vector2i(side, -h + 1)] = true
			leaves[Vector2i(side * 2, -h)] = true
	var out: Array[Vector3i] = []
	for y: int in range(1, h + 1):
		out.append(Vector3i(0, -y, KFBlocks.TRUNK))
		leaves.erase(Vector2i(0, -y))
	for c: Vector2i in leaves:
		out.append(Vector3i(c.x, c.y, KFBlocks.LEAVES))
	return out


static func _ellipse(leaves: Dictionary, cx: float, cy: float, rx: float, ry: float) -> void:
	for y: int in range(floori(cy - ry), ceili(cy + ry) + 1):
		for x: int in range(floori(cx - rx), ceili(cx + rx) + 1):
			var nx: float = (x - cx) / rx
			var ny: float = (y - cy) / ry
			if nx * nx + ny * ny <= 1.0:
				leaves[Vector2i(x, y)] = true


## A leafy side branch half-way up: a foothold on the way to the crown.
static func _tuft(leaves: Dictionary, rng: KFWorldGen.Rng, y: int) -> void:
	var side: int = 1 if rng.randf() < 0.5 else -1
	for dx: int in range(1, 4):
		leaves[Vector2i(side * dx, y)] = true
		if dx < 3:
			leaves[Vector2i(side * dx, y - 1)] = true


static func _pine(leaves: Dictionary, h: int) -> void:
	var rows: int = h - 1
	for k: int in rows:
		var y: int = -h - 2 + k
		var w: int = mini(4, 1 + int(k * 0.36)) - (1 if k % 3 == 0 else 0)
		for dx: int in range(-w, w + 1):
			leaves[Vector2i(dx, y)] = true


static func _palm(leaves: Dictionary, h: int) -> void:
	for e: Vector2i in [Vector2i(0, -h - 1), Vector2i(1, -h - 1), Vector2i(2, -h - 1), Vector2i(1, -h), Vector2i(3, -h - 1),
			Vector2i(3, -h), Vector2i(4, -h), Vector2i(4, -h + 1), Vector2i(2, -h), Vector2i(1, -h - 2)]:
		leaves[e] = true
		leaves[Vector2i(-e.x, e.y)] = true
