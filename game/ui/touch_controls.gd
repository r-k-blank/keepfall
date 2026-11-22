class_name KFTouchControls
extends Control
## Draws the touch controls and feeds raw multi-touch events to KFTouchRouter.
## World touches are converted to cells; a placement drag records every cell
## crossed (Bresenham), so fast swipes still build continuous lines.
## Dragging from the action button aims (bow, bomb).

const UI_DIR: String = "res://game/assets/generated/ui/"

var router: KFTouchRouter = KFTouchRouter.new()
var pixel_view: KFPixelViewport
var terrain_texture: Texture2D
var player: KFPlayerSim
var gameplay_visible: bool = true
## Kind of the siege engine the player crews, or -1.
var crewed_kind: int = -1
var _line_cells: Array[Vector2i] = []
var _last_cell: Vector2i = Vector2i.ZERO
var _tex: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key: String in ["btn_action", "btn_small", "btn_tiny", "joy_base", "joy_knob", "icon_jump", "icon_pick",
			"icon_sword", "icon_bow", "icon_bomb", "icon_shield", "icon_dagger", "icon_hammer", "icon_rush",
			"icon_rope", "icon_scaffold", "icon_bp_tower", "icon_bp_gate", "icon_bp_wall",
			"icon_catapult", "icon_ballista", "icon_ram", "icon_hand"]:
		_tex[key] = load(UI_DIR + key + ".png")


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
			router.release_at(touch.index, p)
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


func world_point() -> Vector2:
	return pixel_view.screen_to_world(router.world_pos * scale_factor())


func world_cell() -> Vector2i:
	return KFWorldGrid.cell_at(world_point())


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


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if not gameplay_visible or player == null:
		return
	var base_center: Vector2 = router.joy_center if router.joystick_active() else router.joystick_rest()
	var base_alpha: float = 1.0 if router.joystick_active() else 0.55
	_center(_tex["joy_base"], base_center, Color(1, 1, 1, base_alpha))
	_center(_tex["joy_knob"], base_center + router.joy_vector * KFTouchRouter.JOY_RADIUS, Color(1, 1, 1, base_alpha))

	var action: Vector2 = router.action_center()
	_center(_tex["btn_action"], action, Color(1.25, 1.2, 1.0) if router.action_held else Color.WHITE)
	_draw_action_icon(action)
	if router.action_held and router.action_aim != Vector2.ZERO:
		for i: int in range(1, 4):
			draw_rect(Rect2((action + router.action_aim * (KFTouchRouter.ACTION_RADIUS + i * 5.0)).round(), Vector2(2, 2)), Color(1, 1, 1, 0.9 - i * 0.2))
	if crewed_kind >= 0 and player.charge > 0.0:
		_arc(action, KFTouchRouter.ACTION_RADIUS + 2.0, clampf(player.charge, 0.0, 1.0), Color(1.0, 0.85, 0.35))
	elif player.charging:
		var full: float = KFCombat.POWER_CHARGE if player.cls == KFClasses.KNIGHT else KFCombat.BOW_STAGE_TIMES[1]
		_arc(action, KFTouchRouter.ACTION_RADIUS + 2.0, clampf(player.charge / full, 0.0, 1.0), Color(1.0, 0.85, 0.35))

	var jump: Vector2 = router.jump_center()
	_center(_tex["btn_small"], jump, Color(1.25, 1.2, 1.0) if router.jump_held else Color.WHITE)
	_center(_tex["icon_jump"], jump)

	if router.has_interact:
		var use_at: Vector2 = router.interact_center()
		var glow: float = 1.0 + 0.2 * sin(Time.get_ticks_msec() / 180.0)
		_center(_tex["btn_small"], use_at, Color(glow, glow, 0.85))
		_center(_tex["icon_hand"], use_at)
	if crewed_kind >= 0:
		return
	if router.has_secondary:
		var sec: Vector2 = router.secondary_center()
		_center(_tex["btn_small"], sec, Color(1.25, 1.2, 1.0) if router.secondary_held else Color.WHITE)
		_center(_tex[["icon_shield", "icon_dagger", "icon_hammer"][player.cls]], sec)

	if router.has_special:
		var sp: Vector2 = router.special_center()
		var ready: bool = player.special_cd <= 0.0
		_center(_tex["btn_tiny"], sp, Color.WHITE if ready else Color(0.6, 0.6, 0.65))
		_center(_tex[["icon_rush", "icon_rope", "icon_scaffold"][player.cls]], sp, Color.WHITE if ready else Color(0.5, 0.5, 0.55))
		if not ready:
			var frac: float = 1.0 - player.special_cd / KFClasses.SPECIAL_COOLDOWN[player.cls]
			_arc(sp, KFTouchRouter.SPECIAL_RADIUS + 1.0, frac, Color(0.75, 0.9, 1.0))


func _draw_action_icon(center: Vector2) -> void:
	if crewed_kind >= 0:
		_center(_tex[KFHotbar.MACHINE_ICONS[crewed_kind]], center)
		return
	var item: int = player.current_item()
	match item:
		KFItems.SWORD:
			_center(_tex["icon_sword"], center)
		KFItems.BOW:
			_center(_tex["icon_bow"], center)
		KFItems.BOMB:
			_center(_tex["icon_bomb"], center)
		_:
			KFHotbar.draw_item_icon(self, item, center, terrain_texture, _tex)


func _center(tex: Texture2D, at: Vector2, tint: Color = Color.WHITE) -> void:
	draw_texture(tex, (at - tex.get_size() * 0.5).round(), tint)


func _arc(center: Vector2, radius: float, frac: float, color: Color) -> void:
	if frac <= 0.0:
		return
	draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * frac, 32, color, 2.0)
