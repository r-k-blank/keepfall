class_name KFInputRouter
extends Node
## Merges keyboard, mouse and touch into one KFIntent per physics tick.
## PC: A/D run, W/S ladders and drop, Space jump, left mouse = primary
## (sword charge, bow draw, dig, place), right mouse = secondary (shield,
## dagger, hammer), E or Q = special, F = smart use, 1-9 or the wheel select
## items, Tab flips the hotbar page, R crews a siege engine. The mouse aims
## the bow, bombs and engines.
## Touch: joystick, action button (drag from it to aim), secondary, special,
## jump, hotbar and touches on the world (Builder target, Archer aim point).
## Gamepad: left stick moves, right stick aims, A jump, X/RT primary,
## B/LT secondary, Y special, LB/RB previous/next item.

var pixel_view: KFPixelViewport
var ui: KFUIRoot
var _prev_jump: bool = false
var _prev_special: bool = false
var _mouse_down: bool = false
var _mouse_pressed: bool = false
var _right_down: bool = false
var _mouse_inside: bool = false
var _mouse_cells: Array[Vector2i] = []
var _last_mouse_cell: Vector2i = Vector2i.ZERO
var _last_world_cell: Vector2i = Vector2i.ZERO
var _pending_slot: int = -1
var _wheel: int = 0
var _interact: bool = false
var _prev_pad_use: bool = false
var _prev_pad_jump: bool = false
var _prev_pad_special: bool = false
var _prev_pad_shoulder: int = 0


