extends SceneTree
## Independent acceptance contract for seeded mine rooms and exploration points.
## Run with Godot --headless --path . --script res://game/tests/test_expedition_v7.gd.
## The old generator must fail with a clear assertion, never a missing-key error.

const WorldData = preload("res://game/core/world_state.gd")
const Generator = preload("res://game/core/world_generator.gd")
const SEED_COUNT: int = 12
const MINE_CELLS: Rect2i = Rect2i(117, 30, 23, 12)
var failures: Array[String] = []
var checks: int = 0


func _initialize() -> void:
	var first: WorldData = Generator.generate("expedition-v7-0")
	_check(Generator.VERSION == 4, "The changed generation algorithm has version 4")
	if not first.metadata.get("expedition") is Dictionary:
		_check(false, "Generated worlds must contain the expedition Dictionary (forgotten_mine_v1)")
		_finish()
		return
	if not _check_shape(first):
		_finish()
		return
	_test_seeded_layouts(first)
	_test_validation_includes_objectives(first)
	_test_roundtrip_and_legacy(first)
	_test_atomic_rejections(first)
	_finish()


func _test_seeded_layouts(first: WorldData) -> void:
	var layouts: Dictionary = {}
	for seed_index: int in range(SEED_COUNT):
		var seed_text: String = "expedition-v7-%d" % seed_index
		var world: WorldData = first if seed_index == 0 else Generator.generate(seed_text)
		var repeated: WorldData = Generator.generate(seed_text)
		_check(world.cells == repeated.cells, "Same seed reproduces all terrain cells: " + seed_text)
		_check(world.metadata == repeated.metadata, "Same seed reproduces typed expedition and scenery metadata: " + seed_text)
		if not _check_shape(world):
			continue
		var expedition: Dictionary = world.metadata["expedition"]
		layouts[JSON.stringify(WorldData._encode_data(expedition["rooms"]))] = true
		_check_hydraulic_and_existing_routes(world)
		_check_reachability(world, seed_text)
		print("Expedition route validation: %d / %d seeds" % [seed_index + 1, SEED_COUNT])
	_check(layouts.size() >= 4, "Twelve seeds produce at least four actual room layouts, not just different decoration")


func _check_shape(world: WorldData) -> bool:
	var bounds: Rect2 = Rect2(0, 0, world.width * WorldData.TILE, world.height * WorldData.TILE)
	var raw: Variant = world.metadata.get("expedition")
	if not _check(raw is Dictionary, "Every seed provides an expedition Dictionary"):
		return false
	var expedition: Dictionary = raw
	var valid: bool = _check(expedition.get("id") == "forgotten_mine_v1", "Expedition has the stable forgotten_mine_v1 identifier")
	var rooms: Variant = expedition.get("rooms")
	if not _check(rooms is Array, "Mine rooms are an Array of Rect2i values"):
		return false
	valid = _check(rooms.size() >= 2 and rooms.size() <= 3, "Mine contains two or three rooms") and valid
	for room: Variant in rooms:
		if not _check(room is Rect2i, "Each mine room retains integer cell geometry"):
			valid = false
			continue
		valid = _check(room.size.x > 0 and room.size.y > 0 and MINE_CELLS.encloses(room), "Every room fits columns 117..139 and rows 30..41") and valid
	var entrances: Variant = expedition.get("entrances")
	if not _check(entrances is Array, "Mine entrances are an Array"):
		return false
	valid = _check(entrances.size() == 2, "Mine has exactly two entrance anchors") and valid
	for point: Variant in entrances:
		if not _check(_bounded_point(point, bounds), "Entrance anchors are finite bounded Vector2 positions"):
			valid = false
			continue
		valid = _check(Generator._standing_clear(world, point), "Each entrance has a clear 18x32 body and a real supporting floor") and valid
	var objectives: Variant = expedition.get("objectives")
	if not _check(objectives is Array, "Exploration objectives are an Array"):
		return false
	valid = _check(objectives.size() == 2, "Expedition has exactly two exploration objectives") and valid
	var seen_ids: Dictionary = {}
	for raw_objective: Variant in objectives:
		if not _check(raw_objective is Dictionary, "Each exploration objective is a Dictionary"):
			valid = false
			continue
		var objective: Dictionary = raw_objective
		var id: Variant = objective.get("id")
		if not _check(id is String and id in ["ridge_survey", "mine_archive"] and not seen_ids.has(id), "Objective IDs are supported and unique"):
			valid = false
		else:
			seen_ids[id] = true
		var title: Variant = objective.get("title")
		valid = _check(title is String and not title.strip_edges().is_empty() and title.length() <= 100, "Each objective has a nonempty title of at most 100 characters") and valid
		var point: Variant = objective.get("position")
		if not _check(_bounded_point(point, bounds), "Objective anchors are finite bounded Vector2 positions"):
			valid = false
			continue
		valid = _check(Generator._standing_clear(world, point), "Every objective has a clear body on a supporting floor") and valid
		if id == "mine_archive":
			var inside_room: bool = false
			for room: Variant in rooms:
				if room is Rect2i and Rect2(Vector2(room.position * WorldData.TILE), Vector2(room.size * WorldData.TILE)).has_point(point):
					inside_room = true
			valid = _check(inside_room, "The archive is physically inside a generated mine room") and valid
	valid = _check(seen_ids.size() == 2 and seen_ids.has("ridge_survey") and seen_ids.has("mine_archive"), "Both ridge_survey and mine_archive are present") and valid
	return valid


