class_name KFBlocks
extends RefCounted
## Static block catalogue. Ids are stable: they are stored in maps and will be
## sent over the network, so never reorder them; only append.

enum { AIR, DIRT, STONE, BEDROCK, GOLD_ORE, WOOD_BLOCK, STONE_BLOCK, PLATFORM, LADDER, TRUNK, LEAVES }
enum Wall { NONE, DIRT, STONE }

const TILE: int = 8
const COUNT: int = 11

const NAMES: PackedStringArray = [
	"air", "dirt", "stone", "bedrock", "gold_ore", "wood_block",
	"stone_block", "platform", "ladder", "trunk", "leaves",
]
## Blocks movement from every side. Platforms are one-way and handled separately.
const SOLID: Array[bool] = [false, true, true, true, true, true, true, false, false, false, false]
## Natural terrain anchors structures and never needs support itself.
const NATURAL: Array[bool] = [false, true, true, true, true, false, false, false, false, false, false]
## Player-built pieces that obey structural support.
const PLACED: Array[bool] = [false, false, false, false, false, true, true, true, true, false, false]
## Hit points; 0 means indestructible (air has nothing to break).
const HP: PackedInt32Array = [0, 2, 4, 0, 5, 3, 6, 2, 1, 3, 1]
## Horizontal reach of support for placed blocks (cells beyond an anchor).
const SPAN: PackedInt32Array = [0, 0, 0, 0, 0, 5, 7, 3, 3, 0, 0]
## Row group in game/assets/generated/terrain.png (see tools/pixelforge/tiles.py).
const ATLAS_ROW: PackedInt32Array = [-1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
const WALL_ATLAS_ROW: PackedInt32Array = [-1, 10, 11]
const ATLAS_VARIANTS: int = 3

const COSTS: Dictionary = {
	WOOD_BLOCK: {"wood": 2},
	STONE_BLOCK: {"stone": 3},
	PLATFORM: {"wood": 1},
	LADDER: {"wood": 1},
}
const DROPS: Dictionary = {
	STONE: {"stone": 2},
	GOLD_ORE: {"gold": 3},
	TRUNK: {"wood": 3},
	WOOD_BLOCK: {"wood": 2},
	STONE_BLOCK: {"stone": 3},
	PLATFORM: {"wood": 1},
	LADDER: {"wood": 1},
}
## Debris colours used by effects when a block breaks.
const DEBRIS: Dictionary = {
	DIRT: [Color8(168, 116, 74), Color8(127, 82, 54), Color8(94, 58, 42)],
	STONE: [Color8(163, 165, 178), Color8(122, 124, 140), Color8(90, 92, 109)],
	GOLD_ORE: [Color8(255, 215, 94), Color8(122, 124, 140), Color8(217, 162, 58)],
	WOOD_BLOCK: [Color8(217, 156, 94), Color8(168, 108, 62), Color8(122, 74, 46)],
	STONE_BLOCK: [Color8(227, 214, 179), Color8(187, 172, 140), Color8(141, 127, 107)],
	PLATFORM: [Color8(217, 156, 94), Color8(168, 108, 62)],
	LADDER: [Color8(217, 156, 94), Color8(168, 108, 62)],
	TRUNK: [Color8(168, 108, 62), Color8(122, 74, 46), Color8(79, 47, 34)],
	LEAVES: [Color8(155, 211, 90), Color8(95, 168, 71), Color8(58, 122, 63)],
}


static func is_solid(id: int) -> bool:
	return SOLID[id]


static func is_natural(id: int) -> bool:
	return NATURAL[id]


static func is_placed(id: int) -> bool:
	return PLACED[id]


static func is_plant(id: int) -> bool:
	return id == TRUNK or id == LEAVES


static func is_breakable(id: int) -> bool:
	return HP[id] > 0


static func cost(id: int) -> Dictionary:
	return COSTS.get(id, {})


static func drop(id: int) -> Dictionary:
	return DROPS.get(id, {})


static func debris_colors(id: int) -> Array:
	return DEBRIS.get(id, [Color8(120, 110, 100)])


## Visual joining rule used by the autotiler: false means an exposed edge.
static func joins(id: int, other: int) -> bool:
	if SOLID[id]:
		return SOLID[other]
	match id:
		PLATFORM:
			return other == PLATFORM or SOLID[other]
		LADDER:
			return other == LADDER
		TRUNK:
			return other == TRUNK or other == LEAVES
		LEAVES:
			return other == LEAVES or other == TRUNK
	return false
