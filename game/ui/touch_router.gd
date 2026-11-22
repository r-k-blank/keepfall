class_name KFTouchRouter
extends RefCounted
## Assigns every finger to exactly one owner when it lands (joystick, a
## button, the hotbar, a menu button or the world) and keeps it there until
## release, so a touch that starts on the UI can never act on the world.
## Pure logic in UI coordinates.

enum Owner { NONE, JOYSTICK, ACTION, JUMP, HOTBAR, WORLD, SECONDARY, SPECIAL, BUTTON, INTERACT }

const JOY_RADIUS: float = 18.0
const ACTION_RADIUS: float = 20.0
const JUMP_RADIUS: float = 14.0
const SECONDARY_RADIUS: float = 14.0
const SPECIAL_RADIUS: float = 11.0
const INTERACT_RADIUS: float = 12.0
const HIT_SLOP: float = 6.0
## Dragging this far from the action button's centre starts aiming.
const AIM_DEADZONE: float = 7.0

var ui_size: Vector2 = Vector2(427, 240)
var slot_count: int = 5
## Hotbar page shown (eight slots each, see KFHotbar).
var page: int = 0
var page_count: int = 1
var hotbar_visible: bool = true
var has_secondary: bool = true
var has_special: bool = true
## An own siege engine is in reach (or crewed): show the use button.
var has_interact: bool = false
## Left-handed layout: the joystick goes right, the buttons go left.
var mirrored: bool = false
## While modal (menus, results) only registered buttons respond.
var modal: bool = false
## Menu buttons: id -> Rect2 in UI coordinates.
var buttons: Dictionary = {}
var joy_center: Vector2 = Vector2.ZERO
var joy_vector: Vector2 = Vector2.ZERO
var action_held: bool = false
var action_aim: Vector2 = Vector2.ZERO
var jump_held: bool = false
var secondary_held: bool = false
var world_index: int = -1
var world_pos: Vector2 = Vector2.ZERO
var _touches: Dictionary = {}
var _pressed_button: Dictionary = {}
var _clicked: Array[String] = []
var _jump_pressed: bool = false
var _special_pressed: bool = false
var _interact_pressed: bool = false
var _world_released: bool = false
var _selected: int = -1


func _side(right_offset: float) -> float:
	return right_offset if mirrored else ui_size.x - right_offset


func action_center() -> Vector2:
	return Vector2(_side(30.0), ui_size.y - 34.0)


func jump_center() -> Vector2:
	return Vector2(_side(76.0), ui_size.y - 18.0)


func secondary_center() -> Vector2:
	return Vector2(_side(76.0), ui_size.y - 54.0)


func special_center() -> Vector2:
	return Vector2(_side(26.0), ui_size.y - 80.0)


func interact_center() -> Vector2:
	return Vector2(_side(64.0), ui_size.y - 90.0)


func joystick_rest() -> Vector2:
	return Vector2(ui_size.x - 40.0 if mirrored else 40.0, ui_size.y - 40.0)


func in_joystick_zone(p: Vector2) -> bool:
	var x_ok: bool = p.x > ui_size.x * 0.62 if mirrored else p.x < ui_size.x * 0.38
	return x_ok and p.y > ui_size.y * 0.32


func joystick_active() -> bool:
	return _has_owner(Owner.JOYSTICK)


func world_active() -> bool:
	return world_index != -1


