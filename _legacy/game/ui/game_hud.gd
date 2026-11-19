extends Control
class_name PAGameHUD

## Full-screen, texture-independent mobile HUD. World touches remain unhandled
## unless a finger starts in one of the HUD's owned controls. A target touch and
## the separate confirmation button can therefore be used simultaneously.

signal new_world(seed_text: String)
signal move_input(value: float)
signal jump_requested
signal jump_released
signal drop_requested
signal drop_released
signal primary_requested
signal primary_released
signal secondary_requested
signal secondary_released
signal aim_changed(screen_point: Vector2)
signal interact_requested
signal class_changed(role: String)
signal mode_changed(mode: String)
signal piece_changed(kind: int)
signal save_requested
signal load_requested
signal pause_requested

const INK := Color("172a30")
const DARK := Color("101c24")
const PAPER := Color("eee1bd")
const MUTED := Color("a6b9ad")
const COPPER := Color("cb9859")
const TEAL := Color("68c7b5")
const PIECES: Array[int] = [4, 5, 6, 7]
const PIECE_NAMES: Array[String] = ["Bloc", "Podeț", "Scară", "Baricadă"]
const ROLES: Array[String] = ["builder", "sword", "archer"]
const ROLE_NAMES: Dictionary = {"builder": "Constructor", "sword": "Spadasin", "archer": "Arcaș"}
const ROLE_HINTS: Dictionary = {
	"builder": "Construiește podețe și scări. Sapă o altă trecere.",
	"sword": "Lovește cu sabia. Ține SCUT pentru apărare.",
	"archer": "Ține ARC, glisează pentru țintire și eliberează.",
}

var touch_move: float = 0.0
## Release callbacks can distinguish cancellation from a deliberate bow shot.
var releasing_canceled: bool = false
## Can be forced on desktop to inspect the Android layout without a device.
var touch_profile: bool = OS.has_feature("mobile"):
	set(value):
		touch_profile = value
		if is_node_ready():
			_apply_profile()
			_layout()
var menu_visible: bool:
	get:
		return _menu_visible
var _status: Dictionary = {
	"wood": 60, "stone": 24, "health": 100, "seed": "MOARA-2026",
	"objective": "Explorează moara și găsește vana.",
	"message": "", "placement_reason": "",
	"mode": "explore", "gate_progress": 0.0,
	"selected_piece": 4, "can_interact": false,
	"can_drop": false, "can_descend": false,
	"role": "builder", "arrow_charge": 0.0, "aiming": false,
}
var _mode: String = "explore"
var _role: String = "builder"
var _selected_piece: int = 4
var _menu_visible: bool = true
var _menu: Control
var _menu_card: PanelContainer
var _seed_input: LineEdit
var _menu_feedback: Label
var _menu_hint: Label
var _top_blocker: Control
var _top_buttons: HBoxContainer
var _role_button: Button
var _mode_panel: PanelContainer
var _piece_panel: PanelContainer
var _mode_buttons: Dictionary = {}
var _piece_buttons: Dictionary = {}
var _role_buttons: Dictionary = {}
var _owners: Dictionary = {}
var _joystick_id: int = -1
var _joystick_offset: float = 0.0
var _message_timer: float = 0.0
var _suppress_mouse_until: int = 0
var _gui_mouse_owner: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_game_controls()
	_build_menu()
	_apply_profile()
	resized.connect(_layout)
	_layout()
	show_menu()


func _process(delta: float) -> void:
	if _message_timer > 0.0:
		_message_timer = maxf(0.0, _message_timer - delta)
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		reset_touch()