func _check_hydraulic_and_existing_routes(world: WorldData) -> void:
	_check(world.width == 144 and world.height == 48, "Map remains within the existing mobile world budget")
	_check(world.metadata["spawn"] == Vector2(136, 464) and world.metadata["goal"] == Vector2(1768, 464), "Existing spawn and capture anchors remain intact")
	_check(world.metadata["gate_cell"] == Vector2i(74, 27) and world.metadata["valve_position"] == Vector2(776, 464), "Gate and valve keep their hydraulic anchors")
	for x: int in range(43, 86):
		_check(world.get_cell(Vector2i(x, 30)) == WorldData.Cell.DIRT, "Hydraulic foundation is preserved")
		for y: int in range(26, 30):
			_check(world.get_cell(Vector2i(x, y)) == WorldData.Cell.AIR, "Hydraulic passage retains the existing body clearance")
	for basin: Dictionary in world.metadata["basins"]:
		var basin_rect: Rect2 = basin["rect"]
		var first_cell: Vector2i = Vector2i(basin_rect.position / WorldData.TILE)
		_check(world.get_cell(first_cell) == WorldData.Cell.AIR, "Hydraulic basin interiors remain open")
		_check(world.get_cell(first_cell + Vector2i.LEFT) == WorldData.Cell.BEDROCK, "Hydraulic basin walls remain immutable")
	_check(world.get_cell(Vector2i(29, 34)) == WorldData.Cell.AIR and world.get_cell(Vector2i(29, 35)) == WorldData.Cell.STONE, "Existing cave cache and ore floor remain intact")
	_check(world.get_cell(Vector2i(100, 26)) == WorldData.Cell.LADDER and world.get_cell(Vector2i(113, 27)) == WorldData.Cell.LADDER, "Both original fort ladders remain intact")
	_check(world.get_cell(Vector2i(95, 29)) == WorldData.Cell.STONE and world.get_cell(Vector2i(107, 30)) == WorldData.Cell.STONE, "Original fort foundations remain intact")
	_check(world.metadata["crate_positions"].size() == 3 and world.metadata["enemy_spawns"].size() == 3, "Exploration does not silently change existing collectible or enemy budgets")


