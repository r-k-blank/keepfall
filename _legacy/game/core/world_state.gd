class_name PAWorld
extends RefCounted
## Data and validation shared by the renderer, player commands and save files.
## Pieces currently occupy one cell. Future objects must supply a footprint and
## run these checks for every occupied cell before committing the whole command.

const TILE: int = 16
const DIG_REACH: float = 40.0
const SAVE_VERSION: int = 1
enum Cell { AIR = 0, DIRT = 1, STONE = 2, BEDROCK = 3, WOOD = 4, PLATFORM = 5, LADDER = 6, BARRICADE = 7 }

const BUILD_COSTS: Dictionary = {
	Cell.WOOD: {"wood": 4, "stone": 0},
	Cell.PLATFORM: {"wood": 3, "stone": 0},
	Cell.LADDER: {"wood": 2, "stone": 0},
	Cell.BARRICADE: {"wood": 6, "stone": 1},
}
const SUPPORT_DIRECTIONS: Array[Vector2i] = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]

var width: int = 0
var height: int = 0
var cells: PackedInt32Array = PackedInt32Array()
var inventory: Dictionary = {"wood": 60, "stone": 24}
var metadata: Dictionary = {}


func init_grid(w: int, h: int) -> void:
	width = maxi(0, w)
	height = maxi(0, h)
	cells.resize(width * height)
	cells.fill(Cell.AIR)
	inventory = {"wood": 60, "stone": 24}
	metadata = {}


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func get_cell(cell: Vector2i) -> int:
	if not in_bounds(cell):
		return Cell.BEDROCK
	return cells[cell.y * width + cell.x]


func set_cell(cell: Vector2i, kind: int) -> void:
	if in_bounds(cell) and kind >= Cell.AIR and kind <= Cell.BARRICADE:
		cells[cell.y * width + cell.x] = kind


func is_solid(cell: Vector2i) -> bool:
	var kind: int = get_cell(cell)
	return kind != Cell.AIR and kind != Cell.LADDER


func is_reserved(cell: Vector2i) -> bool:
	var protected: Array = metadata.get("protected_rects", [])
	for raw_rect: Variant in protected:
		if raw_rect is Rect2i and raw_rect.has_point(cell):
			return true
	return false


func is_hydraulic(cell: Vector2i) -> bool:
	var point: Vector2 = Vector2(cell * TILE) + Vector2.ONE * float(TILE) * 0.5
	var basins: Array = metadata.get("basins", [])
	for raw_basin: Variant in basins:
		if raw_basin is Dictionary:
			var basin_rect: Variant = raw_basin.get("rect")
			if basin_rect is Rect2 and basin_rect.has_point(point):
				return true
	return false


func placement(cell: Vector2i, kind: int, player_rect: Rect2, commit: bool = false) -> Dictionary:
	var cost: Dictionary = BUILD_COSTS.get(kind, {}).duplicate()
	if not BUILD_COSTS.has(kind):
		return _placement_result(false, "Alege o piesă de construcție", cost)
	if not in_bounds(cell):
		return _placement_result(false, "În afara lumii", cost)
	if not _within_reach(cell, player_rect):
		return _placement_result(false, "Prea departe — apropie-te", cost)
	if is_reserved(cell):
		return _placement_result(false, "Loc rezervat mecanismului", cost)
	if is_hydraulic(cell):
		return _placement_result(false, "Canal hidraulic protejat", cost)
	if get_cell(cell) != Cell.AIR:
		return _placement_result(false, "Celula este ocupată", cost)
	var tile_rect: Rect2 = Rect2(Vector2(cell * TILE), Vector2.ONE * TILE)
	if tile_rect.intersects(player_rect):
		return _placement_result(false, "Personajul ocupă acest loc", cost)
	if not _has_support(cell):
		return _placement_result(false, "Lipsește un suport alăturat", cost)
	for resource: String in ["wood", "stone"]:
		if int(inventory.get(resource, 0)) < int(cost.get(resource, 0)):
			return _placement_result(false, "Materiale insuficiente", cost)
	if commit:
		for resource: String in ["wood", "stone"]:
			inventory[resource] = int(inventory.get(resource, 0)) - int(cost.get(resource, 0))
		set_cell(cell, kind)
	return _placement_result(true, "Poți construi aici", cost)


