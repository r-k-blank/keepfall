class_name KFBlocks
extends RefCounted
## Static block catalogue. Ids are stable: they are stored in maps and will be
## sent over the network, so never reorder them; only append.

enum {
	AIR, DIRT, STONE, BEDROCK, GOLD_ORE, WOOD_BLOCK, STONE_BLOCK, PLATFORM, LADDER, TRUNK, LEAVES,
	ROPE, SCAFFOLD, KEYSTONE, DOOR_RED, DOOR_BLUE, THRONE,
	COAL_ORE, IRON_ORE, CRYSTAL, IRON_BLOCK, SPIKES_RED, SPIKES_BLUE, TORCH, KEG,
}
## BRICK and WOOD are background ruins: they never collide.
enum Wall { NONE, DIRT, STONE, BRICK, WOOD }

const TILE: int = 8
const COUNT: int = 25

const NAMES: PackedStringArray = [
	"air", "dirt", "stone", "bedrock", "gold_ore", "wood_block",
	"stone_block", "platform", "ladder", "trunk", "leaves",
	"rope", "scaffold", "keystone", "door_red", "door_blue", "throne",
	"coal_ore", "iron_ore", "crystal", "iron_block", "spikes_red", "spikes_blue", "torch", "keg",
]
## Blocks movement from every side. Platforms are one-way and handled separately.
## Team doors are solid only for the other team (see blocks_team()).
const SOLID: Array[bool] = [
	false, true, true, true, true, true, true, false, false, false, false,
	false, false, true, true, true, true,
	true, true, true, true, false, false, false, true,
]
## Natural terrain anchors structures and never needs support itself.
const NATURAL: Array[bool] = [
	false, true, true, true, true, false, false, false, false, false, false,
	false, false, true, false, false, false,
	true, true, true, false, false, false, false, false,
]
## Player-built pieces that obey structural support.
const PLACED: Array[bool] = [
	false, false, false, false, false, true, true, true, true, false, false,
	false, false, false, true, true, false,
	false, false, false, true, true, true, true, true,
]
## Hit points; 0 means indestructible (air has nothing to break).
const HP: PackedInt32Array = [0, 2, 4, 0, 5, 3, 6, 2, 1, 5, 1, 1, 1, 0, 4, 4, 6,
	4, 6, 4, 14, 3, 3, 1, 1]
## Horizontal reach of support for placed blocks (cells beyond an anchor).
const SPAN: PackedInt32Array = [0, 0, 0, 0, 0, 5, 7, 3, 3, 0, 0, 0, 0, 0, 4, 4, 0,
	0, 0, 0, 8, 0, 0, 1, 0]
## Row group in game/assets/generated/terrain.png (see tools/pixelforge/tiles.py).
const ATLAS_ROW: PackedInt32Array = [-1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 12, 13, 14, 15, 16, 17,
	18, 19, 20, 21, 22, 23, 24, 25]
const WALL_ATLAS_ROW: PackedInt32Array = [-1, 10, 11, 26, 27]
const ATLAS_VARIANTS: int = 8
## Wood-like blocks: a Knight's charged slash hurts them (and fire will, later).
const WOODEN: Array[bool] = [
	false, false, false, false, false, true, false, true, true, true, true,
	true, true, false, true, true, false,
	false, false, false, false, false, false, true, true,
]
## Light given off by a block (0..15, see KFLightMap).
const LIGHT: PackedInt32Array = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 7, 0, 0, 0, 13, 0]

