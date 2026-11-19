extends SceneTree
## Run with: godot --headless --path . --script game/tests/test_world.gd

const WorldData = preload("res://game/core/world_state.gd")
const Generator = preload("res://game/core/world_generator.gd")
var failures: Array[String] = []
var checks: int = 0


func _initialize() -> void:
	# Recheck edit/save behavior without repeating the expensive ballistic
	# regression when only persistence code has changed: -- --quick.
	var quick: bool = "--quick" in OS.get_cmdline_user_args()
	if not quick:
		_test_seeds()
	_test_placement()
	_test_removal()
	_test_save()
	if failures.is_empty():
		print("PASS world: %d checks; %s" % [checks, "edit/save regression" if quick else "128 generated seeds validated"])
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		print("FAIL world: %d failures / %d checks" % [failures.size(), checks])
		quit(1)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _test_seeds() -> void:
	var first: WorldData = Generator.generate("MOARA-42")
	var repeated: WorldData = Generator.generate("MOARA-42")
	var different: WorldData = Generator.generate("MOARA-43")
	_check(first.cells == repeated.cells, "Same seed must reproduce terrain")
	_check(first.metadata == repeated.metadata, "Same seed must reproduce mission and scenery")
	_check(first.cells != different.cells, "Different seeds must vary terrain")
	_check(first.metadata["decorations"] != different.metadata["decorations"], "Different seeds must vary scenery")
	_check(Generator.stable_hash("hello") == 0x4f9f2cab, "FNV hash must match stable reference")
	_check(Generator.generate("  ").metadata["seed"] == "PIATRA-001", "Blank seeds use documented default")
	for index: int in range(128):
		var generated: WorldData = Generator.generate("regression-%d" % index)
		var validation: Dictionary = Generator.validate(generated)
		_check(validation["valid"], "Critical route broken for regression-%d: %s" % [index, validation["errors"]])
		_check(generated.metadata["version"] == Generator.VERSION, "Generator version missing")
		for basin: Dictionary in generated.metadata["basins"]:
			var rect: Rect2 = basin["rect"]
			var first_cell: Vector2i = Vector2i(rect.position / WorldData.TILE)
			_check(generated.get_cell(first_cell) == WorldData.Cell.AIR, "Basin interior must be empty")
			_check(generated.get_cell(first_cell + Vector2i.LEFT) == WorldData.Cell.BEDROCK, "Basin wall must be immutable")
		if (index + 1) % 32 == 0:
			print("World route validation: %d / 128 seeds" % (index + 1))


func _test_placement() -> void:
	var world: WorldData = Generator.generate("placement")
	var player: Rect2 = Rect2(119, 448, 18, 32)
	var target: Vector2i = Vector2i(11, 29)
	var before: Dictionary = world.inventory.duplicate()
	var preview: Dictionary = world.placement(target, WorldData.Cell.WOOD, player)
	_check(preview["valid"], "Supported reachable tile should preview successfully")
	_check(world.inventory == before and world.get_cell(target) == WorldData.Cell.AIR, "Preview must not mutate the world")
	var placed: Dictionary = world.placement(target, WorldData.Cell.WOOD, player, true)
	_check(placed["valid"] and world.get_cell(target) == WorldData.Cell.WOOD, "Commit must place the piece")
	_check(world.inventory["wood"] == before["wood"] - 4, "Commit must deduct exact wood cost")
	var after: Dictionary = world.inventory.duplicate()
	_check(not world.placement(target, WorldData.Cell.WOOD, player, true)["valid"], "Occupied tile must reject duplicate placement")
	_check(world.inventory == after, "Rejected placement must not consume material")
	_check(not world.placement(Vector2i(8, 29), WorldData.Cell.WOOD, player)["valid"], "Cannot build inside the player")
	_check(not world.placement(Vector2i(22, 29), WorldData.Cell.WOOD, player)["valid"], "Cannot build out of reach")
	_check(not world.placement(Vector2i(11, 25), WorldData.Cell.WOOD, player)["valid"], "Cannot build without support")
	var valve_player: Rect2 = Rect2(775, 448, 18, 32)
	_check(not world.placement(Vector2i(48, 29), WorldData.Cell.LADDER, valve_player)["valid"], "Equipment footprint must reject building")
	_check(world.is_reserved(Vector2i(51, 29)), "Second valve footprint must also be protected")
	var lift_player: Rect2 = Rect2(1071, 448, 18, 32)
	var lift_cell: Vector2i = Vector2i(71, 29)
	var lift_inventory: Dictionary = world.inventory.duplicate()
	var lift_preview: Dictionary = world.placement(lift_cell, WorldData.Cell.WOOD, lift_player)
	_check(not lift_preview["valid"] and lift_preview["reason"] == "Loc rezervat mecanismului", "Lift base must be protected before the platform moves")
	_check(not world.placement(lift_cell, WorldData.Cell.WOOD, lift_player, true)["valid"], "Commit must reject building inside lift travel corridor")
	_check(world.inventory == lift_inventory, "Rejected lift placement must not consume resources")
	_check(world.is_reserved(Vector2i(70, 22)) and world.is_reserved(Vector2i(72, 29)), "Entire lift travel corridor must be protected")
	_check(not world.is_reserved(Vector2i(69, 24)) and not world.is_reserved(Vector2i(73, 24)), "Lift protection must leave neighboring construction cells available")
	var basin_player: Rect2 = Rect2(710, 496, 18, 32)
	_check(not world.placement(Vector2i(44, 32), WorldData.Cell.WOOD, basin_player)["valid"], "Basin interior must reject building")
	world.inventory["wood"] = 0
	_check(not world.placement(Vector2i(11, 28), WorldData.Cell.WOOD, player, true)["valid"], "Insufficient resources must reject placement")
	_check(world.get_cell(Vector2i(11, 28)) == WorldData.Cell.AIR, "Resource rejection must leave terrain unchanged")


