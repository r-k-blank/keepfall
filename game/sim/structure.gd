class_name KFStructure
extends RefCounted
## Structural integrity of player-placed blocks.
##
## Natural terrain anchors structures. A placed block resting on natural ground
## gets strength = its SPAN (SPAN - 1 when attached sideways or hanging).
## Support passes upward without loss and sideways/downward with a loss of 1,
## capped by the receiving block's own SPAN. Blocks left with no strength lose
## support and are returned as connected chunks that the session turns into
## falling bodies. Only the component touched by a change is recomputed.

const MAX_COMPONENT: int = 4096
const UP: Vector2i = Vector2i(0, -1)
const DOWN: Vector2i = Vector2i(0, 1)
const NEIGHBORS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var world: KFWorldGrid
var strength: PackedInt32Array = PackedInt32Array()
var _max_span: int = 0


func setup(grid: KFWorldGrid) -> Array:
	world = grid
	strength.resize(world.width * world.height)
	strength.fill(-1)
	for span: int in KFBlocks.SPAN:
		_max_span = maxi(_max_span, span)
	return recompute_all()


func recompute_all() -> Array:
	strength.fill(-1)
	var visited: Dictionary = {}
	var lost: Array = []
	for y: int in world.height:
		for x: int in world.width:
			var cell: Vector2i = Vector2i(x, y)
			if KFBlocks.is_placed(world.get_block(x, y)) and not visited.has(cell):
				lost.append_array(_solve(_component(cell, visited)))
	return lost


func get_strength(cell: Vector2i) -> int:
	if not world.in_bounds(cell.x, cell.y):
		return -1
	return strength[cell.y * world.width + cell.x]


## Strength a block of type `id` would have at `cell`; negative means unsupported.
func strength_if_placed(cell: Vector2i, id: int) -> int:
	var span: int = KFBlocks.SPAN[id]
	var best: int = -1
	for d: Vector2i in NEIGHBORS:
		var n: Vector2i = cell + d
		var nid: int = world.get_block(n.x, n.y)
		var s: int = -1
		if KFBlocks.is_natural(nid):
			s = span if d == DOWN else span - 1
		elif KFBlocks.is_placed(nid) and _transfers(nid, id):
			var ns: int = get_strength(n)
			if ns >= 0:
				s = mini(ns, span) if d == DOWN else mini(ns - 1, span)
		best = maxi(best, s)
	return best


## Call after a placed block was added. Returns unsupported chunks (normally none).
func on_placed(cell: Vector2i) -> Array:
	return _solve(_component(cell, {}))


## Call after any block at `cell` was removed. Returns chunks that lost support.
func on_removed(cell: Vector2i) -> Array:
	return on_removed_many([cell])


## The same for a whole blast at once: each touched component is solved once.
func on_removed_many(cells: Array[Vector2i]) -> Array:
	for cell: Vector2i in cells:
		if world.in_bounds(cell.x, cell.y):
			strength[cell.y * world.width + cell.x] = -1
	var visited: Dictionary = {}
	var lost: Array = []
	for cell: Vector2i in cells:
		for d: Vector2i in NEIGHBORS:
			var n: Vector2i = cell + d
			if world.in_bounds(n.x, n.y) and KFBlocks.is_placed(world.get_block(n.x, n.y)) and not visited.has(n):
				lost.append_array(_solve(_component(n, visited)))
	return lost


func clear(cell: Vector2i) -> void:
	if world.in_bounds(cell.x, cell.y):
		strength[cell.y * world.width + cell.x] = -1


func _component(start: Vector2i, visited: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var stack: Array[Vector2i] = [start]
	visited[start] = true
	while not stack.is_empty() and out.size() < MAX_COMPONENT:
		var c: Vector2i = stack.pop_back()
		out.append(c)
		for d: Vector2i in NEIGHBORS:
			var n: Vector2i = c + d
			if visited.has(n) or not world.in_bounds(n.x, n.y):
				continue
			if KFBlocks.is_placed(world.get_block(n.x, n.y)):
				visited[n] = true
				stack.append(n)
	return out


func _solve(component: Array[Vector2i]) -> Array:
	var w: int = world.width
	var members: Dictionary = {}
	var buckets: Array = []
	for i: int in _max_span + 1:
		buckets.append([])
	for c: Vector2i in component:
		members[c] = true
		strength[c.y * w + c.x] = -1
	for c: Vector2i in component:
		var span: int = KFBlocks.SPAN[world.get_block(c.x, c.y)]
		var s: int = -1
		for d: Vector2i in NEIGHBORS:
			if KFBlocks.is_natural(world.get_block(c.x + d.x, c.y + d.y)):
				s = maxi(s, span if d == DOWN else span - 1)
		if s >= 0:
			strength[c.y * w + c.x] = s
			buckets[s].append(c)
	for level: int in range(_max_span, -1, -1):
		var bucket: Array = buckets[level]
		var i: int = 0
		while i < bucket.size():
			var a: Vector2i = bucket[i]
			i += 1
			var sa: int = strength[a.y * w + a.x]
			if sa != level:
				continue
			var block_a: int = world.get_block(a.x, a.y)
			for d: Vector2i in NEIGHBORS:
				var b: Vector2i = a + d
				if not members.has(b):
					continue
				var block_b: int = world.get_block(b.x, b.y)
				if not _transfers(block_a, block_b):
					continue
				var span_b: int = KFBlocks.SPAN[block_b]
				var cand: int = mini(sa, span_b) if d == UP else mini(sa - 1, span_b)
				if cand > strength[b.y * w + b.x]:
					strength[b.y * w + b.x] = cand
					buckets[cand].append(b)
	var lost: Dictionary = {}
	for c: Vector2i in component:
		if strength[c.y * w + c.x] < 0:
			lost[c] = true
	return _group(lost)


## Ladders, torches, spikes and kegs hang on structures but never hold them up
## (a ladder may carry the next ladder).
static func _transfers(from_block: int, to_block: int) -> bool:
	if KFBlocks.is_bearing(from_block):
		return true
	return from_block == KFBlocks.LADDER and to_block == KFBlocks.LADDER


static func _group(cells: Dictionary) -> Array:
	var chunks: Array = []
	var seen: Dictionary = {}
	for start: Vector2i in cells:
		if seen.has(start):
			continue
		var chunk: Array[Vector2i] = []
		var stack: Array[Vector2i] = [start]
		seen[start] = true
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			chunk.append(c)
			for d: Vector2i in NEIGHBORS:
				var n: Vector2i = c + d
				if cells.has(n) and not seen.has(n):
					seen[n] = true
					stack.append(n)
		chunks.append(chunk)
	return chunks