func setup(view: KFPixelViewport, ui_root: KFUIRoot) -> void:
	pixel_view = view
	ui = ui_root
	ui.hotbar.slot_pressed.connect(_on_slot_pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse_inside = false
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		_mouse_inside = true


func reset() -> void:
	_mouse_down = false
	_right_down = false
	_mouse_pressed = false
	_mouse_cells.clear()
	_pending_slot = -1


func _unhandled_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null:
		_mouse_inside = true
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				_mouse_down = button.pressed
				if button.pressed:
					_mouse_pressed = true
					_last_mouse_cell = _mouse_cell()
					_mouse_cells.append(_last_mouse_cell)
			MOUSE_BUTTON_RIGHT:
				_right_down = button.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if button.pressed:
					_wheel -= 1
			MOUSE_BUTTON_WHEEL_DOWN:
				if button.pressed:
					_wheel += 1
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		_mouse_inside = true
		if _mouse_down:
			var cell: Vector2i = _mouse_cell()
			if cell != _last_mouse_cell:
				_mouse_cells.append_array(KFTouchControls.cells_between(_last_mouse_cell, cell))
				_last_mouse_cell = cell
		return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_8:
			_pending_slot = ui.touch.router.page * KFHotbar.PAGE + key.physical_keycode - KEY_1
		elif key.physical_keycode == KEY_TAB:
			ui.touch.router.next_page()
		elif key.physical_keycode == KEY_R:
			_interact = true


func build_intent(player: KFPlayerSim) -> KFIntent:
	var it: KFIntent = KFIntent.new()
	var right: bool = Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
	var left: bool = Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
	var down: bool = Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	var up: bool = Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	it.move = Vector2(float(right) - float(left), float(down) - float(up))
	it.aim = it.move
	var jump: bool = Input.is_physical_key_pressed(KEY_SPACE)
	it.jump_held = jump
	it.jump_pressed = jump and not _prev_jump
	_prev_jump = jump
	var special: bool = Input.is_physical_key_pressed(KEY_E) or Input.is_physical_key_pressed(KEY_Q)
	it.special_pressed = special and not _prev_special
	_prev_special = special
	var item: int = player.current_item()
	var blueprint: bool = KFItems.is_blueprint(item)
	it.interact = _interact
	_interact = false
	_pad_intent(it, player)

	var touch: KFTouchControls = ui.touch
	if touch.visible:
		_touch_intent(it, player, touch, blueprint)
	elif _mouse_inside and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		var mouse_world: Vector2 = pixel_view.screen_to_world(get_viewport().get_mouse_position())
		it.use_held = _mouse_down
		it.secondary_held = _right_down
		if player.machine >= 0:
			it.aim = (mouse_world - player.chest()).normalized()
		elif player.cls == KFClasses.BUILDER:
			it.has_target = true
			it.target_cell = KFWorldGrid.cell_at(mouse_world)
			it.line_cells.append_array(_mouse_cells)
			if blueprint and _mouse_pressed:
				it.place_blueprint = true
				it.blueprint_cell = it.target_cell
				it.use_held = false
		else:
			it.aim = (mouse_world - player.chest()).normalized()
	_mouse_cells.clear()
	_mouse_pressed = false

	if Input.is_physical_key_pressed(KEY_F):
		it.use_held = true
		it.has_target = false
		it.line_cells.clear()
	if _wheel != 0:
		_pending_slot = posmod(player.selected + _wheel, player.hotbar.size())
		_wheel = 0
	it.select_slot = _pending_slot
	_pending_slot = -1
	return it


func _touch_intent(it: KFIntent, player: KFPlayerSim, touch: KFTouchControls, blueprint: bool) -> void:
	var r: KFTouchRouter = touch.router
	it.move = (it.move + r.joy_vector).limit_length(1.0)
	it.aim = r.joy_vector
	if r.take_jump_pressed():
		it.jump_pressed = true
	if r.take_special_pressed():
		it.special_pressed = true
	if r.take_interact_pressed():
		it.interact = true
	it.jump_held = it.jump_held or r.jump_held
	it.secondary_held = r.secondary_held
	if r.action_held:
		it.use_held = true
		if r.action_aim != Vector2.ZERO and (player.cls != KFClasses.BUILDER or player.machine >= 0):
			it.aim = Vector2(r.action_aim.x, r.action_aim.y)
	var released: bool = r.take_world_released()
	if r.world_active():
		var cell: Vector2i = touch.world_cell()
		_last_world_cell = cell
		match player.cls if player.machine < 0 else KFClasses.ARCHER:
			KFClasses.BUILDER:
				it.has_target = true
				it.target_cell = cell
				it.use_held = not blueprint
			KFClasses.ARCHER:
				it.use_held = true
				it.aim = (touch.world_point() - player.chest()).normalized()
			_:
				it.use_held = true
	elif released and blueprint and player.cls == KFClasses.BUILDER:
		it.place_blueprint = true
		it.blueprint_cell = _last_world_cell
	if player.cls == KFClasses.BUILDER and not blueprint:
		it.line_cells.append_array(touch.take_line_cells())
	else:
		touch.take_line_cells()
	var slot: int = r.take_selected()
	if slot >= 0:
		_pending_slot = slot


## Merges the first connected gamepad, if any, into the intent.
func _pad_intent(it: KFIntent, player: KFPlayerSim) -> void:
	var pads: Array[int] = Input.get_connected_joypads()
	if pads.is_empty():
		return
	var pad: int = pads[0]
	var stick: Vector2 = Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
	if Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT):
		stick.x = -1.0
	if Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT):
		stick.x = 1.0
	if Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP):
		stick.y = -1.0
	if Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_DOWN):
		stick.y = 1.0
	if stick.length() > 0.25:
		it.move = (it.move + stick).limit_length(1.0)
		it.aim = it.move
	var aim: Vector2 = Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
	if aim.length() > 0.4:
		it.aim = aim.normalized()
	var jump: bool = Input.is_joy_button_pressed(pad, JOY_BUTTON_A)
	it.jump_held = it.jump_held or jump
	it.jump_pressed = it.jump_pressed or (jump and not _prev_pad_jump)
	_prev_pad_jump = jump
	if Input.is_joy_button_pressed(pad, JOY_BUTTON_X) or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.5:
		it.use_held = true
	if Input.is_joy_button_pressed(pad, JOY_BUTTON_B) or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) > 0.5:
		it.secondary_held = true
	var special: bool = Input.is_joy_button_pressed(pad, JOY_BUTTON_Y)
	it.special_pressed = it.special_pressed or (special and not _prev_pad_special)
	_prev_pad_special = special
	var use: bool = Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_STICK)
	it.interact = it.interact or (use and not _prev_pad_use)
	_prev_pad_use = use
	var shoulder: int = int(Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER)) - int(Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER))
	if shoulder != 0 and shoulder != _prev_pad_shoulder:
		_pending_slot = posmod(player.selected + shoulder, player.hotbar.size())
	_prev_pad_shoulder = shoulder


func _mouse_cell() -> Vector2i:
	var screen: Vector2 = get_viewport().get_mouse_position()
	return KFWorldGrid.cell_at(pixel_view.screen_to_world(screen))


func _on_slot_pressed(index: int) -> void:
	_pending_slot = index