func _style(background: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = border
	box.border_width_left = 1
	box.border_width_top = 1
	box.border_width_right = 1
	box.border_width_bottom = 1
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	box.content_margin_left = 13.0
	box.content_margin_right = 13.0
	box.content_margin_top = 9.0
	box.content_margin_bottom = 9.0
	return box


func _button(label: String, minimum: Vector2 = Vector2(86.0, 44.0)) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = minimum
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", DARK)
	button.add_theme_stylebox_override("normal", _style(INK, Color("45616a")))
	button.add_theme_stylebox_override("hover", _style(Color("29434a"), COPPER))
	button.add_theme_stylebox_override("pressed", _style(TEAL, TEAL))
	button.add_theme_stylebox_override("focus", _style(INK, COPPER))
	return button


func _build_game_controls() -> void:
	# This otherwise empty Control stops touches in the top information strip
	# from leaking into the world's placement target selection.
	_top_blocker = Control.new()
	_top_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_top_blocker)
	_top_buttons = HBoxContainer.new()
	_top_buttons.add_theme_constant_override("separation", 8)
	_top_blocker.add_child(_top_buttons)
	_role_button = _button("Constructor ▾", Vector2(146.0, 40.0))
	_role_button.tooltip_text = "Schimbă personajul: constructor / spadasin / arcaș (Tab)"
	_role_button.pressed.connect(_cycle_role)
	_top_buttons.add_child(_role_button)
	var save_button := _button("Salvează", Vector2(94.0, 40.0))
	save_button.pressed.connect(func() -> void: save_requested.emit())
	_top_buttons.add_child(save_button)
	var load_button := _button("Încarcă", Vector2(88.0, 40.0))
	load_button.pressed.connect(func() -> void: load_requested.emit())
	_top_buttons.add_child(load_button)
	var pause_button := _button("II", Vector2(48.0, 40.0))
	pause_button.tooltip_text = "Pauză / meniu (Esc)"
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	_top_buttons.add_child(pause_button)

	_mode_panel = PanelContainer.new()
	_mode_panel.add_theme_stylebox_override("panel", _style(Color(0.04, 0.09, 0.12, 0.93), Color("47646a")))
	add_child(_mode_panel)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 6)
	_mode_panel.add_child(modes)
	var labels: Array[String] = ["Explorare", "Construire", "Săpare"]
	var mode_values: Array[String] = ["explore", "build", "dig"]
	for index: int in range(mode_values.size()):
		var value: String = mode_values[index]
		var button := _button(labels[index], Vector2(118.0, 38.0))
		button.toggle_mode = true
		button.pressed.connect(_choose_mode.bind(value))
		modes.add_child(button)
		_mode_buttons[value] = button

	_piece_panel = PanelContainer.new()
	_piece_panel.add_theme_stylebox_override("panel", _style(Color(0.04, 0.09, 0.12, 0.93), Color("47646a")))
	add_child(_piece_panel)
	var pieces := HBoxContainer.new()
	pieces.add_theme_constant_override("separation", 5)
	_piece_panel.add_child(pieces)
	for index: int in range(PIECES.size()):
		var kind: int = PIECES[index]
		var button := _button(PIECE_NAMES[index], Vector2(88.0, 38.0))
		button.toggle_mode = true
		button.pressed.connect(_choose_piece.bind(kind))
		pieces.add_child(button)
		_piece_buttons[kind] = button
	set_mode(_mode)
	_update_piece_buttons()


