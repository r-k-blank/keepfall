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
## Dust puffs (x, y, radius, life) drift up and fade; sparks (x, y, life, size) flash.
var _puffs: Array[Vector4] = []
var _sparks: Array[Vector4] = []
var max_puffs: int = 40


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


func puff(center: Vector2, count: int, spread: float) -> void:
	for i: int in count:
		if _puffs.size() >= max_puffs:
			return
		var off: Vector2 = Vector2(randf_range(-spread, spread), randf_range(-spread * 0.5, spread * 0.3))
		_puffs.append(Vector4(center.x + off.x, center.y + off.y, randf_range(2.0, 4.0), randf_range(0.5, 0.9)))


## One faint low puff (footsteps).
func step_dust(at: Vector2) -> void:
	if _puffs.size() < max_puffs:
		_puffs.append(Vector4(at.x, at.y, 1.0, 0.32))


func spark(center: Vector2, size: float) -> void:
	if _sparks.size() < 16:
		_sparks.append(Vector4(center.x, center.y, 0.12, size))


func count() -> int:
	return _pos.size()


func _step_extras(delta: float) -> void:
	var i: int = 0
	while i < _puffs.size():
		var pf: Vector4 = _puffs[i]
		pf.w -= delta
		if pf.w <= 0.0:
			_puffs.remove_at(i)
			continue
		pf.y -= 10.0 * delta
		pf.z += 4.0 * delta
		_puffs[i] = pf
		i += 1
	i = 0
	while i < _sparks.size():
		var sp: Vector4 = _sparks[i]
		sp.z -= delta
		if sp.z <= 0.0:
			_sparks.remove_at(i)
			continue
		_sparks[i] = sp
		i += 1


func _process(delta: float) -> void:
	_step_extras(delta)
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
	for pf: Vector4 in _puffs:
		var r: float = roundf(pf.z)
		draw_rect(Rect2(Vector2(pf.x - r, pf.y - r).round(), Vector2(r * 2.0, r * 2.0)), Color(0.78, 0.74, 0.68, clampf(pf.w, 0.0, 1.0) * 0.45))
	for sp: Vector4 in _sparks:
		var k: float = 1.0 - sp.z / 0.12
		var len: float = sp.w * (0.5 + k)
		var c: Color = Color(1.0, 0.97, 0.8, 1.0 - k)
		var at: Vector2 = Vector2(sp.x, sp.y).round()
		draw_line(at - Vector2(len, 0), at + Vector2(len, 0), c, 1.0)
		draw_line(at - Vector2(0, len), at + Vector2(0, len), c, 1.0)
	for i: int in _pos.size():
		var s: float = float(_size[i])
		draw_rect(Rect2(_pos[i].round(), Vector2(s, s)), _col[i])
