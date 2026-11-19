extends SceneTree
## Regression for Android's raw-touch + emulated-mouse path through real GUI.
## The emulator smoke test separately verifies the OS generates this sequence.

const Scene = preload("res://game/main.tscn")
var checks: int = 0
var failures: int = 0
var game: Node2D
var counts: Dictionary = {"primary": 0}

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func _button(text: String) -> Button:
	for node: Node in game.hud.find_children("*", "Button", true, false):
		if node.text == text:
			return node as Button
	return null

func _touch(point: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = 0
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)

func _mouse(point: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.device = -1 # DEVICE_ID_EMULATION
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	root.push_input(event, true)

func _tap(point: Vector2) -> void:
	_touch(point, true)
	_mouse(point, true)
	_touch(point, false)
	_mouse(point, false)

func _run() -> void:
	_check(bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", false)), "Standard Android Buttons need the mouse-from-touch bridge")
	game = Scene.instantiate()
	root.add_child(game)
	await process_frame
	game.hud.touch_profile = true
	await process_frame
	_check(game.hud.menu_visible, "The real scene must begin in its menu")
	var generate: Button = _button("Generează lumea")
	_check(generate != null, "The seed menu exposes a generation button")
	_tap(generate.get_global_rect().get_center())
	await process_frame
	_check(game.world != null and not game.hud.menu_visible, "Touch + emulated click must generate a world through the actual Button")
	game.save_path = "user://touch-gui-test.json"
	game.has_target = true
	game.target_cell = Vector2i(10, 29)
	var initial_target: Vector2i = game.target_cell
	var build: Button = _button("Construire")
	_tap(build.get_global_rect().get_center())
	await process_frame
	_check(game.mode == "build", "Toolbar touch must reach the real build-mode Button after raw-touch suppression")
	_check(game.target_cell == initial_target, "A toolbar tap must not leak into world targeting")
	var wood_before: int = int(game.world.inventory["wood"])
	var ladder: Button = _button("Scară")
	_tap(ladder.get_global_rect().get_center())
	await process_frame
	_check(game.selected_piece == 6, "Piece selection must receive its emulated GUI release")
	_check(int(game.world.inventory["wood"]) == wood_before, "Selecting a piece must not spend materials")
	var cell_center: Vector2 = Vector2(initial_target * 16) + Vector2(8, 8)
	var screen_point: Vector2 = game.get_canvas_transform() * cell_center
	_tap(screen_point)
	_check(game.target_cell == initial_target, "A world touch must keep the intended grid target")
	game.hud.primary_requested.connect(func() -> void: counts["primary"] = int(counts["primary"]) + 1)
	game._action_clock = 0.0
	_tap(game.hud._primary_center())
	_check(int(counts["primary"]) == 1, "Raw touch plus emulated mouse must trigger primary exactly once")
	_check(game.world.get_cell(initial_target) == 6, "Separate confirmation must place the chosen ladder")
	_check(int(game.world.inventory["wood"]) == wood_before - 2, "Confirmed touch placement spends the exact cost once")
	var joy: Vector2 = game.hud._joystick_center() + Vector2(50, 0)
	_touch(joy, true)
	_mouse(joy, true)
	_check(game.hud.touch_move > 0.7, "The mouse bridge must not replace the raw joystick owner")
	_touch(joy, false)
	_mouse(joy, false)
	_check(is_zero_approx(game.hud.touch_move), "Releasing the raw owner stops movement despite its duplicate mouse release")
	game.hud.show_menu()
	_check(game.hud._owners.is_empty() and not game.hud._gui_mouse_owner, "Menu reset releases custom and GUI pointer ownership")
	game.queue_free()
	await process_frame
	print("Touch GUI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
