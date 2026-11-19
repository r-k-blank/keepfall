class_name KFTouchControls
extends Control
## Draws the touch controls and feeds raw multi-touch events to KFTouchRouter.
## World touches are converted to cells; a placement drag records every cell
## crossed (Bresenham), so fast swipes still build continuous lines.

const UI_DIR: String = "res://game/assets/generated/ui/"

var router: KFTouchRouter = KFTouchRouter.new()
var pixel_view: KFPixelViewport
var terrain_texture: Texture2D
var item: int = KFPlayerSim.TOOL_PICKAXE
var _line_cells: Array[Vector2i] = []
var _last_cell: Vector2i = Vector2i.ZERO
var _btn_action: Texture2D
var _btn_small: Texture2D
var _joy_base: Texture2D
var _joy_knob: Texture2D
var _icon_jump: Texture2D
var _icon_pick: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_action = load(UI_DIR + "btn_action.png")
	_btn_small = load(UI_DIR + "btn_small.png")
	_joy_base = load(UI_DIR + "joy_base.png")
	_joy_knob = load(UI_DIR + "joy_knob.png")
	_icon_jump = load(UI_DIR + "icon_jump.png")
	_icon_pick = load(UI_DIR + "icon_pick.png")


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		var p: Vector2 = touch.position / scale_factor()
		if touch.pressed:
			if router.press(touch.index, p) == KFTouchRouter.Owner.WORLD:
				_last_cell = world_cell()
				_line_cells.append(_last_cell)
		else:
			router.release(touch.index)
		get_viewport().set_input_as_handled()
		queue_redraw()
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		router.drag(drag.index, drag.position / scale_factor())
		if drag.index == router.world_index:
			var cell: Vector2i = world_cell()
			if cell != _last_cell:
				for c: Vector2i in cells_between(_last_cell, cell):
					_line_cells.append(c)
				_last_cell = cell
		get_viewport().set_input_as_handled()
		queue_redraw()


func scale_factor() -> float:
	return float(pixel_view.pixel_scale) if pixel_view != null else 1.0


func world_cell() -> Vector2i:
	var screen: Vector2 = router.world_pos * scale_factor()
	return KFWorldGrid.cell_at(pixel_view.screen_to_world(screen))


func take_line_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = _line_cells
	_line_cells = []
	return out


func cancel_all() -> void:
	router.cancel_all()
	_line_cells.clear()
	queue_redraw()


## Cells on the line from `a` (excluded) to `b` (included).
static func cells_between(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	var c: Vector2i = a
	while c != b:
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			c.x += sx
		if e2 <= dx:
			err += dx
			c.y += sy
		out.append(c)
	return out


func _draw() -> void:
	var base_center: Vector2 = router.joy_center if router.joystick_active() else router.joystick_rest()
	var base_alpha: float = 1.0 if router.joystick_active() else 0.55
	draw_texture(_joy_base, (base_center - _joy_base.get_size() * 0.5).round(), Color(1, 1, 1, base_alpha))
	var knob: Vector2 = base_center + router.joy_vector * KFTouchRouter.JOY_RADIUS
	draw_texture(_joy_knob, (knob - _joy_knob.get_size() * 0.5).round(), Color(1, 1, 1, base_alpha))

	var action: Vector2 = router.action_center()
	var pressed_tint: Color = Color(1.25, 1.2, 1.0) if router.action_held else Color.WHITE
	draw_texture(_btn_action, (action - _btn_action.get_size() * 0.5).round(), pressed_tint)
	KFHotbar.draw_item_icon(self, item, action, terrain_texture, _icon_pick)

	var jump: Vector2 = router.jump_center()
	draw_texture(_btn_small, (jump - _btn_small.get_size() * 0.5).round(), Color(1.25, 1.2, 1.0) if router.jump_held else Color.WHITE)
	draw_texture(_icon_jump, (jump - _icon_jump.get_size() * 0.5).round())
