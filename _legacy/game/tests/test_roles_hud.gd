extends SceneTree
## Roles must keep Android's real GUI bridge and independent held controls.

const HUD = preload("res://game/ui/game_hud.gd")
var checks: int = 0
var failures: int = 0
var hud: Control
var counts: Dictionary = {"role": 0, "pressed": 0, "released": 0, "aim": 0, "mode": 0, "secondary": 0, "secondary_release": 0}
var last_aim: Vector2 = Vector2.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _tap(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = point
		touch.pressed = pressed
		root.push_input(touch, true)
		var mouse := InputEventMouseButton.new()
		mouse.device = -1
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		mouse.pressed = pressed
		root.push_input(mouse, true)


func _drag(pointer: int, point: Vector2) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = pointer
	drag.position = point
	hud._input(drag)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	hud = HUD.new()
	root.add_child(hud)
	await process_frame
	hud.touch_profile = true
	hud.class_changed.connect(func(_role: String) -> void: counts["role"] += 1)
	hud.primary_requested.connect(func() -> void: counts["pressed"] += 1)
	hud.primary_released.connect(func() -> void: counts["released"] += 1)
	hud.secondary_requested.connect(func() -> void: counts["secondary"] += 1)
	hud.secondary_released.connect(func() -> void: counts["secondary_release"] += 1)
	hud.aim_changed.connect(func(point: Vector2) -> void: counts["aim"] += 1; last_aim = point)
	hud.mode_changed.connect(func(_mode: String) -> void: counts["mode"] += 1)
	await process_frame
	_check(hud._role == "builder", "The builder remains the default for existing tutorials and saves")
	_check(hud._role_buttons.size() == 3, "The menu exposes exactly the three character classes")
	for role: String in HUD.ROLES:
		var button: Button = hud._role_buttons[role]
		_check(button.size.y >= 84.0, "The mobile role target must be at least 84 logical pixels high: " + role)
		_check(button.get_global_rect().end.y <= hud.size.y, "Every role choice fits inside the mobile viewport: " + role)
	_check(hud._menu_card.get_global_rect().end.y <= hud.size.y, "The complete role menu fits inside the landscape screen")
	var archer_button: Button = hud._role_buttons["archer"]
	_tap(archer_button.get_global_rect().get_center())
	await process_frame
	_check(hud._role == "archer" and counts["role"] == 1, "An Android menu tap selects the archer and emits one class change")
	_check(hud.menu_visible, "Choosing a character leaves the seed menu open")
	hud.set_role("sword")
	_check(counts["role"] == 1, "Controller status updates do not echo class-change signals")
	hud.set_role("unknown")
	_check(hud._role == "sword", "Unknown class names cannot corrupt the HUD")
	hud.hide_menu()
	await process_frame
	_check(not hud._mode_buttons["build"].visible and not hud._mode_buttons["dig"].visible, "Combat classes expose only their combat context")
	_check(not hud._piece_panel.visible, "Combat classes cannot see the builder inventory")
	_check(hud._role_button.size.y >= 84.0, "The in-game mobile class switch is a full-height touch target")
	_check(hud._top_buttons.get_global_rect().end.x <= hud.size.x, "Top controls remain inside the screen")
	_check(hud._role_button.get_global_rect().position.x >= 620.0, "The class switch leaves room for resources and gate information")
	_tap(hud._role_button.get_global_rect().get_center())
	await process_frame
	_check(hud._role == "archer" and counts["role"] == 2, "The real in-game class switch cycles through the three roles once")
	hud._choose_mode("build")
	_check(counts["mode"] == 0 and hud._mode == "explore", "A hidden construction action cannot be selected by a combat class")
	hud.set_status({"role": "builder", "mode": "build", "stamina": 75.0})
	_check(hud._piece_panel.visible and hud._mode_buttons["dig"].visible, "Builder status restores the full construction toolbar")
	hud.set_role("archer")
	_check(hud._mode == "build" and not hud._piece_panel.visible, "Changing presentation never invents a controller mode change")
	hud.set_status({"mode": "explore", "arrow_charge": 0.7, "aiming": true, "class_hint": "Țintește spre fort."})
	_check(is_equal_approx(float(hud._status["arrow_charge"]), 0.7), "Archer charge and custom instructions reach the HUD")
	_test_owned_primary()
	_test_mouse_aim()
	_test_secondary()
	hud.queue_free()
	await process_frame
	print("Roles HUD: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_owned_primary() -> void:
	var primary: Vector2 = hud._primary_center()
	_check(hud._begin_pointer(11, primary), "The archer acquires an independent attack pointer")
	_check(counts["pressed"] == 1, "Acquiring the attack pointer starts one charge")
	_check(hud._begin_pointer(12, primary), "A second attack finger is consumed without acquiring the bow")
	_check(counts["pressed"] == 1, "A second finger cannot restart the charge")
	hud._end_pointer(12)
	_check(counts["released"] == 0, "A blocked second finger cannot release the bow")
	var aim: Vector2 = primary + Vector2(-110.0, -90.0)
	_drag(11, aim)
	_check(counts["aim"] == 1 and last_aim == aim, "Owned attack dragging emits the absolute viewport aim point")
	hud._begin_pointer(13, hud._joystick_center() + Vector2(48.0, 0.0))
	var move_before: float = hud.touch_move
	_drag(11, aim + Vector2(15.0, -20.0))
	_check(is_equal_approx(move_before, hud.touch_move), "Bow aiming does not steal the movement finger")
	_drag(13, hud._joystick_center() + Vector2(-50.0, 0.0))
	_check(counts["aim"] == 2 and hud.touch_move < -0.7, "Moving the joystick never updates the bow aim")
	hud._end_pointer(11)
	_check(counts["released"] == 1 and hud.touch_move < -0.7, "Releasing the bow leaves movement held independently")
	hud._end_pointer(11)
	_check(counts["released"] == 1, "A duplicate release cannot fire a second arrow")
	hud.reset_touch()
	hud._begin_pointer(14, primary)
	hud.reset_touch()
	_check(counts["released"] == 2 and hud._owners.is_empty(), "Reset emits exactly one primary release and clears ownership")
	hud.reset_touch()
	_check(counts["released"] == 2, "Reset without an owner never invents a release")
	hud._begin_pointer(15, primary)
	var cancel := InputEventScreenTouch.new()
	cancel.index = 15
	cancel.position = Vector2.ZERO
	cancel.pressed = false
	cancel.canceled = true
	hud._input(cancel)
	_check(counts["released"] == 3, "Android cancellation releases the charged primary even outside its control")
	hud.set_role("builder")
	hud._begin_pointer(16, primary)
	var previous_aim: int = counts["aim"]
	_drag(16, primary + Vector2(-80.0, -50.0))
	_check(counts["aim"] == previous_aim, "Builder drags do not generate archery aim events")
	hud._end_pointer(16)


func _test_mouse_aim() -> void:
	hud.set_role("archer")
	hud._suppress_mouse_until = 0
	var primary: Vector2 = hud._primary_center()
	var pressed_before: int = counts["pressed"]
	var released_before: int = counts["released"]
	var aim_before: int = counts["aim"]
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = primary
	press.pressed = true
	hud._input(press)
	var motion := InputEventMouseMotion.new()
	motion.position = primary + Vector2(-100.0, -120.0)
	hud._input(motion)
	press.pressed = false
	press.position = motion.position
	hud._input(press)
	_check(counts["pressed"] == pressed_before + 1 and counts["released"] == released_before + 1, "Desktop primary also charges and releases once")
	_check(counts["aim"] == aim_before + 1 and last_aim == motion.position, "Desktop held-primary movement uses the same viewport aim API")


func _test_secondary() -> void:
	var secondary: Vector2 = hud._secondary_center()
	_check(hud._action_at(secondary).is_empty(), "The archer has no invisible secondary-action target")
	hud.set_role("sword")
	_check(hud._begin_pointer(21, secondary), "The sword character can independently hold its shield")
	_check(counts["secondary"] == 1, "Acquiring the secondary control requests one guard action")
	hud._begin_pointer(22, secondary)
	hud._end_pointer(22)
	_check(counts["secondary"] == 1 and counts["secondary_release"] == 0, "A second finger cannot restart or release the guard")
	hud._begin_pointer(23, hud._primary_center())
	var released_before: int = counts["released"]
	hud._end_pointer(21)
	_check(counts["secondary_release"] == 1 and counts["released"] == released_before, "Releasing the guard does not release a separately held sword attack")
	hud.reset_touch()
	hud._begin_pointer(24, secondary)
	hud._notification(Control.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(counts["secondary_release"] == 2 and hud._owners.is_empty(), "Focus loss releases the shield and clears all ownership")
	hud.set_role("builder")
	_check(hud._action_at(secondary) == "secondary", "The builder shares the secondary circle for repair")
	hud._begin_pointer(25, secondary)
	hud.show_menu()
	_check(counts["secondary_release"] == 3, "Opening the menu releases a held repair action")
	_check(secondary.distance_to(hud._jump_center()) > 44.0 + 54.0, "The secondary circle does not overlap jump")
	_check(secondary.distance_to(hud._interact_center()) > 44.0 + 51.0, "The secondary circle does not overlap contextual interaction")