func _test_removal() -> void:
	var world: WorldData = Generator.generate("removal")
	var player: Rect2 = Rect2(127, 448, 18, 32)
	var target: Vector2i = Vector2i(10, 29)
	world.set_cell(target, WorldData.Cell.WOOD)
	var wood_before: int = world.inventory["wood"]
	_check(world.remove_cell(target, player)["valid"], "Reachable wood must be removable")
	_check(world.inventory["wood"] == wood_before + 2, "Demolition must refund only defined material")
	_check(not world.remove_cell(target, player)["valid"], "Removing the same cell twice must fail")
	_check(world.inventory["wood"] == wood_before + 2, "Duplicate demolition must not create resources")
	_check(not world.remove_cell(Vector2i(0, 30), Rect2(8, 460, 18, 32))["valid"], "Bedrock cannot be mined")
	_check(not world.remove_cell(Vector2i(48, 29), Rect2(775, 448, 18, 32))["valid"], "Protected equipment cannot be mined")
	_check(not world.remove_cell(Vector2i(30, 30), player)["valid"], "Mining range must be validated")


func _test_save() -> void:
	var world: WorldData = Generator.generate("save-șță-42")
	var player: Rect2 = Rect2(119, 448, 18, 32)
	world.placement(Vector2i(11, 29), WorldData.Cell.LADDER, player, true)
	var encoded: String = JSON.stringify(world.serialize())
	var decoded: Variant = JSON.parse_string(encoded)
	_check(decoded is Dictionary, "Save must be JSON serializable")
	var restored: WorldData = WorldData.new()
	_check(restored.restore(decoded), "A valid JSON save must load")
	_check(restored.cells == world.cells, "Load must preserve terrain modifications")
	_check(restored.inventory == world.inventory, "Load must preserve inventory")
	_check(restored.metadata == world.metadata, "Load must preserve typed metadata")
	_check(restored.is_reserved(Vector2i(71, 24)), "Save/load must preserve lift trajectory protection")
	var snapshot: String = JSON.stringify(restored.serialize())
	var malformed: Dictionary = decoded.duplicate(true)
	malformed["cells"].pop_back()
	_check(not restored.restore(malformed), "Truncated cells must be rejected")
	_check(JSON.stringify(restored.serialize()) == snapshot, "Rejected load must leave live state untouched")
	malformed = decoded.duplicate(true)
	malformed["inventory"]["wood"] = -4
	_check(not restored.restore(malformed), "Negative inventory must be rejected")
	malformed = decoded.duplicate(true)
	malformed["format_version"] = 999
	_check(not restored.restore(malformed), "Unknown save format must be rejected")
	malformed = decoded.duplicate(true)
	malformed["metadata"]["version"] = 999
	_check(not restored.restore(malformed), "Unknown generator version must be rejected")
	malformed = decoded.duplicate(true)
	malformed["cells"][0] = 77
	_check(not restored.restore(malformed), "Unknown tile kind must be rejected")
	for key: String in ["platform_rect", "platform_top_y"]:
		malformed = decoded.duplicate(true)
		malformed["metadata"].erase(key)
		_check(not restored.restore(malformed), "Missing moving platform metadata must be rejected: " + key)
	malformed = decoded.duplicate(true)
	malformed["metadata"]["platform_top_y"] = -9999
	_check(not restored.restore(malformed), "Moving platform cannot leave the world")
	malformed = decoded.duplicate(true)
	malformed["metadata"]["basins"].pop_back()
	_check(not restored.restore(malformed), "Renderer requires three hydraulic basin entries")
	malformed = decoded.duplicate(true)
	malformed["metadata"]["basins"].reverse()
	_check(not restored.restore(malformed), "Hydraulic basin order must match the generator version")
	malformed = decoded.duplicate(true)
	malformed["metadata"]["decorations"] = [{"kind": "grass", "position": "broken"}]
	_check(not restored.restore(malformed), "Scenery positions must preserve vector types")
	malformed = decoded.duplicate(true)
	malformed["metadata"]["decorations"] = [7]
	_check(not restored.restore(malformed), "Scenery entries must be dictionaries")
	malformed = decoded.duplicate(true)
	malformed["metadata"]["gate_cell"]["x"] = 74.5
	_check(not restored.restore(malformed), "Cell coordinates must not silently truncate fractional values")
	malformed = decoded.duplicate(true)
	malformed["metadata"]["protected_rects"][0]["w"] = -1
	_check(not restored.restore(malformed), "Protected footprints must have positive dimensions")
	_check(JSON.stringify(restored.serialize()) == snapshot, "All rejected loads must be atomic")
