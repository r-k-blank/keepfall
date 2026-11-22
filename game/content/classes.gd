class_name KFClasses
extends RefCounted
## Class catalogue. Health is counted in half hearts. Values are starting
## points for playtests and the simulation lab, not final balance.

enum { KNIGHT, ARCHER, BUILDER }

const COUNT: int = 3
const NAMES: PackedStringArray = ["knight", "archer", "builder"]
const LABELS: PackedStringArray = ["KNIGHT", "ARCHER", "BUILDER"]
const MAX_HEALTH: PackedInt32Array = [10, 6, 6]
const SPEED: PackedFloat32Array = [1.0, 1.05, 1.0]
const SPECIAL_COOLDOWN: PackedFloat32Array = [12.0, 15.0, 20.0]
const SPECIAL_NAMES: PackedStringArray = ["SHIELD RUSH", "ROPE ARROW", "SCAFFOLD"]
## Resources a Builder is topped up to on every (re)spawn in a match.
const BUILDER_KIT: Dictionary = {"wood": 150, "stone": 100, "iron": 10, "coal": 6}
const KNIGHT_BOMBS: int = 1


static func hotbar(cls: int, team: int) -> Array[int]:
	match cls:
		KNIGHT:
			return [KFItems.SWORD, KFItems.BOMB]
		ARCHER:
			return [KFItems.BOW]
	# Two pages of eight (KFHotbar.PAGE): blocks first, then plans and engines.
	var bar: Array[int] = [KFItems.PICKAXE, KFBlocks.WOOD_BLOCK, KFBlocks.STONE_BLOCK, KFBlocks.PLATFORM,
		KFBlocks.LADDER, KFBlocks.door_for(team), KFBlocks.IRON_BLOCK, KFBlocks.spikes_for(team),
		KFBlocks.TORCH, KFBlocks.KEG]
	for i: int in KFBlueprints.COUNT:
		bar.append(KFItems.blueprint_item(i))
	for kind: int in KFMachine.COUNT:
		bar.append(KFItems.machine_item(kind))
	return bar