func press(index: int, p: Vector2) -> int:
	if _touches.has(index):
		release(index)
	var owner: int = Owner.NONE
	var button: String = _button_at(p)
	var slot: int = _slot_at(p) if hotbar_visible and not modal else -1
	if button != "":
		owner = Owner.BUTTON
		_pressed_button[index] = button
	elif modal:
		owner = Owner.NONE
	elif slot >= 0:
		owner = Owner.HOTBAR
		_selected = page * KFHotbar.PAGE + slot
	elif hotbar_visible and page_count > 1 and KFHotbar.page_rect(ui_size, slot_count).grow(2.0).has_point(p):
		owner = Owner.HOTBAR
		next_page()
	elif has_interact and p.distance_to(interact_center()) <= INTERACT_RADIUS + HIT_SLOP:
		owner = Owner.INTERACT
		_interact_pressed = true
	elif p.distance_to(action_center()) <= ACTION_RADIUS + HIT_SLOP:
		owner = Owner.ACTION
		action_held = true
		action_aim = Vector2.ZERO
	elif has_special and p.distance_to(special_center()) <= SPECIAL_RADIUS + HIT_SLOP:
		owner = Owner.SPECIAL
		_special_pressed = true
	elif p.distance_to(jump_center()) <= JUMP_RADIUS + HIT_SLOP:
		owner = Owner.JUMP
		jump_held = true
		_jump_pressed = true
	elif has_secondary and p.distance_to(secondary_center()) <= SECONDARY_RADIUS + HIT_SLOP:
		owner = Owner.SECONDARY
		secondary_held = true
	elif in_joystick_zone(p) and not joystick_active():
		owner = Owner.JOYSTICK
		joy_center = p
		joy_vector = Vector2.ZERO
	elif world_index == -1:
		owner = Owner.WORLD
		world_index = index
		world_pos = p
	_touches[index] = owner
	return owner


func drag(index: int, p: Vector2) -> void:
	match int(_touches.get(index, Owner.NONE)):
		Owner.JOYSTICK:
			var d: Vector2 = p - joy_center
			if d.length() > JOY_RADIUS:
				joy_center = p - d.normalized() * JOY_RADIUS
			joy_vector = ((p - joy_center) / JOY_RADIUS).limit_length(1.0)
		Owner.ACTION:
			var a: Vector2 = p - action_center()
			action_aim = a.normalized() if a.length() > AIM_DEADZONE else Vector2.ZERO
		Owner.WORLD:
			world_pos = p


func release(index: int) -> void:
	match int(_touches.get(index, Owner.NONE)):
		Owner.JOYSTICK:
			joy_vector = Vector2.ZERO
		Owner.ACTION:
			action_held = false
			action_aim = Vector2.ZERO
		Owner.JUMP:
			jump_held = false
		Owner.SECONDARY:
			secondary_held = false
		Owner.WORLD:
			world_index = -1
			_world_released = true
		Owner.BUTTON:
			_pressed_button.erase(index)
	_touches.erase(index)


## Releases a finger at `p`: a menu button counts as clicked only if the
## finger lifts inside the button it pressed.
func release_at(index: int, p: Vector2) -> void:
	if int(_touches.get(index, Owner.NONE)) == Owner.BUTTON:
		var id: String = _pressed_button.get(index, "")
		if id != "" and buttons.has(id) and (buttons[id] as Rect2).grow(HIT_SLOP).has_point(p):
			_clicked.append(id)
	release(index)


func cancel_all() -> void:
	for index: int in _touches.keys():
		release(index)
	_world_released = false


func take_jump_pressed() -> bool:
	var value: bool = _jump_pressed
	_jump_pressed = false
	return value


func take_special_pressed() -> bool:
	var value: bool = _special_pressed
	_special_pressed = false
	return value


func next_page() -> void:
	page = (page + 1) % maxi(1, page_count)


func take_interact_pressed() -> bool:
	var value: bool = _interact_pressed
	_interact_pressed = false
	return value


func take_world_released() -> bool:
	var value: bool = _world_released
	_world_released = false
	return value


func take_selected() -> int:
	var value: int = _selected
	_selected = -1
	return value


func take_clicked() -> String:
	return _clicked.pop_front() if not _clicked.is_empty() else ""


func _button_at(p: Vector2) -> String:
	for id: String in buttons:
		if (buttons[id] as Rect2).grow(2.0).has_point(p):
			return id
	return ""


func _slot_at(p: Vector2) -> int:
	var rects: Array[Rect2] = KFHotbar.slot_rects(ui_size, slot_count)
	for i: int in rects.size():
		if rects[i].grow(1.0).has_point(p):
			return i
	return -1


func _has_owner(owner: int) -> bool:
	for index: int in _touches:
		if int(_touches[index]) == owner:
			return true
	return false