const COSTS: Dictionary = {
	WOOD_BLOCK: {"wood": 2},
	STONE_BLOCK: {"stone": 3},
	PLATFORM: {"wood": 1},
	LADDER: {"wood": 1},
	DOOR_RED: {"wood": 3},
	DOOR_BLUE: {"wood": 3},
	IRON_BLOCK: {"iron": 2, "stone": 1},
	SPIKES_RED: {"wood": 2, "iron": 1},
	SPIKES_BLUE: {"wood": 2, "iron": 1},
	TORCH: {"wood": 1, "coal": 1},
	KEG: {"wood": 4, "coal": 4},
}
const DROPS: Dictionary = {
	STONE: {"stone": 2},
	GOLD_ORE: {"gold": 3},
	COAL_ORE: {"coal": 3},
	IRON_ORE: {"iron": 2},
	CRYSTAL: {"gold": 2},
	IRON_BLOCK: {"iron": 2},
	SPIKES_RED: {"iron": 1},
	SPIKES_BLUE: {"iron": 1},
	TORCH: {"wood": 1},
	TRUNK: {"wood": 3},
	WOOD_BLOCK: {"wood": 2},
	STONE_BLOCK: {"stone": 3},
	PLATFORM: {"wood": 1},
	LADDER: {"wood": 1},
	DOOR_RED: {"wood": 3},
	DOOR_BLUE: {"wood": 3},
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
	ROPE: [Color8(217, 190, 130), Color8(168, 140, 90)],
	SCAFFOLD: [Color8(217, 156, 94), Color8(168, 108, 62)],
	DOOR_RED: [Color8(217, 156, 94), Color8(229, 87, 74), Color8(122, 74, 46)],
	DOOR_BLUE: [Color8(217, 156, 94), Color8(90, 143, 230), Color8(122, 74, 46)],
	THRONE: [Color8(255, 215, 94), Color8(178, 58, 63), Color8(217, 162, 58)],
	COAL_ORE: [Color8(48, 46, 60), Color8(90, 92, 109), Color8(122, 124, 140)],
	IRON_ORE: [Color8(214, 160, 130), Color8(170, 110, 88), Color8(122, 124, 140)],
	CRYSTAL: [Color8(190, 240, 255), Color8(120, 190, 240), Color8(150, 120, 230)],
	IRON_BLOCK: [Color8(200, 208, 222), Color8(140, 148, 166), Color8(90, 96, 116)],
	SPIKES_RED: [Color8(200, 208, 222), Color8(140, 148, 166)],
	SPIKES_BLUE: [Color8(200, 208, 222), Color8(140, 148, 166)],
	TORCH: [Color8(255, 179, 71), Color8(122, 74, 46)],
	KEG: [Color8(168, 108, 62), Color8(79, 47, 34), Color8(90, 92, 109)],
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


static func is_wooden(id: int) -> bool:
	return WOODEN[id]


static func is_climbable(id: int) -> bool:
	return id == LADDER or id == ROPE


## Climbable for a given class: Archers also climb tree trunks.
static func climbable_by(id: int, tree_climber: bool) -> bool:
	return id == LADDER or id == ROPE or (tree_climber and id == TRUNK)


static func spikes_for(team: int) -> int:
	return SPIKES_RED if team == 0 else SPIKES_BLUE


## Team whose spikes these are, or -1.
static func spike_team(id: int) -> int:
	if id == SPIKES_RED:
		return 0
	if id == SPIKES_BLUE:
		return 1
	return -1


## Blocks that hang on a structure but never hold anything else up.
static func is_bearing(id: int) -> bool:
	return id != LADDER and id != TORCH and id != KEG and spike_team(id) < 0


static func is_ore(id: int) -> bool:
	return id == GOLD_ORE or id == COAL_ORE or id == IRON_ORE or id == CRYSTAL


static func door_for(team: int) -> int:
	return DOOR_RED if team == 0 else DOOR_BLUE


## Team that owns a door block, or -1 for everything else.
static func door_team(id: int) -> int:
	if id == DOOR_RED:
		return 0
	if id == DOOR_BLUE:
		return 1
	return -1


## Whether `id` stops a body of `team` (team -1: doors block everyone).
static func blocks_team(id: int, team: int) -> bool:
	if not SOLID[id]:
		return false
	var owner: int = door_team(id)
	return owner < 0 or owner != team


static func cost(id: int) -> Dictionary:
	return COSTS.get(id, {})


static func drop(id: int) -> Dictionary:
	return DROPS.get(id, {})


static func debris_colors(id: int) -> Array:
	return DEBRIS.get(id, [Color8(120, 110, 100)])


## Visual joining rule used by the autotiler: false means an exposed edge.
static func joins(id: int, other: int) -> bool:
	if id == DOOR_RED or id == DOOR_BLUE or id == THRONE or id == KEG or spike_team(id) >= 0:
		return other == id
	if id == TORCH:
		return is_bearing(other) and (PLACED[other] or NATURAL[other])
	if SOLID[id]:
		return SOLID[other] and door_team(other) < 0 and other != KEG
	match id:
		PLATFORM:
			return other == PLATFORM or SOLID[other]
		LADDER:
			return other == LADDER
		ROPE:
			return other == ROPE or SOLID[other]
		SCAFFOLD:
			return other == SCAFFOLD
		TRUNK:
			return other == TRUNK or other == LEAVES
		LEAVES:
			return other == LEAVES or other == TRUNK
	return false