func _build_menu() -> void:
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_menu)
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.065, 0.09, 0.94)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(shade)
	_menu_card = PanelContainer.new()
	_menu_card.add_theme_stylebox_override("panel", _style(Color("192e35"), COPPER, 12))
	_menu.add_child(_menu_card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	_menu_card.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var eyebrow := _label("PROTOTIP OFFLINE · LUMI DIN SEED", 14, TEAL)
	column.add_child(eyebrow)
	column.add_child(_label("Piatra și Apele", 34, PAPER))
	var intro := _label("Trei roluri. Apa deschide o altă trecere.", 18, MUTED)
	column.add_child(intro)
	column.add_child(_label("Personajul tău · îl poți schimba și în joc", 15, COPPER))
	var roles := HBoxContainer.new()
	roles.add_theme_constant_override("separation", 6)
	column.add_child(roles)
	for role: String in ["sword", "archer", "builder"]:
		var role_button := _button(String(ROLE_NAMES[role]), Vector2(142.0, 44.0))
		role_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		role_button.toggle_mode = true
		role_button.tooltip_text = String(ROLE_HINTS[role])
		role_button.pressed.connect(_choose_role.bind(role))
		roles.add_child(role_button)
		_role_buttons[role] = role_button
	_update_role_buttons()
	column.add_child(_label("Seed-ul lumii", 16, COPPER))
	_seed_input = LineEdit.new()
	_seed_input.text = "MOARA-2026"
	_seed_input.placeholder_text = "Nume sau număr pentru aceeași lume"
	_seed_input.max_length = 64
	_seed_input.custom_minimum_size = Vector2(0.0, 48.0)
	_seed_input.add_theme_font_size_override("font_size", 20)
	_seed_input.add_theme_color_override("font_color", PAPER)
	_seed_input.add_theme_stylebox_override("normal", _style(DARK, Color("4d6b70")))
	_seed_input.add_theme_stylebox_override("focus", _style(DARK, COPPER))
	_seed_input.text_submitted.connect(func(_value: String) -> void: _start_world())
	column.add_child(_seed_input)
	var start_button := _button("Generează lumea", Vector2(0.0, 52.0))
	start_button.pressed.connect(_start_world)
	column.add_child(start_button)
	var continue_button := _button("Continuă salvarea", Vector2(0.0, 48.0))
	continue_button.pressed.connect(func() -> void: load_requested.emit())
	column.add_child(continue_button)
	var resume_button := _button("Înapoi în joc", Vector2(0.0, 44.0))
	resume_button.name = "ResumeButton"
	resume_button.pressed.connect(func() -> void: pause_requested.emit())
	column.add_child(resume_button)
	_menu_hint = _label("", 14, MUTED)
	column.add_child(_menu_hint)
	_menu_feedback = _label("", 14, TEAL)
	_menu_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_menu_feedback)


func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _start_world() -> void:
	var seed_text: String = _seed_input.text.strip_edges()
	if seed_text.is_empty():
		seed_text = "MOARA-2026"
		_seed_input.text = seed_text
	new_world.emit(seed_text)


func _layout() -> void:
	if not is_instance_valid(_top_blocker):
		return
	var screen_size: Vector2 = size
	_top_blocker.position = Vector2.ZERO
	_top_blocker.size = Vector2(screen_size.x, _top_height())
	if touch_profile:
		_top_buttons.position = Vector2(maxf(12.0, screen_size.x - 524.0), 12.0)
		_top_buttons.size = Vector2(512.0, 84.0)
		var mode_offset: float = 224.0 if _role == "builder" and _mode == "build" else 110.0
		var mode_width: float = 504.0 if _role == "builder" else 266.0
		_mode_panel.position = Vector2((screen_size.x - mode_width) * 0.5, screen_size.y - mode_offset)
		_mode_panel.size = Vector2(mode_width, 102.0)
		_piece_panel.position = Vector2(screen_size.x * 0.5 - 252.0, screen_size.y - 110.0)
		_piece_panel.size = Vector2(504.0, 102.0)
	else:
		_top_buttons.position = Vector2(maxf(12.0, screen_size.x - 428.0), 10.0)
		_top_buttons.size = Vector2(412.0, 42.0)
		var mode_width: float = 406.0 if _role == "builder" else 220.0
		_mode_panel.position = Vector2((screen_size.x - mode_width) * 0.5, screen_size.y - 122.0)
		_mode_panel.size = Vector2(mode_width, 56.0)
		_piece_panel.position = Vector2(screen_size.x * 0.5 - 203.0, screen_size.y - 62.0)
		_piece_panel.size = Vector2(406.0, 56.0)
	if is_instance_valid(_menu_card):
		var card_width: float = minf(560.0, screen_size.x - 40.0)
		var minimum_height: float = _menu_card.get_combined_minimum_size().y
		var card_height: float = maxf(520.0, minimum_height)
		_menu_card.position = Vector2((screen_size.x - card_width) * 0.5, maxf(12.0, (screen_size.y - card_height) * 0.5))
		_menu_card.size = Vector2(card_width, card_height)
	queue_redraw()


func _top_height() -> float:
	return 138.0 if touch_profile else 91.0


