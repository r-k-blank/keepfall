extends SceneTree
## Actual scene/controller integration, using only dedicated test save files.
## Godot --headless --path . --script game/tests/test_integration.gd

const MainScene = preload("res://game/main.tscn")
const TEST_SAVE: String = "user://integration-test.json"
const BAD_SAVE: String = "user://integration-test-corrupt.json"

var checks: int = 0
var failures: int = 0
var game: Node2D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = MainScene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.save_path = TEST_SAVE
	game.start_world("INTEGRATION-MOARA-2026")
	_check(game.world != null and game.water != null and not game.hud.menu_visible, "Main scene must start a seeded world and show game controls")
	_test_controller_building()
	_test_valves_and_gate_collision()
	_test_alternative_platform_route()
	_test_save_restore_and_rejection()
	await _test_touch_ownership()
	_test_goal_completion()
	for path: String in [TEST_SAVE, TEST_SAVE + ".tmp", BAD_SAVE, BAD_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.queue_free()
	await process_frame
	print("Integration: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _fresh() -> void:
	game.start_world("INTEGRATION-MOARA-2026")
	game._action_clock = 0.0


func _select(cell: Vector2i, action_mode: String) -> void:
	game._change_mode(action_mode)
	game.target_cell = cell
	game.has_target = true
	game._action_clock = 0.0


func _test_controller_building() -> void:
	_fresh()
	var cell: Vector2i = Vector2i(10, 29)
	var wood_before: int = int(game.world.inventory["wood"])
	_select(cell, "build")
	game.selected_piece = 4
	game.primary_action()
	_check(game.world.get_cell(cell) == 4, "Controller primary action must place the selected piece")
	_check(int(game.world.inventory["wood"]) == wood_before - 4, "Controller build must consume the documented wood cost exactly once")
	_check(bool(game.quest["build"]), "Successful construction must record the optional building task")
	var after_build: Dictionary = game.world.serialize()
	game._action_clock = 0.0
	game.primary_action()
	_check(game.world.serialize() == after_build, "Repeating placement into an occupied cell must not alter world or inventory")
	_select(Vector2i(8, 29), "build")
	game.primary_action()
	_check(game.world.serialize() == after_build, "Placing inside the player must not consume resources or change terrain")
	_select(Vector2i(100, 29), "build")
	game.primary_action()
	_check(game.world.serialize() == after_build, "Out-of-reach controller placement must be rejected without changes")
	_select(cell, "dig")
	game.primary_action()
	_check(game.world.get_cell(cell) == 0 and int(game.world.inventory["wood"]) == wood_before - 2, "Digging the placed block must remove it and grant only the defined partial refund")
	var after_dig: Dictionary = game.world.serialize()
	game._action_clock = 0.0
	game.primary_action()
	_check(game.world.serialize() == after_dig, "Repeated digging in empty space must not farm resources")
	_fresh()
	_select(Vector2i(10, 30), "dig")
	game.primary_action()
	_check(not bool(game.quest["build"]), "A dig-only action must not complete the construction task")


func _test_valves_and_gate_collision() -> void:
	_fresh()
	game._interact_valve(0)
	_check(not bool(game.water.valves[0]["open"]), "A far-away player cannot operate the wheel valve")
	game.player = game._valve_positions()[0]
	game.interact()
	_check(bool(game.water.valves[0]["open"]) and bool(game.quest["valve"]), "Nearby contextual interaction must operate the nearest valve")
	game._interact_valve(0)
	_check(not bool(game.water.valves[0]["open"]), "The same valve must be reversible")
	var gate: Rect2 = game._gate_rect()
	var position_before: Vector2 = Vector2(gate.position.x - 28.0, 464.0)
	var moved: Dictionary = {}
	var body_position: Vector2 = position_before
	for step: int in range(45):
		moved = game._move_body(body_position, Vector2(112.0, 0.0), 1.0 / 30.0)
		body_position = moved["position"]
	_check(body_position.x + 9.0 <= gate.position.x + 0.1, "Actual movement must stop at the closed gate")
	game.water.set_valve(0, true)
	for step: int in range(20):
		game.water.tick()
	game.water.set_valve(0, false)
	for step: int in range(45):
		moved = game._move_body(body_position, Vector2(112.0, 0.0), 1.0 / 30.0)
		body_position = moved["position"]
	_check(game.water.gate_open and body_position.x > gate.end.x + 40.0, "Wheel latch must remove gate collision so the actual body can cross")
	for step: int in range(30):
		game.water.tick()
	_check(game.water.gate_open, "Controller route remains open after valve closure and later hydraulic ticks")


func _test_alternative_platform_route() -> void:
	_fresh()
	game.enemies.clear()
	var platform: Rect2 = game._platform_rect()
	game.player = Vector2(platform.get_center().x, platform.position.y - 16.0)
	game.velocity = Vector2.ZERO
	game.grounded = true
	game.water.set_valve(1, true)
	# Run the real elapsed physics time: water advances at 5 Hz while the
	# platform and its passenger now move continuously at the physics rate.
	for step: int in range(360):
		game._physics_process(1.0 / 60.0)
	var raised: Rect2 = game._platform_rect()
	_check(raised.position.y < platform.position.y - 90.0, "The float branch must raise the actual collision platform")
	_check(absf(game.player.y + 16.0 - raised.position.y) < 2.0, "A player standing on the platform must be carried upward")
	_check(not game.water.gate_open and bool(game.quest["water"]), "The alternative branch must satisfy the water task while leaving the main gate closed")
	var body_position: Vector2 = game.player
	var body_velocity: Vector2 = Vector2(112.0, -220.0)
	for step: int in range(36):
		body_velocity.y = minf(body_velocity.y + 650.0 / 30.0, 400.0)
		var moved: Dictionary = game._move_body(body_position, body_velocity, 1.0 / 30.0)
		body_position = moved["position"]
		body_velocity = moved["velocity"]
	_check(body_position.x > game._gate_rect().end.x + 30.0, "Jumping from the raised platform must clear the closed gate through the alternative route")
	_check(not game._blocked(game._body_rect(body_position), false, body_position.y + 16.0), "The alternative route must finish without embedding the body in solid terrain")


func _snapshot() -> Dictionary:
	return {
		"world": game.world.serialize(), "water": game.water.serialize(),
		"player": game.player, "health": game.health,
		"quest": game.quest.duplicate(true), "collected": game.collected.duplicate(),
		"enemies": game.enemies.duplicate(true),
	}


func _write(path: String, data: Variant) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_check(false, "Test fixture could not be written")
		return
	file.store_string(JSON.stringify(data))
	file.close()


func _test_save_restore_and_rejection() -> void:
	_fresh()
	_select(Vector2i(10, 29), "build")
	game.primary_action()
	game.water.set_valve(0, true)
	for step: int in range(7):
		game.water.tick()
	game.health = 73
	game.enemies[0]["health"] = 1
	game.enemies[1]["health"] = 0
	game.collected.append(1)
	_check(game.save_game(TEST_SAVE), "The actual controller must write a complete save to a dedicated test path")
	var saved_world: Dictionary = game.world.serialize()
	var saved_water: Dictionary = game.water.serialize()
	var valid_data: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	game.start_world("DIFFERENT-TEMP-WORLD")
	_check(game.load_game(TEST_SAVE), "The actual controller must load its JSON save")
	_check(game.world.serialize() == saved_world and game.water.serialize() == saved_water, "Save/load must restore edited terrain, inventory, seed and hydraulic state")
	_check(game.health == 73 and game.enemies[0]["health"] == 1 and game.enemies[1]["health"] == 0, "Save/load must restore player and enemy health")
	_check(game.collected == [1] and bool(game.quest["build"]), "Save/load must restore collected supplies and quest progress")

	var corruptions: Array[Dictionary] = []
	var bad: Dictionary = valid_data.duplicate(true)
	bad["world"]["cells"][0] = 99
	corruptions.append(bad)
	bad = valid_data.duplicate(true)
	bad.erase("player")
	corruptions.append(bad)
	bad = valid_data.duplicate(true)
	bad["water"]["basins"][0]["volume"] = -1
	corruptions.append(bad)
	bad = valid_data.duplicate(true)
	bad["world"]["metadata"].erase("valve_position")
	corruptions.append(bad)
	bad = valid_data.duplicate(true)
	bad["player"] = ["not-a-coordinate", 464]
	corruptions.append(bad)
	bad = valid_data.duplicate(true)
	bad["collected"] = ["not-an-index"]
	corruptions.append(bad)
	bad = valid_data.duplicate(true)
	bad["enemies"][0]["kind"] = "unknown"
	corruptions.append(bad)
	bad = valid_data.duplicate(true)
	bad["enemies"][0].erase("x")
	corruptions.append(bad)
	bad = valid_data.duplicate(true)
	bad.erase("health")
	corruptions.append(bad)
	var baseline: Dictionary = _snapshot()
	for index: int in range(corruptions.size()):
		_write(BAD_SAVE, corruptions[index])
		_check(not game.load_game(BAD_SAVE), "Corrupt controller save %d must be rejected" % index)
		_check(_snapshot() == baseline, "Rejected controller save %d must leave every live component unchanged" % index)
	_write(BAD_SAVE, ["invalid", "root"])
	_check(not game.load_game(BAD_SAVE) and _snapshot() == baseline, "A non-dictionary root must be rejected without changing the scene")


func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)


func _test_touch_ownership() -> void:
	_fresh()
	var joy: Vector2 = game.hud._joystick_center()
	var primary: Vector2 = game.hud._primary_center()
	game.target_cell = Vector2i(10, 29)
	game.has_target = true
	var target_before: Vector2i = game.target_cell
	_touch(11, joy + Vector2(50.0, 0.0), true)
	_check(game.hud.touch_move > 0.7, "The movement finger must own and drive the joystick")
	_check(game.target_cell == target_before, "A joystick touch must not change the world placement target")
	_touch(12, primary, true)
	_check(game.hud.touch_move > 0.7 and game.target_cell == target_before, "An independent action finger must preserve movement and world target")
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = 12
	drag.position = Vector2(700, 260)
	root.push_input(drag, true)
	_check(game.target_cell == target_before, "Dragging an owned action finger into the world must not retarget a build")
	_touch(12, Vector2(700, 260), false)
	_check(game.hud.touch_move > 0.7, "Releasing the action finger must not release the movement finger")
	_touch(13, joy - Vector2(50.0, 0.0), true)
	_check(game.hud.touch_move > 0.7, "A second movement-area finger must not steal joystick ownership")
	_touch(13, joy - Vector2(50.0, 0.0), false)
	_touch(11, joy + Vector2(50.0, 0.0), false)
	_check(is_zero_approx(game.hud.touch_move), "Releasing the owning finger must stop movement")
	_touch(15, Vector2(700, 260), true)
	_check(game.target_cell != target_before, "An unowned world touch must still select a world target")
	_touch(15, Vector2(700, 260), false)
	_touch(16, joy + Vector2(50.0, 0.0), true)
	game.hud.show_menu()
	_check(is_zero_approx(game.hud.touch_move) and game.hud._owners.is_empty(), "Opening the menu must release every held touch")
	game.hud.hide_menu()
	await process_frame


func _test_goal_completion() -> void:
	_fresh()
	game.player = game.world.metadata["goal"]
	game.enemies.clear()
	game.enemies.append({"position": game.player - Vector2(32, 0), "health": 3, "kind": "sword"})
	game._update_quest(2.1)
	_check(not bool(game.quest["complete"]), "An enemy defending the flag must block capture")
	game.enemies.clear()
	game._update_quest(1.0)
	_check(not bool(game.quest["complete"]), "Capture must require a continuous two-second occupation")
	game.player += Vector2(60, 0)
	game._update_quest(0.1)
	_check(is_zero_approx(game._capture_timer), "Leaving the flag must reset occupation progress")
	game.player = game.world.metadata["goal"]
	game._update_quest(2.1)
	_check(bool(game.quest["complete"]), "Holding an undefended flag for two seconds must complete the controller quest")
	_check(FileAccess.file_exists(TEST_SAVE), "Goal autosave must respect the dedicated instance save path")
	_check(game._objective().contains("RECUPERAT"), "Completed quest must update the actual objective text")