func _check_reachability(world: WorldData, seed_text: String) -> void:
	var expedition: Dictionary = world.metadata["expedition"]
	# The graph integrates the existing real body, jump arc and ladder rules.
	# Reuse its lazily computed edges for the outbound and return searches.
	var graph: Dictionary = Generator._traversal_graph(world)
	var reached: Dictionary = Generator._reachable_nodes(world, graph, world.metadata["spawn"])
	var archive: Vector2 = Vector2.ZERO
	for objective: Dictionary in expedition["objectives"]:
		var point: Vector2 = objective["position"]
		_check(Generator._point_reachable(graph, reached, point), "Objective is physically reachable from spawn for %s: %s" % [seed_text, objective["id"]])
		if objective["id"] == "mine_archive":
			archive = point
	for point: Vector2 in expedition["entrances"]:
		_check(Generator._point_reachable(graph, reached, point), "Both mine entrance anchors are reachable from spawn: " + seed_text)
	var return_reached: Dictionary = Generator._reachable_nodes(world, graph, archive)
	var has_exit: bool = false
	for point: Vector2 in expedition["entrances"]:
		if Generator._point_reachable(graph, return_reached, point):
			has_exit = true
	_check(has_exit, "Archive has a physically traversable return route to an entrance: " + seed_text)


func _test_validation_includes_objectives(world: WorldData) -> void:
	var validation: Dictionary = Generator.validate(world)
	_check(bool(validation.get("valid", false)), "Generator.validate accepts a complete reachable expedition: %s" % str(validation.get("errors", [])))
	var objectives: Array = world.metadata["expedition"]["objectives"]
	var previous: Vector2 = objectives[1]["position"]
	# This bounded location has no supporting floor or graph node. The original
	# mission still works, so rejecting it requires validating the expedition.
	objectives[1]["position"] = Vector2(16, 16)
	validation = Generator.validate(world)
	_check(not bool(validation.get("valid", true)), "Generator.validate rejects an unreachable exploration objective even when the original route is intact")
	objectives[1]["position"] = previous


func _test_roundtrip_and_legacy(world: WorldData) -> void:
	var serialized: Dictionary = JSON.parse_string(JSON.stringify(world.serialize()))
	var restored: WorldData = WorldData.new()
	_check(restored.restore(serialized), "Generated expedition survives a real JSON save/restore")
	_check(restored.cells == world.cells and restored.metadata == world.metadata, "JSON roundtrip preserves exact terrain and all typed expedition metadata")
	if restored.metadata.get("expedition") is Dictionary:
		_check(restored.metadata["expedition"]["rooms"][0] is Rect2i, "Room geometry remains Rect2i after JSON")
		_check(restored.metadata["expedition"]["objectives"][0]["position"] is Vector2, "Objective positions remain Vector2 after JSON")
	var legacy: Dictionary = world.serialize()
	legacy["metadata"]["version"] = WorldData._encode_data(3)
	legacy["metadata"].erase("expedition")
	_check(restored.restore(JSON.parse_string(JSON.stringify(legacy))), "Legacy v3 worlds remain loadable without expedition metadata")
	_check(not restored.metadata.has("expedition") and restored.metadata.get("version") == 3, "Loading a legacy world does not invent mine objectives or regenerate its terrain")
	_check(restored.cells == world.cells, "Legacy loading preserves its saved terrain exactly")