func _apply_profile() -> void:
	for key: Variant in _mode_buttons.keys():
		var button: Button = _mode_buttons[key]
		button.custom_minimum_size = Vector2(150.0, 84.0) if touch_profile else Vector2(118.0, 38.0)
		button.add_theme_font_size_override("font_size", 18 if touch_profile else 17)
	for key: Variant in _piece_buttons.keys():
		var button: Button = _piece_buttons[key]
		button.custom_minimum_size = Vector2(113.0, 84.0) if touch_profile else Vector2(88.0, 38.0)
		button.add_theme_font_size_override("font_size", 18 if touch_profile else 17)
	for key: Variant in _role_buttons.keys():
		var button: Button = _role_buttons[key]
		button.custom_minimum_size = Vector2(142.0, 84.0 if touch_profile else 44.0)
		button.add_theme_font_size_override("font_size", 16)
	if is_instance_valid(_top_buttons):
		var desktop_sizes: Array[Vector2] = [Vector2(146.0, 40.0), Vector2(94.0, 40.0), Vector2(88.0, 40.0), Vector2(48.0, 40.0)]
		var mobile_sizes: Array[Vector2] = [Vector2(160.0, 84.0), Vector2(120.0, 84.0), Vector2(120.0, 84.0), Vector2(88.0, 84.0)]
		for index: int in range(_top_buttons.get_child_count()):
			var button: Button = _top_buttons.get_child(index) as Button
			button.custom_minimum_size = mobile_sizes[index] if touch_profile else desktop_sizes[index]
	if is_instance_valid(_menu_hint):
		_menu_hint.text = "Joystick: deplasare · SARI: salt · E: mecanisme\nConstructor: alegi celula, apoi confirmi.\nArcaș: ții ARC, țintești și eliberezi." if touch_profile else "A/D: deplasare · Spațiu: sari · E: mecanisme\nTab: schimbă rolul · F: acțiune · B/X: unelte\nArcaș: ține atacul, țintește și eliberează."


func set_status(data: Dictionary) -> void:
	var previous_message: String = String(_status.get("message", ""))
	for key: Variant in data.keys():
		_status[key] = data[key]
	if data.has("role"):
		set_role(String(data["role"]))
	if data.has("mode"):
		set_mode(String(data["mode"]))
	if data.has("selected_piece"):
		_selected_piece = int(data["selected_piece"])
		_update_piece_buttons()
	if data.has("message"):
		var message: String = String(data["message"])
		if message.is_empty():
			_message_timer = 0.0
		elif message != previous_message:
			_message_timer = 5.0
		if is_instance_valid(_menu_feedback):
			_menu_feedback.text = message
	queue_redraw()


func set_mode(mode: String) -> void:
	if mode not in ["explore", "build", "dig"]:
		return
	_mode = mode
	_status["mode"] = mode
	for key: Variant in _mode_buttons.keys():
		var button: Button = _mode_buttons[key]
		button.set_pressed_no_signal(String(key) == mode)
	if is_instance_valid(_piece_panel):
		_piece_panel.visible = not _menu_visible and _role == "builder" and mode == "build"
	if is_node_ready():
		_layout()
	queue_redraw()


func _choose_mode(mode: String) -> void:
	if _role != "builder" and mode != "explore":
		return
	set_mode(mode)
	mode_changed.emit(mode)


## Presentation follows the controller's role without issuing a second change.
## The controller remains responsible for the role's permitted action mode.
func set_role(role: String) -> void:
	if role not in ROLES:
		return
	if role != _role:
		reset_touch()
	_role = role
	_status["role"] = role
	_update_role_buttons()
	for key: Variant in _mode_buttons.keys():
		var button: Button = _mode_buttons[key]
		button.visible = role == "builder" or String(key) == "explore"
	var explore_button: Button = _mode_buttons.get("explore") as Button
	if is_instance_valid(explore_button):
		explore_button.text = "Explorare" if role == "builder" else ("Luptă cu sabia" if role == "sword" else "Arc și săgeți")
	if is_instance_valid(_piece_panel):
		_piece_panel.visible = not _menu_visible and role == "builder" and _mode == "build"
	if is_node_ready():
		_layout()
	queue_redraw()


func _choose_role(role: String) -> void:
	if role not in ROLES:
		return
	set_role(role)
	class_changed.emit(role)


func _cycle_role() -> void:
	_choose_role(ROLES[(ROLES.find(_role) + 1) % ROLES.size()])