func remove_cell(cell: Vector2i, player_rect: Rect2) -> Dictionary:
	var preview: Dictionary = removal_preview(cell, player_rect)
	if not bool(preview["valid"]):
		return preview
	var kind: int = get_cell(cell)
	var reward: Dictionary = {"wood": 0, "stone": 0}
	match kind:
		Cell.STONE: reward["stone"] = 2
		Cell.WOOD: reward["wood"] = 2
		Cell.PLATFORM, Cell.LADDER: reward["wood"] = 1
		Cell.BARRICADE: reward["wood"] = 3
	set_cell(cell, Cell.AIR)
	for resource: String in ["wood", "stone"]:
		inventory[resource] = int(inventory.get(resource, 0)) + int(reward[resource])
	return {"valid": true, "reason": "Bloc îndepărtat", "reward": reward}


func removal_preview(cell: Vector2i, player_rect: Rect2) -> Dictionary:
	if not in_bounds(cell):
		return {"valid": false, "reason": "În afara lumii"}
	var target: Vector2 = Vector2(cell * TILE) + Vector2(8, 8)
	var origin: Vector2 = player_rect.get_center()
	if origin.distance_to(target) > DIG_REACH:
		return {"valid": false, "reason": "Prea departe pentru săpare · apropie-te (2½ blocuri)"}
	var kind: int = get_cell(cell)
	if kind == Cell.BEDROCK or is_reserved(cell) or is_hydraulic(cell):
		return {"valid": false, "reason": "Fundație sau mecanism protejat"}
	if kind == Cell.AIR:
		return {"valid": false, "reason": "Nu există un bloc aici"}
	for step: int in range(1, maxi(2, ceili(origin.distance_to(target) / 3.0))):
		var sample: Vector2 = origin.move_toward(target, step * 3.0)
		var crossed: Vector2i = Vector2i(floori(sample.x / TILE), floori(sample.y / TILE))
		if crossed != cell and get_cell(crossed) not in [Cell.AIR, Cell.LADDER, Cell.PLATFORM]:
			return {"valid": false, "reason": "Îndepărtează întâi blocul din fața țintei"}
	return {"valid": true, "reason": "Poți săpa aici · rază 2½ blocuri"}


func serialize() -> Dictionary:
	var saved_cells: Array = []
	saved_cells.resize(cells.size())
	for index: int in range(cells.size()):
		saved_cells[index] = cells[index]
	return {
		"format_version": SAVE_VERSION,
		"width": width,
		"height": height,
		"cells": saved_cells,
		"inventory": inventory.duplicate(true),
		"metadata": _encode_data(metadata),
	}


func restore(data: Dictionary) -> bool:
	# Build and validate every part first. Failed loads must leave the live world
	# untouched, including its inventory and generator metadata.
	if not _whole_number(data.get("format_version")) or int(data["format_version"]) != SAVE_VERSION:
		return false
	if not _whole_number(data.get("width")) or not _whole_number(data.get("height")):
		return false
	var restored_width: int = int(data["width"])
	var restored_height: int = int(data["height"])
	if restored_width < 16 or restored_width > 512 or restored_height < 16 or restored_height > 256:
		return false
	var raw_cells: Variant = data.get("cells")
	if not raw_cells is Array or raw_cells.size() != restored_width * restored_height:
		return false
	var restored_cells: PackedInt32Array = PackedInt32Array()
	restored_cells.resize(raw_cells.size())
	for index: int in range(raw_cells.size()):
		if not _whole_number(raw_cells[index]):
			return false
		var kind: int = int(raw_cells[index])
		if kind < Cell.AIR or kind > Cell.BARRICADE:
			return false
		restored_cells[index] = kind
	var raw_inventory: Variant = data.get("inventory")
	if not raw_inventory is Dictionary:
		return false
	var restored_inventory: Dictionary = {}
	for resource: String in ["wood", "stone"]:
		if not _whole_number(raw_inventory.get(resource)):
			return false
		var amount: int = int(raw_inventory[resource])
		if amount < 0 or amount > 1000000:
			return false
		restored_inventory[resource] = amount
	var restored_metadata: Variant = _decode_data(data.get("metadata"))
	if not restored_metadata is Dictionary or not _valid_metadata(restored_metadata, restored_width, restored_height):
		return false
	width = restored_width
	height = restored_height
	cells = restored_cells
	inventory = restored_inventory
	metadata = restored_metadata
	return true


func _within_reach(cell: Vector2i, player_rect: Rect2) -> bool:
	var center: Vector2 = Vector2(cell * TILE) + Vector2.ONE * TILE * 0.5
	return center.distance_squared_to(player_rect.get_center()) <= float(6 * TILE) * float(6 * TILE)


