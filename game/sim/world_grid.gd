class_name KFWorldGrid
extends RefCounted
## The block grid shared by simulation, rendering and (later) networking.
## Pure data: no nodes, no rendering. Changes are recorded as dirty cells that
## the presentation layer drains once per frame.

const T: int = KFBlocks.TILE

var width: int = 0
var height: int = 0
var cells: PackedByteArray = PackedByteArray()
var walls: PackedByteArray = PackedByteArray()
var damage: PackedByteArray = PackedByteArray()
## Original ground row per column, used for back walls and sky light.
var surface: PackedInt32Array = PackedInt32Array()
var _dirty: Dictionary = {}


func setup(w: int, h: int) -> void:
	width = maxi(1, w)
	height = maxi(1, h)
	cells.resize(width * height)
	cells.fill(KFBlocks.AIR)
	walls.resize(width * height)
	walls.fill(KFBlocks.Wall.NONE)
	damage.resize(width * height)
	damage.fill(0)
	surface.resize(width)
	surface.fill(height)
	_dirty.clear()


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height


func get_block(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= width or y >= height:
		return KFBlocks.BEDROCK
	return cells[y * width + x]


func set_block(x: int, y: int, id: int) -> void:
	if not in_bounds(x, y) or id < 0 or id >= KFBlocks.COUNT:
		return
	var i: int = y * width + x
	if cells[i] == id and damage[i] == 0:
		return
	cells[i] = id
	damage[i] = 0
	_dirty[Vector2i(x, y)] = true


func get_wall(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return KFBlocks.Wall.NONE
	return walls[y * width + x]


func set_wall(x: int, y: int, wall: int) -> void:
	if in_bounds(x, y):
		walls[y * width + x] = wall


func get_damage(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return 0
	return damage[y * width + x]


## Adds damage and returns true when the block reached its hit points.
func add_damage(x: int, y: int, amount: int) -> bool:
	if not in_bounds(x, y):
		return false
	var id: int = get_block(x, y)
	var hp: int = KFBlocks.HP[id]
	if hp <= 0:
		return false
	var i: int = y * width + x
	damage[i] = mini(255, damage[i] + maxi(0, amount))
	_dirty[Vector2i(x, y)] = true
	return damage[i] >= hp


## Removes damage from a block. Returns true if anything was repaired.
func repair(x: int, y: int, amount: int) -> bool:
	if not in_bounds(x, y):
		return false
	var i: int = y * width + x
	if damage[i] == 0:
		return false
	damage[i] = maxi(0, damage[i] - amount)
	_dirty[Vector2i(x, y)] = true
	return true


func is_solid(x: int, y: int) -> bool:
	return KFBlocks.SOLID[get_block(x, y)]


func is_exposed(x: int, y: int) -> bool:
	return not is_solid(x, y - 1) or not is_solid(x + 1, y) or not is_solid(x, y + 1) or not is_solid(x - 1, y)


func take_dirty() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Vector2i in _dirty:
		out.append(cell)
	_dirty.clear()
	return out


static func cell_at(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / T), floori(world_pos.y / T))


static func cell_center(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * T + T * 0.5, cell.y * T + T * 0.5)


## Stable content hash for determinism tests (independent of engine hashing).
func checksum() -> int:
	var h: int = 2166136261
	for i: int in cells.size():
		h = ((h ^ cells[i]) * 16777619) & 0xFFFFFFFF
	return h