func _update_role_buttons() -> void:
	for key: Variant in _role_buttons.keys():
		var button: Button = _role_buttons[key]
		button.set_pressed_no_signal(String(key) == _role)
	if is_instance_valid(_role_button):
		_role_button.text = String(ROLE_NAMES[_role]) + " ▾"


func _choose_piece(kind: int) -> void:
	_selected_piece = kind
	_status["selected_piece"] = kind
	_update_piece_buttons()
	piece_changed.emit(kind)


func _update_piece_buttons() -> void:
	for key: Variant in _piece_buttons.keys():
		var button: Button = _piece_buttons[key]
		button.set_pressed_no_signal(int(key) == _selected_piece)


func show_menu() -> void:
	_menu_visible = true
	reset_touch()
	if is_instance_valid(_menu):
		_menu.show()
	if is_instance_valid(_top_blocker):
		_top_blocker.hide()
	if is_instance_valid(_mode_panel):
		_mode_panel.hide()
	if is_instance_valid(_piece_panel):
		_piece_panel.hide()
	_layout()
	queue_redraw()


func hide_menu() -> void:
	_menu_visible = false
	reset_touch()
	if is_instance_valid(_menu):
		_menu.hide()
	if is_instance_valid(_top_blocker):
		_top_blocker.show()
	if is_instance_valid(_mode_panel):
		_mode_panel.show()
	if is_instance_valid(_piece_panel):
		_piece_panel.visible = _role == "builder" and _mode == "build"
	queue_redraw()


func reset_touch() -> void:
	var previous_canceled: bool = releasing_canceled
	releasing_canceled = true
	if "jump" in _owners.values():
		jump_released.emit()
	if "primary" in _owners.values():
		primary_released.emit()
	if "secondary" in _owners.values():
		secondary_released.emit()
	if "drop" in _owners.values():
		drop_released.emit()
	releasing_canceled = previous_canceled
	_owners.clear()
	_gui_mouse_owner = false
	_joystick_id = -1
	_joystick_offset = 0.0
	touch_move = 0.0
	move_input.emit(0.0)
	queue_redraw()