func _test_atomic_rejections(world: WorldData) -> void:
	var live: WorldData = WorldData.new()
	if not _check(live.restore(JSON.parse_string(JSON.stringify(world.serialize()))), "A valid baseline can be restored before corrupt-save tests"):
		return
	var expected: String = JSON.stringify(live.serialize())
	var valid: Dictionary = world.metadata["expedition"]
	for raw: Variant in [null, "broken", [], {}, {"id": "unknown_mine", "rooms": valid["rooms"], "entrances": valid["entrances"], "objectives": valid["objectives"]}]:
		_reject(world, live, expected, raw, "Invalid expedition shape or ID is rejected")
	for rooms: Variant in [null, "broken", [], [Rect2i(117, 31, 4, 4)], [Rect2i(117, 31, 4, 4), Rect2i(121, 31, 4, 4), Rect2i(125, 31, 4, 4), Rect2i(129, 31, 4, 4)], [Rect2(117, 31, 4, 4), valid["rooms"][0]], [Rect2i(116, 31, 4, 4), valid["rooms"][0]], [Rect2i(138, 31, 4, 4), valid["rooms"][0]], [Rect2i(118, 29, 4, 4), valid["rooms"][0]], [Rect2i(118, 40, 4, 4), valid["rooms"][0]], [Rect2i(118, 31, 0, 4), valid["rooms"][0]]]:
		var malformed: Dictionary = valid.duplicate(true)
		malformed["rooms"] = rooms
		_reject(world, live, expected, malformed, "Invalid room counts, types or mine-sector bounds are rejected")
	for entrances: Variant in [null, [], [valid["entrances"][0]], [valid["entrances"][0], valid["entrances"][1], valid["entrances"][0]], [Vector2i(1904, 464), valid["entrances"][0]], [Vector2(INF, 464), valid["entrances"][0]], [Vector2(-1, 464), valid["entrances"][0]]]:
		var malformed: Dictionary = valid.duplicate(true)
		malformed["entrances"] = entrances
		_reject(world, live, expected, malformed, "Invalid entrance counts or coordinates are rejected")
	for objectives: Variant in [null, "broken", [], [valid["objectives"][0]], [valid["objectives"][0], valid["objectives"][0]], [17, valid["objectives"][1]]]:
		var malformed: Dictionary = valid.duplicate(true)
		malformed["objectives"] = objectives
		_reject(world, live, expected, malformed, "Missing, duplicate or malformed objectives are rejected")
	for field: String in ["id", "title", "position"]:
		var malformed: Dictionary = valid.duplicate(true)
		malformed["objectives"][0].erase(field)
		_reject(world, live, expected, malformed, "Required objective field is validated: " + field)
	for id: Variant in ["unknown", "", null, 7]:
		var malformed: Dictionary = valid.duplicate(true)
		malformed["objectives"][0]["id"] = id
		_reject(world, live, expected, malformed, "Unknown objective IDs are rejected")
	for title: Variant in ["", "  ", "x".repeat(101), null, 4]:
		var malformed: Dictionary = valid.duplicate(true)
		malformed["objectives"][0]["title"] = title
		_reject(world, live, expected, malformed, "Invalid objective titles are rejected")
	for point: Variant in [null, "broken", Vector2i(440, 416), Vector2(-1, 464), Vector2(world.width * 16, 464), Vector2(440, world.height * 16), Vector2(INF, 464), Vector2(NAN, 464)]:
		var malformed: Dictionary = valid.duplicate(true)
		malformed["objectives"][0]["position"] = point
		_reject(world, live, expected, malformed, "Invalid, nonfinite or out-of-world objective positions are rejected")
	var misplaced_archive: Dictionary = valid.duplicate(true)
	for objective: Dictionary in misplaced_archive["objectives"]:
		if objective["id"] == "mine_archive":
			objective["position"] = world.metadata["spawn"]
	_reject(world, live, expected, misplaced_archive, "A bounded archive anchor outside every mine room is rejected")


func _reject(world: WorldData, live: WorldData, expected: String, expedition: Variant, label: String) -> void:
	var malformed: Dictionary = world.serialize()
	malformed["metadata"]["expedition"] = WorldData._encode_data(expedition)
	_check(not live.restore(malformed), label)
	_check(JSON.stringify(live.serialize()) == expected, "Rejected expedition keeps live terrain, inventory and metadata untouched")


func _bounded_point(point: Variant, bounds: Rect2) -> bool:
	return point is Vector2 and point.is_finite() and bounds.has_point(point)


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures.append(label)
	return condition


func _finish() -> void:
	if failures.is_empty():
		print("PASS expedition v7: %d checks; %d seeded layouts, physical routes, typed metadata and atomic saves" % [checks, SEED_COUNT])
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		print("FAIL expedition v7: %d failures / %d checks" % [failures.size(), checks])
		quit(1)
