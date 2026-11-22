class_name KFItems
extends RefCounted
## Hotbar items. Positive values are block ids; tools and consumables are
## negative; blueprints occupy BLUEPRINT_BASE and below.

const PICKAXE: int = -1
const SWORD: int = -2
const BOW: int = -3
const BOMB: int = -4
const BLUEPRINT_BASE: int = -100
## Siege engines: MACHINE_BASE - KFMachine.Kind.
const MACHINE_BASE: int = -50


static func is_block(item: int) -> bool:
	return item > 0


static func is_blueprint(item: int) -> bool:
	return item <= BLUEPRINT_BASE


static func is_machine(item: int) -> bool:
	return item <= MACHINE_BASE and item > MACHINE_BASE - KFMachine.COUNT


static func machine_kind(item: int) -> int:
	return MACHINE_BASE - item


static func machine_item(kind: int) -> int:
	return MACHINE_BASE - kind


static func blueprint_index(item: int) -> int:
	return BLUEPRINT_BASE - item


static func blueprint_item(index: int) -> int:
	return BLUEPRINT_BASE - index
