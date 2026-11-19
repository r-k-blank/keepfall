extends SceneTree
## Exercise the real controller save path using isolated, disposable fixtures.

const MainScene = preload("res://game/main.tscn")
const WorldData = preload("res://game/core/world_state.gd")
const SAVE_PATH: String = "user://persistence-v3-test.json"
const BAD_PATH: String = "user://persistence-v3-test-invalid.json"
const STRUCTURE_CELLS: Array[Vector2i] = [Vector2i(10, 29), Vector2i(11, 29), Vector2i(10, 28), Vector2i(12, 28)]
const STRUCTURE_KINDS: Array[int] = [4, 5, 6, 7]
var game: Node2D
var checks: int = 0
var failures: Array[String] = []
var _saved: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_clean_fixtures()
	game = MainScene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.save_path = SAVE_PATH
	_test_roundtrip()
	_test_legacy()
	_test_enemy_count()
	_test_rejections()
	_clean_fixtures()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS persistence v3: %d checks; roles, ammunition, structures, enemy supplies/patrols/home, six enemies and legacy saves" % checks)
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		print("FAIL persistence v3: %d failures / %d checks" % [failures.size(), checks])
		quit(1)


func _test_roundtrip() -> void:
	game.start_world("PERSISTENCE-V3")
	game._change_role("builder")
	game._change_mode("build")
	for index: int in range(STRUCTURE_CELLS.size()):
		game.target_cell = STRUCTURE_CELLS[index]
		game.selected_piece = STRUCTURE_KINDS[index]
		game.has_target = true
		game._action_clock = 0.0
		game.primary_action()
		_check(game.world.get_cell(STRUCTURE_CELLS[index]) == STRUCTURE_KINDS[index], "Fixture builds each supported structure through controller commands")
		_check(game._damage_structure(STRUCTURE_CELLS[index], 1), "Fixture damages the structure before persistence")
	game.health = 73
	game.collected.assign([0, 2])
	game.water.set_valve(1, true)
	for tick: int in range(5):
		game.water.tick()
	game._platform_y = 420.0
	for index: int in range(game.enemies.size()):
		game.enemies[index]["wood"] = [7, 11, 5][index]
		game.enemies[index]["build_count"] = index
		game.enemies[index]["health"] = [4, 2, 3][index]
		# Different home and current position expose accidental default resets.
		game.enemies[index]["home"] = Vector2(game.enemies[index]["position"]) + Vector2(-8, 0)
	var expected_world: Dictionary = game.world.serialize()
	var expected_water: Dictionary = game.water.serialize()
	var expected_structures: Dictionary = game._structure_hp.duplicate(true)
	var expected_enemies: Array = _persistent_enemies()
	for index: int in range(3):
		var expected_role: String = ["builder", "sword", "archer"][index]
		var expected_arrows: int = [0, 7, 999][index]
		var expected_stamina: float = [0.0, 37.5, 100.0][index]
		game._change_role(expected_role)
		game.arrow_count = expected_arrows
		game.stamina = expected_stamina
		_check(game.save_game(), "Save writes the %s role to the dedicated fixture" % expected_role)
		_check(FileAccess.file_exists(SAVE_PATH) and not FileAccess.file_exists(SAVE_PATH + ".tmp"), "Successful save finalizes its temporary file")
		_saved = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		_check(_saved.get("role") == expected_role and int(_saved.get("arrows", -1)) == expected_arrows, "JSON contains the actual role and remaining ammunition")
		game.start_world("DISCARDED-LIVE-STATE")
		game._change_role("builder" if expected_role != "builder" else "sword")
		game.arrow_count = 42
		game.stamina = 51.0
		game.health = 22
		game._add_projectile(Vector2(136, 420), Vector2.RIGHT * 10, "player", 1)
		_check(game.load_game(), "The real controller loads the %s save" % expected_role)
		_check(game.role == expected_role, "Loaded character role matches the saved class")
		_check(game.arrow_count == expected_arrows, "Loading preserves finite ammunition including empty and maximum stocks")
		_check(is_equal_approx(game.stamina, expected_stamina), "Loading preserves stamina including zero and fractional values")
		_check(game.health == 73 and game.collected == [0, 2], "Player health and collected supplies survive the new format")
		_check(game.world.serialize() == expected_world, "Terrain, structures, player inventory and typed metadata survive the controller roundtrip")
		_check(game.water.serialize() == expected_water and is_equal_approx(game._platform_y, 420.0), "Hydraulics and physical platform height survive alongside role state")
		_check(game._structure_hp == expected_structures, "All four supported structures retain their exact damaged HP")
		_check(_persistent_enemies() == expected_enemies, "Each enemy retains class, health, position, spent private supplies, authored patrol bounds and home")
		_check(is_equal_approx(game.enemies[1]["patrol_left"], 1552.0) and is_equal_approx(game.enemies[1]["patrol_right"], 1584.0), "Reload keeps the tower archer inside its authored roof patrol")
		_check(game.arrows.is_empty(), "Loading clears transient in-flight projectiles while retaining ammunition stock")


