extends SceneTree
## Exercises the real player's input, collision and save paths. Drop-through is
## local to one support height; it never disables floors or another body.
const MainScene = preload("res://game/main.tscn")
const WorldData = preload("res://game/core/world_state.gd")
const STEP: float = 1.0 / 60.0
const SAVE: String = "user://platform-drop-v05-test.json"
var game: Node2D
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _fresh(lower_row: int = 28) -> void:
	game.start_world("PLATFORM-DROP-V05")
	game._change_role("builder")
	game.save_path = SAVE
	game.enemies.clear()
	game.hud.touch_move = 0.0
	for x: int in range(4, 21):
		for y: int in range(20, 34):
			game.world.set_cell(Vector2i(x, y), 0)
	for x: int in range(4, 21):
		game.world.set_cell(Vector2i(x, 30), WorldData.Cell.STONE)
	for x: int in range(8, 13):
		game.world.set_cell(Vector2i(x, 26), WorldData.Cell.PLATFORM)
		if lower_row > 26:
			game.world.set_cell(Vector2i(x, lower_row), WorldData.Cell.PLATFORM)
	game.player = Vector2(168, 400)
	game._previous_player = game.player
	game.velocity = Vector2.ZERO
	game._reset_motion()
	game.grounded = true
	game._physics_process(STEP)
	game._update_hud()

func _ticks(count: int, step: float = STEP) -> void:
	for tick: int in range(count):
		game._physics_process(step)

