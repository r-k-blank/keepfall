class_name KFEffects
extends Node2D
## Pixel debris particles that fall and settle on the terrain. Pooled arrays,
## capped so effects never cost more than a fixed budget.

const MAX_PARTICLES: int = 360
## Lowered on weak phones by the quality check in main.gd.
var max_particles: int = MAX_PARTICLES
const GRAVITY: float = 430.0

var world: KFWorldGrid
var _pos: PackedVector2Array = PackedVector2Array()
var _vel: PackedVector2Array = PackedVector2Array()
var _col: PackedColorArray = PackedColorArray()
var _life: PackedFloat32Array = PackedFloat32Array()
var _size: PackedByteArray = PackedByteArray()


func setup(grid: KFWorldGrid) -> void:
	world = grid
	z_index = 4


func burst(center: Vector2, colors: Array, count: int, speed: float, spread: float = 3.0) -> void:
	for i: int in count:
		if _pos.size() >= max_particles:
			return
		_pos.append(center + Vector2(randf_range(-spread, spread), randf_range(-spread, spread)))
		var dir: Vector2 = Vector2(randf_range(-1.0, 1.0), randf_range(-1.3, -0.1)).normalized()
		_vel.append(dir * speed * randf_range(0.35, 1.0))
		_col.append(colors[randi() % colors.size()])
		_life.append(randf_range(0.45, 1.0))
		_size.append(2 if randf() < 0.3 else 1)


func count() -> int:
	return _pos.size()


func _process(delta: float) -> void:
	var i: int = 0
	while i < _pos.size():
		_life[i] -= delta
		if _life[i] <= 0.0:
			var last: int = _pos.size() - 1
			_pos[i] = _pos[last]
			_vel[i] = _vel[last]
			_col[i] = _col[last]
			_life[i] = _life[last]
			_size[i] = _size[last]
			_pos.resize(last)
			_vel.resize(last)
			_col.resize(last)
			_life.resize(last)
			_size.resize(last)
			continue
		var v: Vector2 = _vel[i] + Vector2(0.0, GRAVITY * delta)
		var next: Vector2 = _pos[i] + v * delta
		if world != null and world.is_solid(floori(next.x / KFBlocks.TILE), floori(next.y / KFBlocks.TILE)):
			v = Vector2.ZERO
			next = _pos[i]
			_life[i] = minf(_life[i], 0.35)
		_vel[i] = v
		_pos[i] = next
		i += 1
	queue_redraw()


func _draw() -> void:
	for i: int in _pos.size():
		var s: float = float(_size[i])
		draw_rect(Rect2(_pos[i].round(), Vector2(s, s)), _col[i])
