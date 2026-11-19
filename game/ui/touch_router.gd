class_name KFTouchRouter
extends RefCounted
## Assigns every finger to exactly one owner when it lands (joystick, button,
## hotbar or world) and keeps it there until release, so a touch that starts
## on the UI can never act on the world. Pure logic in UI coordinates.

enum Owner { NONE, JOYSTICK, ACTION, JUMP, HOTBAR, WORLD }

const JOY_RADIUS: float = 18.0
const ACTION_RADIUS: float = 20.0
const JUMP_RADIUS: float = 14.0
const HIT_SLOP: float = 6.0

var ui_size: Vector2 = Vector2(427, 240)
var slot_count: int = 5
var joy_center: Vector2 = Vector2.ZERO
var joy_vector: Vector2 = Vector2.ZERO
var action_held: bool = false
var jump_held: bool = false
var world_index: int = -1
var world_pos: Vector2 = Vector2.ZERO
var _touches: Dictionary = {}
var _jump_pressed: bool = false
var _selected: int = -1


func action_center() -> Vector2:
	return Vector2(ui_size.x - 30.0, ui_size.y - 32.0)


func jump_center() -> Vector2:
	return Vector2(ui_size.x - 76.0, ui_size.y - 20.0)


func joystick_rest() -> Vector2:
	return Vector2(40.0, ui_size.y - 40.0)


func in_joystick_zone(p: Vector2) -> bool:
	return p.x < ui_size.x * 0.38 and p.y > ui_size.y * 0.32


func joystick_active() -> bool:
	return _has_owner(Owner.JOYSTICK)


func world_active() -> bool:
	return world_index != -1


func press(index: int, p: Vector2) -> int:
	if _touches.has(index):
		release(index)
	var owner: int = Owner.NONE
	var slot: int = _slot_at(p)
	if slot >= 0:
		owner = Owner.HOTBAR
		_selected = slot
	elif p.distance_to(action_center()) <= ACTION_RADIUS + HIT_SLOP:
		owner = Owner.ACTION
		action_held = true
	elif p.distance_to(jump_center()) <= JUMP_RADIUS + HIT_SLOP:
		owner = Owner.JUMP
		jump_held = true
		_jump_pressed = true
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
		Owner.WORLD:
			world_pos = p


func release(index: int) -> void:
	match int(_touches.get(index, Owner.NONE)):
		Owner.JOYSTICK:
			joy_vector = Vector2.ZERO
		Owner.ACTION:
			action_held = false
		Owner.JUMP:
			jump_held = false
		Owner.WORLD:
			world_index = -1
	_touches.erase(index)


func cancel_all() -> void:
	for index: int in _touches.keys():
		release(index)


func take_jump_pressed() -> bool:
	var value: bool = _jump_pressed
	_jump_pressed = false
	return value


func take_selected() -> int:
	var value: int = _selected
	_selected = -1
	return value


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