func _test_legacy() -> void:
	var legacy: Dictionary = _saved.duplicate(true)
	for key: String in ["role", "arrows", "stamina", "structures"]:
		legacy.erase(key)
	legacy["world"]["metadata"]["version"] = WorldData._encode_data(1)
	for key: String in ["surface_heights", "crate_positions", "enemy_spawns", "landmarks", "upper_waypoint", "underground_waypoint"]:
		legacy["world"]["metadata"].erase(key)
	for enemy: Dictionary in legacy["enemies"]:
		for key: String in ["wood", "build_count", "patrol_left", "patrol_right", "home"]:
			enemy.erase(key)
	legacy["enemies"][0]["kind"] = "guard"
	legacy["enemies"][0]["health"] = 3
	_write(BAD_PATH, legacy)
	_check(game.load_game(BAD_PATH), "Legacy v1 save loads without the new player/structure/private-supply fields")
	_check(game.role == "builder" and game.arrow_count == 16 and is_equal_approx(game.stamina, 100.0), "Legacy player state gets the documented builder/ammo/stamina defaults")
	_check(game.enemies[0]["kind"] == "sword" and int(game.enemies[0]["health"]) == 3, "Legacy guard becomes the sword role while preserving its health")
	for enemy: Dictionary in game.enemies:
		_check(int(enemy["wood"]) == 18 and int(enemy["build_count"]) == 0, "Legacy enemies receive finite private construction supplies")
		var position: Vector2 = enemy["position"]
		_check(enemy["home"] == position and is_equal_approx(enemy["patrol_left"], position.x - 50.0) and is_equal_approx(enemy["patrol_right"], position.x + 50.0), "Old saves without home or patrol fields receive the original AI defaults")
	_check(game._structure_hp.is_empty(), "Legacy structures use full-health defaults without invented damage records")
	_check(game.load_game(SAVE_PATH), "Reload the v3 fixture before testing corrupt files")


func _test_enemy_count() -> void:
	var six: Dictionary = _saved.duplicate(true)
	for index: int in range(3):
		var extra: Dictionary = six["enemies"][index].duplicate(true)
		extra["x"] += 16.0
		extra["home"][0] += 16.0
		extra["patrol_left"] += 16.0
		extra["patrol_right"] += 16.0
		six["enemies"].append(extra)
	_write(BAD_PATH, six)
	_check(game.load_game(BAD_PATH) and game.enemies.size() == 6, "Loader accepts six supported enemies, matching the world metadata budget")
	var expected: Array = _persistent_enemies()
	_check(game.save_game(BAD_PATH) and game.load_game(BAD_PATH), "Six enemies survive an actual controller save/load cycle")
	_check(_persistent_enemies() == expected, "All six enemies retain independent supplies, patrol bounds and homes")
	var seven: Dictionary = six.duplicate(true)
	seven["enemies"].append(seven["enemies"][0].duplicate(true))
	_reject(seven, "Seven enemies exceed the supported save budget and are rejected atomically")
	_check(game.load_game(SAVE_PATH), "Return to the original three-enemy fixture after the budget regression")


