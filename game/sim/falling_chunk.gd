class_name KFFallingChunk
extends RefCounted
## A group of blocks that lost support. Falls as one rigid body and shatters on impact.

const GRAVITY: float = 720.0
const MAX_FALL: float = 420.0

var id: int = 0
var pos: Vector2 = Vector2.ZERO          ## top-left corner in art pixels
var prev_pos: Vector2 = Vector2.ZERO
var vel_y: float = 0.0
var cells: Array[Vector3i] = []          ## (dx, dy, block id) relative to pos
var cause_id: int = -1                   ## player whose action dropped it (kill credit)
var hit_ids: Array[int] = []             ## players already hurt by this chunk
var _bottoms: Array[Vector3i] = []


func setup(origin: Vector2i, entries: Array[Vector3i]) -> void:
	pos = Vector2(origin.x * KFBlocks.TILE, origin.y * KFBlocks.TILE)
	prev_pos = pos
	cells = entries
	var occupied: Dictionary = {}
	for e: Vector3i in cells:
		occupied[Vector2i(e.x, e.y)] = true
	_bottoms.clear()
	for e: Vector3i in cells:
		if not occupied.has(Vector2i(e.x, e.y + 1)):
			_bottoms.append(e)


## Advances the fall. Returns true when the chunk hit something and must shatter.
func step(dt: float, world: KFWorldGrid) -> bool:
	prev_pos = pos
	var vy_start: float = vel_y
	vel_y = minf(vel_y + GRAVITY * dt, MAX_FALL)
	var dy: float = (vy_start + vel_y) * 0.5 * dt
	var steps: int = maxi(1, ceili(dy))
	var inc: float = dy / steps
	for i: int in steps:
		var next_y: float = pos.y + inc
		if _hits(world, next_y):
			return true
		pos.y = next_y
	return pos.y > world.height * KFBlocks.TILE


func _hits(world: KFWorldGrid, top: float) -> bool:
	var t: int = KFBlocks.TILE
	for e: Vector3i in _bottoms:
		var x: int = floori(pos.x / t) + e.x
		var bottom: float = top + (e.y + 1) * t
		var row: int = floori((bottom - 0.001) / t)
		var id: int = world.get_block(x, row)
		if KFBlocks.SOLID[id] or id == KFBlocks.PLATFORM:
			return true
	return false


func world_rect() -> Rect2:
	var max_x: int = 0
	var max_y: int = 0
	for e: Vector3i in cells:
		max_x = maxi(max_x, e.x)
		max_y = maxi(max_y, e.y)
	return Rect2(pos, Vector2((max_x + 1) * KFBlocks.TILE, (max_y + 1) * KFBlocks.TILE))
