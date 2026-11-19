extends SceneTree
## Real controller motion regressions. Physics geometry, input ownership and
## the gate puzzle stay authoritative while presentation receives new animation.

const MainScene = preload("res://game/main.tscn")
const TEST_SAVE: String = "user://motion-test.json"
const LEGACY_SAVE: String = "user://motion-test-legacy.json"
const STEP: float = 1.0 / 60.0

var checks: int = 0
var failures: int = 0
var game: Node2D


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _fresh() -> void:
	game.start_world("MOTION-MOARA-2026")
	game.save_path = TEST_SAVE
	game.enemies.clear()
	game.velocity = Vector2.ZERO
	game.hud.touch_move = 0.0
	game.grounded = true
	game._physics_process(STEP)


func _run() -> void:
	game = MainScene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.save_path = TEST_SAVE
	_test_jump_geometry()
	_test_stable_floor_contact()
	_test_run_distance()
	_test_continuous_platform()
	_test_platform_save_mid_ascent()
	_test_melee_animation_timing()
	_test_camera_motion()
	_test_jump_touch_ownership()
	for path: String in [TEST_SAVE, TEST_SAVE + ".tmp", LEGACY_SAVE, LEGACY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.queue_free()
	await process_frame
	print("Motion: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _jump_height(release_after: int) -> float:
	_fresh()
	var start_y: float = game.player.y
	var minimum_y: float = start_y
	game._request_jump()
	for frame: int in range(100):
		if frame == release_after:
			game._release_jump()
		game._physics_process(STEP)
		minimum_y = minf(minimum_y, game.player.y)
	game._release_jump()
	return start_y - minimum_y


func _test_jump_geometry() -> void:
	var full_height: float = _jump_height(-1)
	var tap_height: float = _jump_height(3)
	_check(full_height > 30.0 and full_height < 42.0, "The full jump must retain its useful height through the new motion controller")
	_check(full_height < game._gate_rect().size.y, "A full jump from the ground must still be lower than the closed gate")
	_check(tap_height >= 16.0, "A quick touch jump must still clear a one-cell step")
	_check(tap_height < full_height - 5.0, "Releasing jump must produce a meaningfully shorter jump")
	_check(game.grounded and absf(game.player.y + 16.0 - 480.0) < 0.03, "Both jump lengths must return cleanly to the real floor")


func _test_stable_floor_contact() -> void:
	_fresh()
	game.player = Vector2(136, 430.3)
	game.velocity = Vector2.ZERO
	game.grounded = false
	var settled: bool = true
	for frame: int in range(120):
		game._physics_process(STEP)
		if frame >= 90:
			settled = settled and game.grounded and absf(game.player.y + 16.0 - 480.0) < 0.03
	_check(settled, "Landing from a fractional coordinate must keep feet at the floor and grounding stable")
	_check(not game._blocked(game._body_rect(game.player), false, game.player.y + 16.0), "Exact floor contact must not embed the character in the floor")


func _test_run_distance() -> void:
	_fresh()
	game._change_role("archer")
	game.player = Vector2(784, 464)
	game._previous_player = game.player
	game.velocity = Vector2.ZERO
	game.grounded = true
	# A real solid wall stops the collision body before the input is released.
	game.world.set_cell(Vector2i(52, 27), 2)
	game.world.set_cell(Vector2i(52, 28), 2)
	game.world.set_cell(Vector2i(52, 29), 2)
	var start_x: float = game.player.x
	game.hud.touch_move = 1.0
	for frame: int in range(60):
		game._physics_process(STEP)
	_check(game.player.x > start_x + 10 and game.grounded, "The run fixture actually travels on solid ground before reaching the wall")
	_check(absf(game._movement_distance - (game.player.x - start_x)) < 0.001, "The run clock records actual ground displacement through acceleration and collision")
	var distance_at_wall: float = game._movement_distance
	var stopped_x: float = game.player.x
	for frame: int in range(30):
		game._physics_process(STEP)
	_check(absf(game.player.x - stopped_x) < 0.001, "Continued movement input cannot move the actor through the wall")
	_check(absf(game._movement_distance - distance_at_wall) < 0.001, "Continued input into a wall cannot advance running frames")
	game.hud.touch_move = -1.0
	game._request_jump()
	for frame: int in range(12):
		game._physics_process(STEP)
	_check(not game.grounded and game.player.x < stopped_x - 5, "The actor really moves horizontally while airborne")
	_check(absf(game._movement_distance - distance_at_wall) < 0.001, "Airborne movement does not consume ground-run frames")
	game._release_jump()
	game._change_role("builder")
	_check(is_zero_approx(game._movement_distance), "Changing class starts its own run cycle without stale travelled distance")


func _test_continuous_platform() -> void:
	_fresh()
	var initial: Rect2 = game._platform_rect()
	game.player = Vector2(initial.get_center().x, initial.position.y - 16.0)
	game.velocity = Vector2.ZERO
	game.grounded = true
	game.water.set_valve(1, true)
	var previous_y: float = initial.position.y
	var continuous: bool = true
	var carried: bool = true
	for frame: int in range(420):
		game._physics_process(STEP)
		var platform: Rect2 = game._platform_rect()
		continuous = continuous and absf(platform.position.y - previous_y) <= 28.0 * STEP + 0.005
		carried = carried and absf(game.player.y + 16.0 - platform.position.y) < 0.04
		previous_y = platform.position.y
	_check(continuous, "The collision platform must move continuously rather than teleport on hydraulic ticks")
	_check(carried, "A standing passenger must stay on the moving platform throughout its travel")
	_check(previous_y < initial.position.y - 90.0, "The continuous lift must still reach the useful alternative-route height")
	_check(not game.water.gate_open, "The flotor route must remain independent of the wheel gate")


func _test_platform_save_mid_ascent() -> void:
	_fresh()
	var initial: Rect2 = game._platform_rect()
	game.player = Vector2(initial.get_center().x, initial.position.y - 16.0)
	game.velocity = Vector2.ZERO
	game.grounded = true
	game.water.set_valve(1, true)
	for frame: int in range(37):
		game._physics_process(STEP)
	var saved_y: float = game._platform_rect().position.y
	var saved_player: Vector2 = game.player
	var logical_target: float = lerpf(initial.position.y, float(game.world.metadata["platform_top_y"]), game.water.platform_ratio)
	_check(saved_y < initial.position.y - 2.0 and absf(saved_y - logical_target) > 0.2, "The save fixture must catch the lift mid-ascent between its physical position and water target")
	_check(game.save_game(TEST_SAVE), "A mid-ascent save must be written to the isolated motion-test slot")
	var saved_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	game._platform_y = initial.position.y
	game.player = game.world.metadata["spawn"]
	game.water.reset()
	_check(game.load_game(TEST_SAVE), "A save taken during physical lift movement must load")
	_check(absf(game._platform_rect().position.y - saved_y) < 0.001, "Loading must restore the physical lift position instead of jumping to the hydraulic target")
	_check(game.player.distance_to(saved_player) < 0.001 and absf(game.player.y + 16.0 - saved_y) < 0.04, "Loading must restore the passenger on the same lift contact without a positional jump")
	game._physics_process(STEP)
	_check(absf(game._platform_rect().position.y - saved_y) <= 28.0 * STEP + 0.005 and absf(game.player.y + 16.0 - game._platform_rect().position.y) < 0.04, "The first resumed physics tick must continue bounded movement while carrying the passenger")
	# Legacy v0.1 saves had no physical position because their lift followed the
	# logical target instantly. Preserve compatibility with that old geometry.
	saved_data.erase("platform_y")
	saved_data["player"] = [saved_player.x, logical_target - 16.0]
	var legacy_file: FileAccess = FileAccess.open(LEGACY_SAVE, FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify(saved_data))
	legacy_file.close()
	_check(game.load_game(LEGACY_SAVE), "Older saves without platform_y must remain loadable")
	_check(absf(game._platform_rect().position.y - logical_target) < 0.001 and absf(game.player.y + 16.0 - logical_target) < 0.04, "An older save must derive the lift height from water and keep its original passenger contact")


func _test_melee_animation_timing() -> void:
	_fresh()
	game.facing = 1.0
	# An inert training opponent isolates swing timing from the archer's new
	# retreat behavior. AI and range handling have their own combat tests.
	game.enemies.append({"position": game.player + Vector2(25, 0), "velocity": Vector2.ZERO,
		"health": 3, "kind": "sword", "cooldown": 999.0, "flash": 0.0,
		"state": "recover", "timer": 999.0})
	game.primary_action()
	_check(int(game.enemies[0]["health"]) == 3 and game._attack_pending, "Starting a melee animation must not apply damage immediately")
	for frame: int in range(6):
		game._physics_process(STEP)
	_check(int(game.enemies[0]["health"]) == 3, "The anticipation portion of the swing must not damage the nearby target")
	var active_clock: float = game._attack_clock
	game.primary_action()
	game.primary_action()
	_check(absf(game._attack_clock - active_clock) < 0.00001 and int(game.enemies[0]["health"]) == 3, "Repeated attack input during recovery must not restart the swing or bypass its cooldown")
	for frame: int in range(4):
		game._physics_process(STEP)
	_check(int(game.enemies[0]["health"]) == 2 and not game._attack_pending, "The impact phase must apply one delayed melee hit")
	for frame: int in range(60):
		game._physics_process(STEP)
	_check(int(game.enemies[0]["health"]) == 2, "Later animation and idle frames must not apply the same hit again")
	game.primary_action()
	_check(game._attack_pending and int(game.enemies[0]["health"]) == 2, "A new swing must become available after recovery without immediate damage")
	for frame: int in range(10):
		game._physics_process(STEP)
	_check(int(game.enemies[0]["health"]) == 1, "A later intentional swing must apply exactly its own delayed hit")


func _camera_after_reversal(step: float, frames: int) -> Vector2:
	_fresh()
	game.player = Vector2(1000, 464)
	game.velocity = Vector2(112, 0)
	game.facing = 1.0
	game._update_camera(true, step)
	game.velocity.x = -112.0
	game.facing = -1.0
	for frame: int in range(frames):
		game._update_camera(false, step)
	return game.camera.position


func _test_camera_motion() -> void:
	_fresh()
	game.player = Vector2(1000, 464)
	game.velocity = Vector2(112, 0)
	game.facing = 1.0
	game._update_camera(true, STEP)
	for frame: int in range(30):
		game._update_camera(false, STEP)
	var before: Vector2 = game.camera.position
	game.velocity.x = -112.0
	game.facing = -1.0
	game._update_camera(false, STEP)
	_check(absf(game.camera.position.x - before.x) < 12.0, "Turning around must not cause an abrupt camera look-ahead swing")
	var sixty_hz: Vector2 = _camera_after_reversal(STEP, 60)
	var thirty_hz: Vector2 = _camera_after_reversal(1.0 / 30.0, 30)
	_check(sixty_hz.distance_to(thirty_hz) < 1.5, "Camera smoothing must give comparable results after the same elapsed time")


func _touch(index: int, point: Vector2, pressed: bool, canceled: bool = false) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)


func _test_jump_touch_ownership() -> void:
	_fresh()
	game.hud.touch_profile = true
	var joystick: Vector2 = game.hud._joystick_center() + Vector2(50, 0)
	var jump: Vector2 = game.hud._jump_center()
	var primary: Vector2 = game.hud._primary_center()
	_touch(11, joystick, true)
	_touch(12, jump, true)
	_check(game._jump_held, "Pressing the jump finger must start the held-jump state")
	_touch(11, joystick, false)
	_check(game._jump_held, "Releasing the movement finger must not cut a different finger's jump")
	_touch(13, primary, true)
	_touch(13, primary, false)
	_check(game._jump_held, "An action finger must not release the jump finger")
	_touch(12, jump, false)
	_check(not game._jump_held, "Releasing the owning jump finger must release the held jump")
	_touch(14, jump, true)
	_touch(14, Vector2(700, 260), false, true)
	_check(not game._jump_held, "Canceling a jump touch must clear its held state even outside the button")
	_touch(15, jump, true)
	game.hud.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not game._jump_held and game.hud._owners.is_empty(), "Losing focus must release jump and all touch ownership")
