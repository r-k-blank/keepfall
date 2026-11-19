extends SceneTree
## Contextual descent owns its pointer independently of jump and movement.
const HUD = preload("res://game/ui/game_hud.gd")

class WorldInput extends Node:
	var targets: int = 0
	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch and event.pressed:
			targets += 1

var hud: Control
var world_input: WorldInput
var checks: int = 0
var failures: int = 0
var counts: Dictionary = {"down": 0, "up": 0, "canceled": 0, "jump": 0, "jump_up": 0}

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _touch(index: int, point: Vector2, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)

func _released() -> void:
	counts["up"] += 1
	if hud.releasing_canceled:
		counts["canceled"] += 1

func _run() -> void:
	root.size = Vector2i(1280, 720)
	world_input = WorldInput.new()
	root.add_child(world_input)
	hud = HUD.new()
	root.add_child(hud)
	await process_frame
	hud.drop_requested.connect(func() -> void: counts["down"] += 1)
	hud.drop_released.connect(_released)
	hud.jump_requested.connect(func() -> void: counts["jump"] += 1)
	hud.jump_released.connect(func() -> void: counts["jump_up"] += 1)
	hud.touch_profile = true
	hud.hide_menu()
	await process_frame
	_test_context()
	_test_pointer_ownership()
	_test_cancellation()
	_test_mouse()
	await _test_layouts()
	hud.queue_free()
	world_input.queue_free()
	await process_frame
	print("Drop HUD v0.5: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _test_context() -> void:
	hud.set_status({"can_drop": false, "can_descend": false})
	check(not hud._drop_visible() and hud._action_at(hud._drop_center()).is_empty(), "Ordinary ground leaves the unused area available to world touches")
	_touch(1, hud._drop_center(), true)
	_touch(1, hud._drop_center(), false)
	check(counts["down"] == 0 and world_input.targets == 1, "Hidden descent never steals a world target")
	hud.set_status({"can_drop": true})
	check(hud._drop_visible() and hud._action_at(hud._drop_center()) == "drop", "A supporting platform exposes the separate JOS action")
	hud.set_status({"can_drop": false, "can_descend": true})
	check(hud._drop_visible(), "Ladders can expose held descent independently of one-way platform support")
	hud.set_status({"can_drop": true, "can_descend": false})

func _test_pointer_ownership() -> void:
	var before: int = world_input.targets
	_touch(2, hud._joystick_center() + Vector2(57, 0), true)
	_touch(3, hud._drop_center(), true)
	_touch(4, hud._jump_center(), true)
	check(counts["down"] == 1 and counts["jump"] == 1, "Jump and descent dispatch distinct intentions")
	check(hud.touch_move > 0.9 and world_input.targets == before, "Descent can be pressed while moving without retargeting terrain")
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = hud._jump_center()
	root.push_input(drag, true)
	check(str(hud._owners.get(3)) == "drop" and counts["jump"] == 1, "Dragging descent across jump cannot switch pointer ownership")
	_touch(3, hud._jump_center(), false, true)
	check(counts["up"] == 1 and counts["canceled"] == 1, "An Android canceled touch releases held descent as cancellation")
	check(hud.touch_move > 0.9 and str(hud._owners.get(4)) == "jump", "Releasing descent preserves the other movement and jump fingers")
	hud.reset_touch()
	check(is_zero_approx(hud.touch_move) and hud._owners.is_empty() and counts["jump_up"] == 1, "Reset clears every remaining pointer")
	_touch(5, hud._drop_center(), true)
	_touch(6, hud._drop_center(), true)
	check(counts["down"] == 2 and str(hud._owners.get(6)) == "blocked", "A second descent finger cannot request a second platform drop")
	_touch(6, hud._drop_center(), false)
	check(counts["up"] == 1, "A blocked second finger cannot release the first descent")
	_touch(5, hud._drop_center(), false)
	check(counts["up"] == 2 and counts["canceled"] == 1, "A deliberate release has its own single callback")
	check(world_input.targets == before, "Owned action touches never reach world target selection")

func _test_cancellation() -> void:
	_touch(7, hud._drop_center(), true)
	hud.show_menu()
	check(counts["up"] == 3 and counts["canceled"] == 2 and hud._owners.is_empty(), "Opening the menu cancels a held descent")
	_touch(8, hud._drop_center(), true)
	_touch(8, hud._drop_center(), false)
	check(counts["down"] == 3, "The menu cannot issue descent commands")
	hud.hide_menu()
	_touch(9, hud._drop_center(), true)
	hud._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(counts["up"] == 4 and counts["canceled"] == 3 and hud._owners.is_empty(), "Losing focus cancels held descent")

func _test_mouse() -> void:
	hud._suppress_mouse_until = 0
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = hud._drop_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		root.push_input(event, true)
	check(counts["down"] == 5 and counts["up"] == 5 and hud._owners.is_empty(), "Desktop clicking JOS follows the same press/release contract")

func _test_layouts() -> void:
	for width: int in [1280, 1480]:
		root.size = Vector2i(width, 720)
		await process_frame
		for touch: bool in [true, false]:
			hud.touch_profile = touch
			for role: String in ["builder", "sword", "archer"]:
				hud.set_role(role)
				for mode: String in (["explore", "build", "dig"] if role == "builder" else ["explore"]):
					hud.set_mode(mode)
					hud.set_status({"can_drop": true, "can_descend": false, "can_interact": true})
					await process_frame
					var center: Vector2 = hud._drop_center()
					var footprint: Rect2 = Rect2(center - Vector2.ONE * 44, Vector2.ONE * 88)
					check(Rect2(Vector2.ZERO, hud.size).encloses(footprint) and footprint.position.y > hud._top_height(), "Descent fits below the header at %d, %s/%s" % [width, role, mode])
					for control: Array in [[hud._jump_center(), 54.0], [hud._primary_center(), 65.0], [hud._interact_center(), 51.0]]:
						check(center.distance_to(control[0]) > 44.0 + float(control[1]) + 8.0, "Descent has a clear gap to jump, primary action and interaction")
					if role != "archer":
						check(center.distance_to(hud._secondary_center()) > 96, "Descent never overlaps shield or repair")
					check(not footprint.intersects(hud._mode_panel.get_global_rect()), "Descent never covers the mode toolbar")
					if hud._piece_panel.visible:
						check(not footprint.intersects(hud._piece_panel.get_global_rect()), "Descent never covers the piece toolbar")
					check(hud._action_at(center) == "drop", "The entire layout keeps the center actionable")
