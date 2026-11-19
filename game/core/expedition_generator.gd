class_name PAExpeditionGenerator
extends RefCounted
## Adds a dry, reversible exploration loop beyond the existing fortifications.
## Rooms are vetted templates; the separate selector owns only seed -> variant.

const WorldData = preload("res://game/core/world_state.gd")
const Layout = preload("res://game/core/expedition_layout.gd")
const MINE_FLOOR: int = 40


static func build(world: WorldData, seed_text: String, ridge_point: Vector2) -> Dictionary:
	var selection: Dictionary = Layout.pick(seed_text)
	var variant: int = clampi(int(selection.get("variant", 0)), 0, Layout.VARIANT_COUNT - 1)
	var rooms: Array[Rect2i] = _rooms(variant)
	for room: Rect2i in rooms:
		for x: int in range(room.position.x, room.end.x):
			for y: int in range(room.position.y, room.end.y):
				world.set_cell(Vector2i(x, y), WorldData.Cell.AIR)
	# A three-cell-high gallery joins the chambers. Its shared stone floor makes
	# every objective accessible without forcing a class change or construction.
	for x: int in range(117, 140):
		for y: int in range(37, MINE_FLOOR):
			world.set_cell(Vector2i(x, y), WorldData.Cell.AIR)
		world.set_cell(Vector2i(x, MINE_FLOOR), WorldData.Cell.STONE)
	# The western ladder also rises to the fort roof. Without this landing the
	# drop past its right-hand wall would have no non-builder return route.
	_shaft(world, 117, 119, 118, 21, 21)
	_landing(world, 117, 120, 23)
	_landing(world, 117, 119, 30)
	_shaft(world, 136, 138, 137, 24, 27)
	_landing(world, 136, 138, 30)
	var archive_room: Rect2i = rooms.back()
	var archive_x: int = archive_room.position.x + archive_room.size.x / 2
	var archive: Vector2 = Vector2(archive_x * WorldData.TILE, MINE_FLOOR * WorldData.TILE - 16)
	return {
		"id": "forgotten_mine_v1",
		"rooms": rooms,
		"entrances": [Vector2(118 * WorldData.TILE, 464), Vector2(137 * WorldData.TILE, 464)],
		"objectives": [
			{"id": "ridge_survey", "title": "Cercetează creasta", "position": ridge_point},
			{"id": "mine_archive", "title": "Găsește arhiva minerilor", "position": archive},
		],
	}


static func _shaft(world: WorldData, first: int, last: int, ladder_x: int, clear_top: int, ladder_top: int) -> void:
	for x: int in range(first, last + 1):
		for y: int in range(clear_top, MINE_FLOOR):
			world.set_cell(Vector2i(x, y), WorldData.Cell.AIR)
	for y: int in range(ladder_top, MINE_FLOOR):
		world.set_cell(Vector2i(ladder_x, y), WorldData.Cell.LADDER)


static func _landing(world: WorldData, first: int, last: int, floor_y: int) -> void:
	for x: int in range(first, last + 1):
		world.set_cell(Vector2i(x, floor_y), WorldData.Cell.PLATFORM)


static func _rooms(variant: int) -> Array[Rect2i]:
	match variant:
		1: return [Rect2i(120, 32, 8, 8), Rect2i(132, 35, 6, 5)]
		2: return [Rect2i(121, 34, 6, 6), Rect2i(130, 32, 8, 8)]
		3: return [Rect2i(120, 35, 5, 5), Rect2i(128, 33, 5, 7), Rect2i(135, 34, 4, 6)]
		4: return [Rect2i(120, 31, 7, 9), Rect2i(130, 34, 9, 6)]
		5: return [Rect2i(121, 33, 8, 7), Rect2i(132, 32, 6, 8)]
		6: return [Rect2i(120, 34, 5, 6), Rect2i(127, 32, 5, 8), Rect2i(134, 35, 5, 5)]
		7: return [Rect2i(121, 32, 6, 8), Rect2i(130, 31, 8, 9)]
		_: return [Rect2i(120, 33, 7, 7), Rect2i(131, 34, 7, 6)]