func _local_point(screen_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_position


func _joystick_center() -> Vector2:
	return Vector2(113.0, size.y - 102.0)


func _primary_center() -> Vector2:
	return Vector2(size.x - 108.0, size.y - 104.0)


func _jump_center() -> Vector2:
	return Vector2(size.x - 252.0, size.y - 87.0)


func _secondary_center() -> Vector2:
	return Vector2(size.x - 252.0, size.y - 230.0)


func _drop_center() -> Vector2:
	return Vector2(size.x - 252.0, size.y - 350.0)


func _drop_visible() -> bool:
	return bool(_status.get("can_drop", false)) or bool(_status.get("can_descend", false))


func _interact_center() -> Vector2:
	return Vector2(size.x - 112.0, size.y - 249.0)


func _point_in_gui(point: Vector2) -> bool:
	if point.y < _top_height():
		return true
	if is_instance_valid(_mode_panel) and _mode_panel.visible:
		if Rect2(_mode_panel.position, _mode_panel.size).has_point(point):
			return true
	if is_instance_valid(_piece_panel) and _piece_panel.visible:
		if Rect2(_piece_panel.position, _piece_panel.size).has_point(point):
			return true
	return false


func _action_at(point: Vector2) -> String:
	if _point_in_gui(point):
		return ""
	if point.distance_to(_primary_center()) <= 65.0:
		return "primary"
	if point.distance_to(_jump_center()) <= 54.0:
		return "jump"
	if _drop_visible() and point.distance_to(_drop_center()) <= 44.0:
		return "drop"
	if _role != "archer" and point.distance_to(_secondary_center()) <= 44.0:
		return "secondary"
	if bool(_status.get("can_interact", false)) and point.distance_to(_interact_center()) <= 51.0:
		return "interact"
	if Rect2(Vector2(0.0, size.y - 200.0), Vector2(245.0, 200.0)).has_point(point):
		return "move"
	return ""


func _begin_pointer(pointer_id: int, point: Vector2) -> bool:
	var action: String = _action_at(point)
	if action.is_empty():
		return false
	if _owners.has(pointer_id):
		return true
	if action == "move" and _joystick_id != -1:
		_owners[pointer_id] = "blocked"
		return true
	if action in ["primary", "secondary", "drop"] and action in _owners.values():
		_owners[pointer_id] = "blocked"
		return true
	_owners[pointer_id] = action
	match action:
		"move":
			_joystick_id = pointer_id
			_move_pointer(point)
		"jump":
			jump_requested.emit()
		"drop":
			drop_requested.emit()
		"primary":
			primary_requested.emit()
		"secondary":
			secondary_requested.emit()
		"interact":
			interact_requested.emit()
	queue_redraw()
	return true


func _move_pointer(point: Vector2) -> void:
	_joystick_offset = clampf(point.x - _joystick_center().x, -58.0, 58.0)
	touch_move = _joystick_offset / 58.0
	if absf(touch_move) < 0.12:
		touch_move = 0.0
	move_input.emit(touch_move)
	queue_redraw()


func _end_pointer(pointer_id: int, canceled: bool = false) -> bool:
	if not _owners.has(pointer_id):
		return false
	var previous_canceled: bool = releasing_canceled
	releasing_canceled = previous_canceled or canceled
	if str(_owners[pointer_id]) == "jump":
		jump_released.emit()
	elif str(_owners[pointer_id]) == "primary":
		primary_released.emit()
	elif str(_owners[pointer_id]) == "secondary":
		secondary_released.emit()
	elif str(_owners[pointer_id]) == "drop":
		drop_released.emit()
	releasing_canceled = previous_canceled
	if pointer_id == _joystick_id:
		_joystick_id = -1
		_joystick_offset = 0.0
		touch_move = 0.0
		move_input.emit(0.0)
	_owners.erase(pointer_id)
	queue_redraw()
	return true


func _input(event: InputEvent) -> void:
	if _menu_visible:
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		_suppress_mouse_until = Time.get_ticks_msec() + 700
		var handled: bool = false
		if touch.pressed and not touch.canceled:
			handled = _begin_pointer(touch.index, _local_point(touch.position))
		else:
			handled = _end_pointer(touch.index, touch.canceled)
		if handled:
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		_suppress_mouse_until = Time.get_ticks_msec() + 700
		if _owners.has(drag.index):
			if drag.index == _joystick_id:
				_move_pointer(_local_point(drag.position))
			elif _role == "archer" and str(_owners[drag.index]) == "primary":
				aim_changed.emit(drag.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event
		if mouse_button.button_index != MOUSE_BUTTON_LEFT:
			return
		# Android's mouse-from-touch bridge is required by ordinary Buttons and
		# LineEdit. Suppress duplicates only outside GUI controls. Once a GUI
		# press starts, its drag/release must also reach GUI even if it moves out.
		if _gui_mouse_owner:
			if not mouse_button.pressed:
				_gui_mouse_owner = false
			return
		if mouse_button.pressed and _point_in_gui(_local_point(mouse_button.position)):
			_gui_mouse_owner = true
			return
		if not mouse_button.pressed and _owners.has(-10):
			_end_pointer(-10)
			get_viewport().set_input_as_handled()
			return
		if Time.get_ticks_msec() < _suppress_mouse_until:
			get_viewport().set_input_as_handled()
			return
		var handled: bool = false
		if mouse_button.pressed:
			handled = _begin_pointer(-10, _local_point(mouse_button.position))
		else:
			handled = _end_pointer(-10)
		if handled:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if _gui_mouse_owner:
			return
		if Time.get_ticks_msec() < _suppress_mouse_until:
			get_viewport().set_input_as_handled()
			return
		if _owners.has(-10):
			if _joystick_id == -10:
				_move_pointer(_local_point(motion.position))
			elif _role == "archer" and str(_owners[-10]) == "primary":
				aim_changed.emit(motion.position)
			get_viewport().set_input_as_handled()


func _fit(text: String, maximum_width: float, font_size: int) -> String:
	var font: Font = ThemeDB.fallback_font
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= maximum_width:
		return text
	var result: String = text
	while result.length() > 1 and font.get_string_size(result + "…", HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x > maximum_width:
		result = result.left(result.length() - 1)
	return result + "…"


func _text(point: Vector2, text: String, font_size: int, color: Color = PAPER, width: float = -1.0, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(ThemeDB.fallback_font, point, text, alignment, width, font_size, color)


func _action_circle(center: Vector2, radius: float, title: String, hint: String, action: String, accent: Color) -> void:
	var held: bool = action in _owners.values()
	var fill: Color = Color(0.05, 0.12, 0.16, 0.86)
	if held:
		fill = Color(0.17, 0.32, 0.33, 0.96)
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 56, accent, 2.0, true)
	draw_arc(center, radius - 5.0, 0.0, TAU, 56, Color(accent, 0.18), 1.0, true)
	_text(center + Vector2(-radius, -2.0), title, 17, PAPER, radius * 2.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text(center + Vector2(-radius, 19.0), hint, 12, MUTED, radius * 2.0, HORIZONTAL_ALIGNMENT_CENTER)


func _draw() -> void:
	if _menu_visible:
		return
	var width: float = size.x
	var height: float = size.y
	var top_height: float = _top_height()
	draw_rect(Rect2(0.0, 0.0, width, top_height), Color(0.035, 0.075, 0.1, 0.96))
	draw_line(Vector2(0.0, top_height - 1.0), Vector2(width, top_height - 1.0), Color(COPPER, 0.65), 1.0)
	_text(Vector2(22.0, 31.0), "PIATRA ȘI APELE", 19, PAPER)
	_text(Vector2(255.0, 31.0), "Lemn  %d    Piatră  %d" % [int(_status.get("wood", 0)), int(_status.get("stone", 0))], 18, TEAL)
	var objective: String = "OBIECTIV  " + String(_status.get("objective", ""))
	var progress: float = clampf(float(_status.get("gate_progress", 0.0)), 0.0, 1.0)
	if touch_profile:
		_text(Vector2(520.0, 31.0), "Poartă %d%%" % roundi(progress * 100.0), 16, TEAL)
		_text(Vector2(22.0, 72.0), "Seed: " + _fit(String(_status.get("seed", "")), maxf(70.0, width - 620.0), 16), 16, MUTED)
		_text(Vector2(22.0, 116.0), "Viață %d" % int(_status.get("health", 100)), 16, TEAL)
		_text(Vector2(130.0, 116.0), _fit(objective, maxf(250.0, width - 490.0), 17), 17, PAPER)
	else:
		_text(Vector2(500.0, 30.0), "Seed: " + _fit(String(_status.get("seed", "")), maxf(70.0, width - 980.0), 15), 15, MUTED)
		_text(Vector2(22.0, 69.0), "Viață %d" % int(_status.get("health", 100)), 16, TEAL)
		_text(Vector2(130.0, 69.0), _fit(objective, maxf(250.0, width - 490.0), 17), 17, PAPER)
		var bar_position := Vector2(width - 289.0, 66.0)
		_text(bar_position + Vector2(-58.0, 3.0), "Poartă", 14, MUTED)
		draw_rect(Rect2(bar_position, Vector2(190.0, 6.0)), Color("344850"))
		draw_rect(Rect2(bar_position, Vector2(190.0 * progress, 6.0)), TEAL)
		_text(bar_position + Vector2(198.0, 6.0), "%d%%" % roundi(progress * 100.0), 13, TEAL)

	var center: Vector2 = _joystick_center()
	draw_circle(center, 76.0, Color(0.04, 0.1, 0.14, 0.78))
	draw_arc(center, 76.0, 0.0, TAU, 64, Color("6a8588"), 2.0, true)
	draw_line(center + Vector2(-50.0, 0.0), center + Vector2(50.0, 0.0), Color(TEAL, 0.25), 2.0)
	draw_circle(center + Vector2(_joystick_offset, 0.0), 32.0, Color(0.43, 0.68, 0.65, 0.85))
	_text(Vector2(20.0, height - 12.0), "Ține și glisează" if touch_profile else "A / D · deplasare", 13, MUTED)
	var primary_label: String = "UNEALTĂ"
	var primary_hint: String = "atinge" if touch_profile else "clic / F"
	if _role == "sword":
		primary_label = "SABIE"
	elif _role == "archer":
		primary_label = "ARC"
		primary_hint = "ține · eliberează"
	elif _mode == "build":
		primary_label = "PLASEAZĂ"
		primary_hint = "confirmă ținta"
	elif _mode == "dig":
		primary_label = "SAPĂ"
		primary_hint = "confirmă ținta"
	_action_circle(_primary_center(), 65.0, primary_label, primary_hint, "primary", COPPER)
	if _role == "archer":
		var charge: float = clampf(float(_status.get("arrow_charge", 0.0)), 0.0, 1.0)
		if charge > 0.0:
			draw_arc(_primary_center(), 70.0, -PI * 0.5, -PI * 0.5 + TAU * charge, 48, TEAL, 4.0, true)
	_action_circle(_jump_center(), 54.0, str(_status.get("jump_label", "SARI")), "ține" if str(_status.get("jump_label", "")) == "URCĂ" else ("atinge" if touch_profile else "Spațiu"), "jump", MUTED)
	if _drop_visible():
		var drop_hint: String = "ține" if bool(_status.get("can_descend", false)) else ("atinge" if touch_profile else "S / ↓")
		_action_circle(_drop_center(), 44.0, "JOS", drop_hint, "drop", MUTED)
	if _role != "archer":
		_action_circle(_secondary_center(), 44.0, "SCUT" if _role == "sword" else "REPARĂ", "ține" if touch_profile or _role == "builder" else "Shift / ține", "secondary", TEAL)
		if _role == "sword" and _status.has("stamina"):
			var stamina: float = clampf(float(_status["stamina"]) / 100.0, 0.0, 1.0)
			var stamina_position: Vector2 = _secondary_center() + Vector2(-32.0, 51.0)
			draw_rect(Rect2(stamina_position, Vector2(64.0, 4.0)), Color("344850"))
			draw_rect(Rect2(stamina_position, Vector2(64.0 * stamina, 4.0)), TEAL)
	if bool(_status.get("can_interact", false)):
		_action_circle(_interact_center(), 51.0, str(_status.get("interact_label", "VANĂ")), "atinge" if touch_profile else "E / atinge", "interact", TEAL)

	if _role == "builder" and _mode in ["build", "dig"]:
		var reason: String = String(_status.get("placement_reason", ""))
		if reason.is_empty():
			reason = "Atinge o celulă din lume, apoi confirmă separat."
		var reason_width: float = minf(680.0, width - 450.0)
		var reason_offset: float = 260.0 if touch_profile and _mode == "build" else (155.0 if touch_profile else 165.0)
		var reason_position := Vector2((width - reason_width) * 0.5, height - reason_offset)
		draw_rect(Rect2(reason_position - Vector2(10.0, 23.0), Vector2(reason_width + 20.0, 34.0)), Color(0.03, 0.08, 0.11, 0.9))
		_text(reason_position, _fit(reason, reason_width, 15), 15, PAPER, reason_width, HORIZONTAL_ALIGNMENT_CENTER)
	elif _message_timer <= 0.0:
		var hint_y: float = height - (132.0 if touch_profile else 35.0)
		var hint_text: String = String(_status.get("class_hint", ""))
		if hint_text.is_empty():
			hint_text = String(ROLE_HINTS[_role])
		_text(Vector2(width * 0.5 - 240.0, hint_y), _fit(hint_text, 480.0, 14), 14, MUTED, 480.0, HORIZONTAL_ALIGNMENT_CENTER)

	if _message_timer > 0.0:
		var message: String = String(_status.get("message", ""))
		var message_width: float = minf(790.0, width - 80.0)
		var message_position := Vector2((width - message_width) * 0.5, top_height + 32.0)
		draw_rect(Rect2(message_position - Vector2(14.0, 25.0), Vector2(message_width + 28.0, 40.0)), Color(0.035, 0.1, 0.13, 0.94))
		_text(message_position, _fit(message, message_width, 17), 17, TEAL, message_width, HORIZONTAL_ALIGNMENT_CENTER)
