extends KFTestCase
## Touch ownership: every finger has one owner from press to release, and
## touches that start on controls never reach the world.

const SIZE: Vector2 = Vector2(493, 240)


func _router() -> KFTouchRouter:
	var r: KFTouchRouter = KFTouchRouter.new()
	r.ui_size = SIZE
	r.slot_count = 5
	return r


func test_hotbar_tap_selects_and_never_reaches_world() -> void:
	var r: KFTouchRouter = _router()
	var slot: Rect2 = KFHotbar.slot_rects(SIZE, 5)[2]
	eq(r.press(0, slot.get_center()), KFTouchRouter.Owner.HOTBAR, "tap on a slot")
	eq(r.take_selected(), 2, "slot 3 selected")
	check(not r.world_active(), "no world touch from the hotbar")
	r.drag(0, Vector2(300, 60))
	check(not r.world_active(), "dragging off the hotbar still is not a world touch")


func test_buttons_hold_and_release() -> void:
	var r: KFTouchRouter = _router()
	eq(r.press(1, r.action_center()), KFTouchRouter.Owner.ACTION, "action button")
	check(r.action_held, "action held while pressed")
	eq(r.press(2, r.jump_center() + Vector2(10, 0)), KFTouchRouter.Owner.JUMP, "jump has a forgiving hit area")
	check(r.take_jump_pressed() and not r.take_jump_pressed(), "jump press is reported once")
	r.release(1)
	r.release(2)
	check(not r.action_held and not r.jump_held, "released")


func test_floating_joystick_follows_the_finger() -> void:
	var r: KFTouchRouter = _router()
	var start: Vector2 = Vector2(60, 180)
	eq(r.press(3, start), KFTouchRouter.Owner.JOYSTICK, "touch in the lower-left zone")
	r.drag(3, start + Vector2(40, 0))
	check(r.joy_vector.x > 0.99 and absf(r.joy_vector.y) < 0.01, "full right deflection")
	check(r.joy_center.distance_to(start + Vector2(40, 0)) <= KFTouchRouter.JOY_RADIUS + 0.01, "base trails the finger")
	r.release(3)
	eq(r.joy_vector, Vector2.ZERO, "released joystick is centred")


func test_world_touch_and_simultaneous_controls() -> void:
	var r: KFTouchRouter = _router()
	r.press(0, Vector2(60, 180))
	eq(r.press(1, Vector2(300, 80)), KFTouchRouter.Owner.WORLD, "touch on the map")
	check(r.world_active(), "world touch active while moving")
	eq(r.press(2, Vector2(250, 60)), KFTouchRouter.Owner.NONE, "only one finger drives the world")
	r.release(1)
	check(not r.world_active(), "world touch ends on release")
	r.cancel_all()
	eq(r.joy_vector, Vector2.ZERO, "cancel clears the joystick")


func test_left_handed_layout_mirrors_the_controls() -> void:
	var r: KFTouchRouter = _router()
	r.mirrored = true
	check(r.action_center().x < SIZE.x * 0.5, "the action button moves left")
	check(r.joystick_rest().x > SIZE.x * 0.5, "the joystick moves right")
	eq(r.press(1, r.action_center()), KFTouchRouter.Owner.ACTION, "the mirrored action button works")
	eq(r.press(2, Vector2(SIZE.x - 60, 180)), KFTouchRouter.Owner.JOYSTICK, "the joystick zone is on the right")


func test_line_cells_are_contiguous() -> void:
	var cells: Array[Vector2i] = KFTouchControls.cells_between(Vector2i(0, 0), Vector2i(5, 2))
	eq(cells.back(), Vector2i(5, 2), "ends at the target")
	var prev: Vector2i = Vector2i(0, 0)
	var contiguous: bool = true
	for c: Vector2i in cells:
		contiguous = contiguous and absi(c.x - prev.x) <= 1 and absi(c.y - prev.y) <= 1
		prev = c
	check(contiguous, "no gaps between consecutive cells")
	eq(KFTouchControls.cells_between(Vector2i(3, 3), Vector2i(3, 3)).size(), 0, "same cell adds nothing")
