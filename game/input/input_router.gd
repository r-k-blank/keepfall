class_name KFInputRouter
extends Node
## Merges keyboard, mouse and touch into one KFIntent per physics tick.
## PC: A/D run, W/S ladders and drop, Space jump, mouse aims and uses the
## selected item (drag to paint blocks), F uses it on the smart target,
## 1-5 or the wheel select items.

var pixel_view: KFPixelViewport
var ui: KFUIRoot
var _prev_jump: bool = false
var _mouse_down: bool = false
var _mouse_inside: bool = false
var _mouse_cells: Array[Vector2i] = []
var _last_mouse_cell: Vector2i = Vector2i.ZERO
var _pending_slot: int = -1
var _wheel: int = 0


func setup(view: KFPixelViewport, ui_root: KFUIRoot) -> void:
	pixel_view = view
	ui = ui_root
	ui.hotbar.slot_pressed.connect(_on_slot_pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse_inside = false
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		_mouse_inside = true


func _unhandled_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null:
		_mouse_inside = true
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				_mouse_down = button.pressed
				if button.pressed:
					_last_mouse_cell = _mouse_cell()
					_mouse_cells.append(_last_mouse_cell)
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
		if key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_9:
			_pending_slot = key.physical_keycode - KEY_1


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

	var touch: KFTouchControls = ui.touch
	if touch.visible:
		var r: KFTouchRouter = touch.router
		it.move = (it.move + r.joy_vector).limit_length(1.0)
		it.aim = r.joy_vector
		if r.take_jump_pressed():
			it.jump_pressed = true
		it.jump_held = it.jump_held or r.jump_held
		if r.action_held:
			it.use_held = true
		if r.world_active():
			it.use_held = true
			it.has_target = true
			it.target_cell = touch.world_cell()
		it.line_cells.append_array(touch.take_line_cells())
		var slot: int = r.take_selected()
		if slot >= 0:
			_pending_slot = slot
	elif _mouse_inside and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		it.has_target = true
		it.target_cell = _mouse_cell()
		it.use_held = _mouse_down
		it.line_cells.append_array(_mouse_cells)
	_mouse_cells.clear()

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


func _mouse_cell() -> Vector2i:
	var screen: Vector2 = get_viewport().get_mouse_position()
	return KFWorldGrid.cell_at(pixel_view.screen_to_world(screen))


func _on_slot_pressed(index: int) -> void:
	_pending_slot = index