func _test_rejections() -> void:
	# Verify rejection against a live state with transients too. These must not
	# be reset halfway through a rejected restore.
	game.velocity = Vector2(12, -5)
	game._add_projectile(Vector2(152, 420), Vector2.RIGHT * 20, "player", 1)
	for value: Variant in ["mage", "guard", "", 12, null]:
		_reject_field("role", value, "Unknown player role must be rejected atomically")
	for value: Variant in [-1, 1000, 2.5, "16", null, true]:
		_reject_field("arrows", value, "Invalid ammunition must be rejected atomically")
	for value: Variant in [-0.1, 100.1, "50", null, true]:
		_reject_field("stamina", value, "Invalid stamina must be rejected atomically")
	for value: Variant in [null, "broken", [1], [[10, 29]], [[10, 29, 0]], [[10, 29, -1]], [[10, 29, 5]], [[10.5, 29, 2]], [[10, 29, 2.5]], [[144, 29, 2]], [[10, 27, 1]], [[10, 29, "3"]]]:
		_reject_field("structures", value, "Malformed or impossible structure HP must be rejected atomically")
	for key: String in ["wood", "build_count"]:
		var over_budget: int = 19 if key == "wood" else 3
		for value: Variant in [-1, over_budget, 1.5, "7", null, true]:
			var malformed: Dictionary = _saved.duplicate(true)
			malformed["enemies"][2][key] = value
			_reject(malformed, "Invalid private enemy supply must not change player or world state: " + key)
	var malformed: Dictionary = _saved.duplicate(true)
	malformed["enemies"][0]["kind"] = "mage"
	_reject(malformed, "Enemy role outside the three classes and legacy guard is rejected")
	for key: String in ["patrol_left", "patrol_right"]:
		for value: Variant in [-1, game.world.width * 16 + 1, true, null, "1400"]:
			malformed = _saved.duplicate(true)
			malformed["enemies"][1][key] = value
			_reject(malformed, "Invalid patrol boundary must be rejected atomically: " + key)
		for literal: String in ["NaN", "1e9999", "-1e9999"]:
			malformed = _saved.duplicate(true)
			malformed["enemies"][1][key] = "NONFINITE_NUMBER"
			_reject_json(JSON.stringify(malformed).replace('"NONFINITE_NUMBER"', literal), "NaN or non-finite patrol JSON cannot change the live game", true)
	malformed = _saved.duplicate(true)
	malformed["enemies"][1]["patrol_left"] = 1600.0
	malformed["enemies"][1]["patrol_right"] = 1552.0
	_reject(malformed, "Inverted tower patrol limits must be rejected atomically")
	for home: Variant in [null, "broken", [], [1], [0, 0, 0], [-1, 128], [128, game.world.height * 16], [game.world.width * 16, 128], [true, 128], ["128", 128]]:
		malformed = _saved.duplicate(true)
		malformed["enemies"][1]["home"] = home
		_reject(malformed, "Malformed or out-of-world enemy home must be rejected atomically")
	for literal: String in ["NaN", "1e9999", "-1e9999"]:
		malformed = _saved.duplicate(true)
		malformed["enemies"][1]["home"] = ["NONFINITE_NUMBER", 368.0]
		_reject_json(JSON.stringify(malformed).replace('"NONFINITE_NUMBER"', literal), "NaN or non-finite enemy home JSON cannot change the live game", true)


func _reject_field(key: String, value: Variant, label: String) -> void:
	var malformed: Dictionary = _saved.duplicate(true)
	malformed[key] = value
	_reject(malformed, label)


func _reject(malformed: Dictionary, label: String) -> void:
	_reject_json(JSON.stringify(malformed), label)


func _reject_json(payload: String, label: String, expected_parser_diagnostic: bool = false) -> void:
	var before: Dictionary = _live_snapshot()
	_write_text(BAD_PATH, payload)
	# Literal NaN and overflowing exponents intentionally exercise the parser's
	# diagnostics. Quiet only those expected diagnostics, then restore logging
	# before evaluating assertions so a real failure stays visible.
	var previous_error_printing: bool = Engine.print_error_messages
	if expected_parser_diagnostic:
		Engine.print_error_messages = false
	var loaded: bool = game.load_game(BAD_PATH)
	Engine.print_error_messages = previous_error_printing
	_check(not loaded, label)
	_check(_live_snapshot() == before, "A rejected save keeps world, water, actors, structures, projectiles and player state untouched")


func _live_snapshot() -> Dictionary:
	return {"world": game.world.serialize(), "water": game.water.serialize(), "player": game.player,
		"velocity": game.velocity, "health": game.health, "quest": game.quest.duplicate(true),
		"collected": game.collected.duplicate(), "enemies": game.enemies.duplicate(true),
		"projectiles": game.arrows.duplicate(true), "role": game.role, "ammo": game.arrow_count,
		"stamina": game.stamina, "structures": game._structure_hp.duplicate(true),
		"platform_y": game._platform_y, "mode": game.mode}


func _persistent_enemies() -> Array:
	var result: Array = []
	for enemy: Dictionary in game.enemies:
		result.append({"position": enemy["position"], "kind": enemy["kind"], "health": enemy["health"],
			"wood": int(enemy["wood"]), "build_count": int(enemy["build_count"]),
			"patrol_left": float(enemy["patrol_left"]), "patrol_right": float(enemy["patrol_right"]), "home": enemy["home"]})
	return result


func _write(path: String, data: Dictionary) -> void:
	_write_text(path, JSON.stringify(data))


func _write_text(path: String, payload: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_check(false, "Dedicated corrupt fixture must be writable")
		return
	file.store_string(payload)
	file.close()


func _clean_fixtures() -> void:
	for path: String in [SAVE_PATH, BAD_PATH, SAVE_PATH + ".tmp", BAD_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