func _has_support(cell: Vector2i) -> bool:
	for direction: Vector2i in SUPPORT_DIRECTIONS:
		var neighbor: Vector2i = cell + direction
		if in_bounds(neighbor) and get_cell(neighbor) != Cell.AIR:
			return true
	return false


func _placement_result(valid: bool, reason: String, cost: Dictionary) -> Dictionary:
	return {"valid": valid, "reason": reason, "cost": cost}


static func _whole_number(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) != TYPE_FLOAT:
		return false
	var number: float = float(value)
	return is_finite(number) and number == floor(number) and absf(number) < 9007199254740992.0


static func _encode_data(value: Variant) -> Variant:
	# JSON parses ordinary numeric literals as floats. Tags keep metadata IDs,
	# versions and variant indices integer-valued across a round trip.
	if typeof(value) == TYPE_INT:
		return {"_kind": "int", "value": value}
	if value is Vector2:
		return {"_kind": "Vector2", "x": value.x, "y": value.y}
	if value is Vector2i:
		return {"_kind": "Vector2i", "x": value.x, "y": value.y}
	if value is Rect2:
		return {"_kind": "Rect2", "x": value.position.x, "y": value.position.y, "w": value.size.x, "h": value.size.y}
	if value is Rect2i:
		return {"_kind": "Rect2i", "x": value.position.x, "y": value.position.y, "w": value.size.x, "h": value.size.y}
	if value is Dictionary:
		var encoded_dictionary: Dictionary = {}
		for key: Variant in value:
			encoded_dictionary[str(key)] = _encode_data(value[key])
		return encoded_dictionary
	if value is Array:
		var encoded_array: Array = []
		for item: Variant in value:
			encoded_array.append(_encode_data(item))
		return encoded_array
	return value


static func _decode_data(value: Variant) -> Variant:
	if value is Dictionary:
		var tag: String = str(value.get("_kind", ""))
		if tag == "int":
			return int(value["value"]) if _whole_number(value.get("value")) else null
		if tag in ["Vector2", "Vector2i", "Rect2", "Rect2i"]:
			for key: String in ["x", "y"]:
				if not _finite_number(value.get(key)):
					return null
			if tag == "Vector2":
				return Vector2(float(value["x"]), float(value["y"]))
			if tag == "Vector2i":
				if not _whole_number(value["x"]) or not _whole_number(value["y"]):
					return null
				return Vector2i(int(value["x"]), int(value["y"]))
			for key: String in ["w", "h"]:
				if not _finite_number(value.get(key)):
					return null
			if tag == "Rect2":
				return Rect2(float(value["x"]), float(value["y"]), float(value["w"]), float(value["h"]))
			for key: String in ["x", "y", "w", "h"]:
				if not _whole_number(value[key]):
					return null
			return Rect2i(int(value["x"]), int(value["y"]), int(value["w"]), int(value["h"]))
		var decoded_dictionary: Dictionary = {}
		for key: Variant in value:
			decoded_dictionary[key] = _decode_data(value[key])
		return decoded_dictionary
	if value is Array:
		var decoded_array: Array = []
		for item: Variant in value:
			decoded_array.append(_decode_data(item))
		return decoded_array
	return value


static func _finite_number(value: Variant) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(float(value))