func _run() -> void:
	game = MainScene.instantiate()
	root.add_child(game)
	await process_frame
	if game.hud == null:
		push_error("The game controller did not finish _ready before the platform regression")
		quit(1)
		return
	game.set_physics_process(false)
	game.save_path = SAVE
	_test_stack(1.0 / 60, 28)
	_test_stack(1.0 / 30, 28)
	_test_stack(1.0 / 60, 27)
	_test_stack(1.0 / 30, 27)
	_test_solid_supports()
	_test_direction_and_other_bodies()
	_test_keyboard()
	_test_ladder()
	_test_cancel_and_pause()
	_test_save_during_drop()
	for path: String in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.queue_free()
	await process_frame
	print("Platform drop v0.5: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_stack(step: float, lower_row: int) -> void:
	_fresh(lower_row)
	check(game.can_drop(), "A real one-way support exposes the contextual down action")
	check(game.hud._status["can_drop"], "The actual HUD receives the platform support status")
	check(game._request_drop(), "One deliberate down press starts platform descent")
	check(game.velocity.y > 0 and not game.grounded and game._jump_buffer == 0 and game._coyote == 0, "Dropping consumes grounded jump privileges without teleporting")
	check(is_equal_approx(game.player.y, 400.0), "The drop command does not move the body through geometry")
	game._release_drop()
	_ticks(roundi(1.0 / step), step)
	check(game.grounded and absf(game.player.y + 16 - lower_row * 16) < 0.01, "A tap lands on the very next platform at both 30 and 60 Hz")
	check(is_inf(game._drop_support_y) and is_zero_approx(game._drop_clock), "The temporary support exclusion clears after crossing")
	_ticks(15, step)
	check(absf(game.player.y + 16 - lower_row * 16) < 0.01, "A released down tap cannot cascade through the next platform")
	check(game.can_drop(), "A second platform requires and permits another deliberate down press")
	game._request_drop()
	game._release_drop()
	_ticks(roundi(1.0 / step), step)
	check(game.grounded and absf(game.player.y + 16 - 480.0) < 0.01, "A second tap drops to the solid floor and stops there")
	check(not game.can_drop() and not game._request_drop(), "Solid ground never offers or accepts platform drop")

func _test_solid_supports() -> void:
	for kind: int in [WorldData.Cell.DIRT, WorldData.Cell.STONE, WorldData.Cell.BEDROCK, WorldData.Cell.WOOD, WorldData.Cell.BARRICADE]:
		_fresh()
		for x: int in range(8, 13):
			game.world.set_cell(Vector2i(x, 26), kind)
		check(not game.can_drop() and not game._request_drop(), "Drop cannot bypass collidable material %d" % kind)
		_ticks(20)
		check(game.grounded and is_equal_approx(game.player.y, 400.0), "An invalid drop leaves the body on solid material %d" % kind)
	_fresh()
	game.world.set_cell(Vector2i(9, 26), WorldData.Cell.STONE)
	check(not game.can_drop() and not game._request_drop(), "A foot partly supported by stone cannot drop through the adjacent plank")
	_fresh()
	game.player = Vector2(1144, game._platform_rect().position.y - 16)
	game.grounded = true
	check(not game.can_drop() and not game._request_drop(), "The hydraulic lift remains a solid carrier")
	_fresh()
	game.player = Vector2(game._gate_rect().get_center().x, game._gate_rect().position.y - 16)
	game.grounded = true
	check(not game.can_drop() and not game._request_drop(), "The closed gate cannot be bypassed as a plank")

func _test_direction_and_other_bodies() -> void:
	_fresh()
	game._request_drop()
	var other: Dictionary = game._move_body(Vector2(168, 400), Vector2(0, 100), STEP)
	check(other["grounded"] and is_equal_approx(other["position"].y, 400), "Another body still collides with the player's excluded support")
	game._release_drop()
	_ticks(30)
	_fresh()
	game.grounded = false
	game.velocity.y = -100
	check(not game.can_drop() and not game._request_drop(), "An upward pass through a plank cannot be mistaken for support")
	var rising: Dictionary = game._move_body(Vector2(168, 430), Vector2(0, -150), 0.3)
	check(float(rising["position"].y) < 400, "Normal upward movement still passes through a one-way platform")
	var crossed: Dictionary = game._move_body(Vector2(168, 400.75), Vector2(0, 45), STEP)
	check(not crossed["grounded"] and float(crossed["position"].y) > 400.75, "A body already below a plank cannot be recaptured by collision tolerance")

func _key(code: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	game._unhandled_key_input(event)

func _test_keyboard() -> void:
	for code: Key in [KEY_S, KEY_DOWN]:
		_fresh()
		_key(code, true)
		check(game._drop_held and game._drop_clock > 0, "Keyboard down triggers the platform command")
		_key(code, false)
		check(not game._drop_held, "Keyboard release clears held descent")
		_ticks(40)
		check(game.grounded and is_equal_approx(game.player.y, 432), "Keyboard drop stops on the next plank")

func _test_ladder() -> void:
	_fresh()
	for y: int in range(24, 30):
		game.world.set_cell(Vector2i(10, y), WorldData.Cell.LADDER)
	game._update_hud()
	check(game.hud._status["can_descend"], "The down action also exposes held ladder descent")
	check(game._request_drop(), "A support at the ladder starts a deliberate drop first")
	_ticks(30)
	check(game._climbing and game.player.y > 432, "Holding down continues climbing through the ladder's intermediate platform")
	game._release_drop()
	_ticks(45)
	check(not game._drop_held and game.grounded and is_equal_approx(game.player.y, 464), "Releasing ladder descent restores ordinary solid floor collision")

func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)

func _test_cancel_and_pause() -> void:
	_fresh()
	game.hud.touch_profile = true
	game.hud._layout()
	game._update_hud()
	_touch(51, game.hud._drop_center(), true)
	check(game._drop_held and game._drop_clock > 0, "A real touch on JOS reaches the controller")
	game.hud.show_menu()
	check(not game._drop_held and is_zero_approx(game._drop_clock) and is_inf(game._drop_support_y), "Opening the menu cancels a held drop and its unstarted passage")
	var paused: Vector2 = game.player
	_ticks(20)
	check(game.player == paused, "Paused descent cannot advance physics")
	game.hud.hide_menu()
	_ticks(20)
	check(game.grounded and is_equal_approx(game.player.y, 400), "A canceled unstarted drop resumes on its original platform")
	_fresh()
	game._request_drop()
	game._physics_process(STEP)
	game.hud.releasing_canceled = true
	game._release_drop()
	game.hud.releasing_canceled = false
	_ticks(40)
	check(game.grounded and is_equal_approx(game.player.y, 432), "Canceling after crossing cannot leave the body caught inside the upper plank")
	_fresh()
	_key(KEY_S, true)
	game.toggle_pause()
	check(not game._drop_held and is_inf(game._drop_support_y), "Keyboard descent is canceled even without a touch owner when pausing")
	_key(KEY_S, false)
	game.toggle_pause()
	_ticks(20)
	check(game.grounded and is_equal_approx(game.player.y, 400), "Keyboard pause resumes without an unwanted drop")
	_fresh()
	_key(KEY_DOWN, true)
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not game._drop_held and is_zero_approx(game._drop_clock), "Focus loss cancels keyboard descent independently of touch ownership")
	game.hud.hide_menu()
	_fresh()
	game._request_drop()
	game._change_role("sword")
	check(not game._drop_held and is_inf(game._drop_support_y), "Changing class cancels a held descent before it moves")

func _test_save_during_drop() -> void:
	_fresh()
	game._request_drop()
	check(game.save_game(), "An unstarted descent writes only to the dedicated test slot")
	game._reset_motion()
	check(game.load_game(), "A save taken before movement reloads")
	check(not game._drop_held and is_inf(game._drop_support_y), "Loading never restores a held down input or stale exclusion")
	_ticks(20)
	check(game.grounded and is_equal_approx(game.player.y, 400), "Loading an unstarted drop safely leaves the player on the plank")
	game._request_drop()
	game._physics_process(STEP)
	var mid_y: float = game.player.y
	check(mid_y > 400 and mid_y < 402 and game.save_game(), "A save may capture the first fractional movement below the support")
	game._reset_motion()
	check(game.load_game() and is_equal_approx(game.player.y, mid_y), "A mid-drop save preserves its real position")
	_ticks(45)
	check(game.grounded and is_equal_approx(game.player.y, 432), "A mid-drop reload falls to the next platform without stale flags or an upper-plank snag")
