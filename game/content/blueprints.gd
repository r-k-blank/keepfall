class_name KFBlueprints
extends RefCounted
## Blueprints: small structures a Builder raises block by block. A blueprint
## costs exactly the blocks it contains; the gain is speed, not power. Bots
## build their castles only through blueprints.
##
## Shapes are written top to bottom. The origin is the bottom-left cell, which
## sits on the ground. W wood, S stone, P platform, L ladder, D team door.
## TOWER: archer perch with team doors at the bottom. GATE: a stone gatehouse
## over a column of team doors. WALL: low crenellated cover that can be jumped onto.

const COUNT: int = 3
const NAMES: PackedStringArray = ["TOWER", "GATE", "WALL"]
const SHAPES: Array = [
	[
		"W.W",
		"WLW",
		"WLW",
		"WLW",
		"DLD",
		"DLD",
		"DLD",
	],
	[
		"SS",
		"SS",
		"SS",
		"D.",
		"D.",
		"D.",
	],
	[
		"S.S",
		"SSS",
	],
]


static func size(index: int) -> Vector2i:
	var rows: Array = SHAPES[index]
	return Vector2i(String(rows[0]).length(), rows.size())


static func block_for(symbol: String, team: int) -> int:
	match symbol:
		"W":
			return KFBlocks.WOOD_BLOCK
		"S":
			return KFBlocks.STONE_BLOCK
		"P":
			return KFBlocks.PLATFORM
		"L":
			return KFBlocks.LADDER
		"D":
			return KFBlocks.door_for(team)
	return KFBlocks.AIR


## World cells (x, y, block) in build order: bottom row first, so every block
## has its support before it is raised. `flip` mirrors the shape horizontally.
static func cells(index: int, origin: Vector2i, team: int, flip: bool) -> Array[Vector3i]:
	var rows: Array = SHAPES[index]
	var dims: Vector2i = size(index)
	var out: Array[Vector3i] = []
	for r: int in range(rows.size() - 1, -1, -1):
		var row: String = rows[r]
		for c: int in dims.x:
			var block: int = block_for(row[dims.x - 1 - c] if flip else row[c], team)
			if block != KFBlocks.AIR:
				out.append(Vector3i(origin.x + c, origin.y - (rows.size() - 1 - r), block))
	return out


static func cost(index: int, team: int) -> Dictionary:
	var total: Dictionary = {}
	for e: Vector3i in cells(index, Vector2i.ZERO, team, false):
		var c: Dictionary = KFBlocks.cost(e.z)
		for key: String in c:
			total[key] = int(total.get(key, 0)) + int(c[key])
	return total