static func _valid_metadata(data: Dictionary, w: int, h: int) -> bool:
	if not data.get("seed") is String or not _whole_number(data.get("version")) or int(data["version"]) not in [1, 2, 3, 4]:
		return false
	# Earlier generator versions have no expedition. Version 4 must preserve its
	# generated rooms/objectives rather than silently accepting an incomplete save.
	if int(data["version"]) == 4 and not data.has("expedition"):
		return false
	var bounds: Rect2 = Rect2(0, 0, w * TILE, h * TILE)
	for key: String in ["spawn", "goal", "valve_position"]:
		var point: Variant = data.get(key)
		if not point is Vector2 or not point.is_finite() or not bounds.has_point(point):
			return false
	if not data.get("bounds_rect") is Rect2 or data["bounds_rect"] != bounds:
		return false
	var gate: Variant = data.get("gate_cell")
	if not gate is Vector2i or gate.x < 0 or gate.y < 0 or gate.x >= w or gate.y + 3 > h:
		return false
	var basins: Variant = data.get("basins")
	# Both generator versions preserve this explicit ordered topology.
	# The renderer associates these three entries with the hydraulic model's
	# reservoir/wheel/float states; accepting fewer or reordered entries can crash
	# presentation or attach a mechanism to the wrong pool after loading.
	if not basins is Array or basins.size() != 3:
		return false
	var ids: Dictionary = {}
	var expected_ids: Array[String] = ["reservoir", "wheel", "float"]
	for basin_index: int in range(basins.size()):
		var raw_basin: Variant = basins[basin_index]
		if not raw_basin is Dictionary or not raw_basin.get("id") is String:
			return false
		var basin_rect: Variant = raw_basin.get("rect")
		var id: String = raw_basin["id"]
		if id != expected_ids[basin_index] or ids.has(id) or not basin_rect is Rect2:
			return false
		if not basin_rect.position.is_finite() or not basin_rect.size.is_finite():
			return false
		if basin_rect.size.x <= 0 or basin_rect.size.y <= 0 or not bounds.encloses(basin_rect):
			return false
		ids[id] = true
	var platform: Variant = data.get("platform_rect")
	var platform_top: Variant = data.get("platform_top_y")
	if not platform is Rect2 or not platform.position.is_finite() or not platform.size.is_finite():
		return false
	if platform.size.x <= 0.0 or platform.size.y <= 0.0 or not bounds.encloses(platform):
		return false
	if not _finite_number(platform_top) or float(platform_top) < 32.0 or float(platform_top) > platform.position.y:
		return false
	var protected: Variant = data.get("protected_rects", [])
	if not protected is Array or protected.size() > 256:
		return false
	for raw_rect: Variant in protected:
		if not raw_rect is Rect2i or raw_rect.size.x <= 0 or raw_rect.size.y <= 0:
			return false
		if not Rect2i(0, 0, w, h).encloses(raw_rect):
			return false
	var decorations: Variant = data.get("decorations", [])
	if not decorations is Array or decorations.size() > 4096:
		return false
	for raw_detail: Variant in decorations:
		if not raw_detail is Dictionary or raw_detail.get("kind", "") not in ["grass", "shrub", "rock"]:
			return false
		var detail_position: Variant = raw_detail.get("position")
		if not detail_position is Vector2 or not detail_position.is_finite() or not bounds.has_point(detail_position):
			return false
	return _valid_optional_metadata(data, w, h, bounds)


static func _valid_optional_metadata(data: Dictionary, w: int, h: int, bounds: Rect2) -> bool:
	for key: String in ["tower_rects", "tower_ladders"]:
		if data.has(key):
			if not data[key] is Array or data[key].size() > 16:
				return false
			for rect: Variant in data[key]:
				if not rect is Rect2i or rect.size.x <= 0 or rect.size.y <= 0 or not Rect2i(0, 0, w, h).encloses(rect):
					return false
	if data.has("fort_backgrounds"):
		if not data["fort_backgrounds"] is Array or data["fort_backgrounds"].size() > 16:
			return false
		for rect: Variant in data["fort_backgrounds"]:
			if not rect is Rect2 or not rect.position.is_finite() or not rect.size.is_finite() or rect.size.x <= 0 or rect.size.y <= 0 or not bounds.encloses(rect):
				return false
	if data.has("tower_waypoints"):
		if not data["tower_waypoints"] is Array or data["tower_waypoints"].size() > 16:
			return false
		for point: Variant in data["tower_waypoints"]:
			if not _bounded_point(point, bounds):
				return false
	# Version 1 saves predate these fields. Keep them optional, but check the
	# complete value before committing when a save supplies one of them.
	if data.has("surface_heights"):
		var heights: Variant = data["surface_heights"]
		if not heights is Array or heights.size() != w:
			return false
		for value: Variant in heights:
			if not _whole_number(value) or int(value) < 0 or int(value) >= h:
				return false
	if data.has("crate_positions"):
		var crates: Variant = data["crate_positions"]
		if not crates is Array or crates.size() > 3:
			return false
		for point: Variant in crates:
			if not _bounded_point(point, bounds):
				return false
	if data.has("enemy_spawns"):
		var spawns: Variant = data["enemy_spawns"]
		if not spawns is Array or spawns.size() > 6:
			return false
		for spawn: Variant in spawns:
			if not spawn is Dictionary or spawn.get("kind") not in ["sword", "archer", "builder"]:
				return false
			if not _bounded_point(spawn.get("position"), bounds):
				return false
			for key: String in ["patrol_left", "patrol_right"]:
				if spawn.has(key) and (not _finite_number(spawn[key]) or float(spawn[key]) < 0.0 or float(spawn[key]) > bounds.end.x):
					return false
			if spawn.has("patrol_left") and spawn.has("patrol_right") and float(spawn["patrol_left"]) > float(spawn["patrol_right"]):
				return false
	if data.has("landmarks"):
		var landmarks: Variant = data["landmarks"]
		if not landmarks is Array or landmarks.size() > 64:
			return false
		for landmark: Variant in landmarks:
			if not landmark is Dictionary or landmark.get("kind") not in ["bridge", "cave_mouth", "ruin", "grove", "archer_tower", "resource_cache"]:
				return false
			if not _bounded_point(landmark.get("position"), bounds):
				return false
			# Position is the art's ground anchor; size need not extend down from
			# it. An explicit rect, when supplied, is a world-space footprint.
			if landmark.has("size"):
				var size: Variant = landmark["size"]
				if not size is Vector2 or not size.is_finite() or size.x <= 0.0 or size.y <= 0.0 or size.x > bounds.size.x or size.y > bounds.size.y:
					return false
			if landmark.has("rect"):
				var footprint: Variant = landmark["rect"]
				if not footprint is Rect2 and not footprint is Rect2i:
					return false
				var world_rect: Rect2 = Rect2(footprint)
				if not world_rect.position.is_finite() or not world_rect.size.is_finite() or world_rect.size.x <= 0.0 or world_rect.size.y <= 0.0 or not bounds.encloses(world_rect):
					return false
	for key: String in ["upper_waypoint", "underground_waypoint"]:
		if data.has(key) and not _bounded_point(data[key], bounds):
			return false
	if data.has("expedition") and not _valid_expedition(data["expedition"], bounds):
		return false
	return true


