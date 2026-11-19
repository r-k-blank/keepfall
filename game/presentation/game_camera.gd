class_name KFGameCamera
extends Camera2D
## Follows the player with a little look-ahead, stays inside the map, snaps to
## whole art pixels and supports screen shake.

var bounds: Rect2 = Rect2()
var _focus: Vector2 = Vector2.ZERO
var _look: float = 0.0
var _shake: float = 0.0


func _ready() -> void:
	position_smoothing_enabled = false
	make_current()


func snap_to(target: Vector2) -> void:
	_focus = target + Vector2(0.0, -22.0)
	position = _clamped(_focus).round()


func add_shake(amount: float) -> void:
	_shake = minf(6.0, _shake + amount)


func follow(target: Vector2, facing: int, delta: float) -> void:
	_look = move_toward(_look, facing * 18.0, 60.0 * delta)
	var desired: Vector2 = target + Vector2(_look, -22.0)
	_focus = _focus.lerp(desired, 1.0 - exp(-7.0 * delta))
	var jitter: Vector2 = Vector2.ZERO
	if _shake > 0.05:
		jitter = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake
		_shake = move_toward(_shake, 0.0, 14.0 * delta)
	position = (_clamped(_focus) + jitter).round()


func view_rect() -> Rect2:
	var size: Vector2 = get_viewport_rect().size
	return Rect2(position - size * 0.5, size)


func _clamped(p: Vector2) -> Vector2:
	var half: Vector2 = get_viewport_rect().size * 0.5
	var out: Vector2 = p
	if bounds.size.x > half.x * 2.0:
		out.x = clampf(p.x, bounds.position.x + half.x, bounds.end.x - half.x)
	if bounds.size.y > half.y * 2.0:
		out.y = clampf(p.y, bounds.position.y + half.y, bounds.end.y - half.y)
	return out