static func _valid_expedition(raw: Variant, bounds: Rect2) -> bool:
	if not raw is Dictionary:
		return false
	var expedition: Dictionary = raw
	if not expedition.get("id") is String or expedition["id"] != "forgotten_mine_v1":
		return false
	var rooms: Variant = expedition.get("rooms")
	if not rooms is Array or rooms.size() < 2 or rooms.size() > 3:
		return false
	var sector: Rect2i = Rect2i(117, 30, 23, 12)
	for raw_room: Variant in rooms:
		if not raw_room is Rect2i:
			return false
		var room: Rect2i = raw_room
		# Compare bounded sizes before positions/endpoints to avoid integer
		# overflow accepting a malformed, extremely large Rect2i footprint.
		if room.size.x <= 0 or room.size.y <= 0 or room.size.x > sector.size.x or room.size.y > sector.size.y:
			return false
		if room.position.x < sector.position.x or room.position.y < sector.position.y or room.position.x > sector.end.x - room.size.x or room.position.y > sector.end.y - room.size.y:
			return false
		if not bounds.encloses(Rect2(Vector2(room.position * TILE), Vector2(room.size * TILE))):
			return false
	var entrances: Variant = expedition.get("entrances")
	if not entrances is Array or entrances.size() != 2:
		return false
	for point: Variant in entrances:
		if not _bounded_point(point, bounds):
			return false
	var objectives: Variant = expedition.get("objectives")
	if not objectives is Array or objectives.size() != 2:
		return false
	var seen_ids: Dictionary = {}
	for raw_objective: Variant in objectives:
		if not raw_objective is Dictionary:
			return false
		var objective: Dictionary = raw_objective
		var id: Variant = objective.get("id")
		if not id is String or id not in ["ridge_survey", "mine_archive"] or seen_ids.has(id):
			return false
		var title: Variant = objective.get("title")
		if not title is String or title.strip_edges().is_empty() or title.length() > 100:
			return false
		var position: Variant = objective.get("position")
		if not _bounded_point(position, bounds):
			return false
		if id == "mine_archive":
			var inside_room: bool = false
			for room: Rect2i in rooms:
				if Rect2(Vector2(room.position * TILE), Vector2(room.size * TILE)).has_point(position):
					inside_room = true
					break
			if not inside_room:
				return false
		seen_ids[id] = true
	return seen_ids.size() == 2 and seen_ids.has("ridge_survey") and seen_ids.has("mine_archive")


static func _bounded_point(value: Variant, bounds: Rect2) -> bool:
	return value is Vector2 and value.is_finite() and bounds.has_point(value)
