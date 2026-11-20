class_name KFNav
extends RefCounted
## A* over the block grid for a body the size of a player (one column, three
## rows). A node is a "feet cell": the cell holding the feet, with the body in
## it and the two cells above. Edges are generated on the fly from the grid,
## so terrain changes never need a graph rebuild.
##
## Moves: WALK (includes the automatic one-tile step), JUMP (two tiles up or a
## gap), FALL (walk off an edge), CLIMB (ladders and ropes), DROP (through a
## one-way surface) and BREAK (an enemy block in the way, if this bot can).

enum Move { WALK, JUMP, FALL, CLIMB, DROP, BREAK }

const MAX_FALL_CELLS: int = 7
const NODE_LIMIT: int = 2500

var world: KFWorldGrid
var team: int = 0
## Which blocks this bot may break: "wood" (wooden placed blocks and enemy
## doors), "placed" (any placed block and enemy doors) or "" (nothing).
## Bots never tunnel through natural ground: tunnels trap everyone.
var breaks: String = ""
var _stand_cache: Dictionary = {}


func setup(grid: KFWorldGrid, for_team: int, can_break: String) -> void:
	world = grid
	team = for_team
	breaks = can_break


func passable(x: int, y: int) -> bool:
	return not KFBlocks.blocks_team(world.get_block(x, y), team)


func support(x: int, y: int) -> bool:
	return KFBlocks.blocks_team(world.get_block(x, y), team) or KFBody.is_one_way(world, x, y, team)


func body_free(x: int, y: int) -> bool:
	return passable(x, y) and passable(x, y - 1) and passable(x, y - 2)


func climbable_at(x: int, y: int) -> bool:
	return KFBlocks.is_climbable(world.get_block(x, y)) or KFBlocks.is_climbable(world.get_block(x, y - 1)) \
			or KFBlocks.is_climbable(world.get_block(x, y - 2))


func standable(x: int, y: int) -> bool:
	var key: int = y * world.width + x
	if _stand_cache.has(key):
		return _stand_cache[key]
	var ok: bool = world.in_bounds(x, y) and y >= 2 and body_free(x, y) and (support(x, y + 1) or climbable_at(x, y))
	_stand_cache[key] = ok
	return ok


func can_break_block(id: int) -> bool:
	if breaks == "" or not KFBlocks.is_breakable(id):
		return false
	if KFBlocks.door_team(id) == team:
		return false
	if not KFBlocks.is_placed(id):
		return false
	return breaks == "placed" or KFBlocks.is_wooden(id)


## Nearest standable node at or below `cell` (bodies in the air land somewhere).
func landing(cell: Vector2i) -> Vector2i:
	var c: Vector2i = cell
	for i: int in 24:
		if standable(c.x, c.y):
			return c
		if not passable(c.x, c.y + 1):
			break
		c.y += 1
	return cell


static func feet_cell(p: KFPlayerSim) -> Vector2i:
	return Vector2i(floori(p.pos.x / KFBlocks.TILE), floori((p.pos.y - 0.01) / KFBlocks.TILE))


## Path from `start` to `goal` as nodes (x, y, move-into-node). If the goal
## cannot be reached within the node budget, returns the path to the explored
## node closest to it (so bots still approach walls they must break).
func find_path(start: Vector2i, goal: Vector2i, limit: int = NODE_LIMIT) -> Array[Vector3i]:
	_stand_cache.clear()
	var w: int = world.width
	var s: Vector2i = landing(start)
	var start_key: int = s.y * w + s.x
	var g: Dictionary = {start_key: 0.0}
	var came: Dictionary = {}
	var heap: KFHeap = KFHeap.new()
	heap.push(_h(s, goal), start_key)
	var closed: Dictionary = {}
	var best_key: int = start_key
	var best_h: float = _h(s, goal)
	var expanded: int = 0
	while not heap.is_empty() and expanded < limit:
		var key: int = heap.pop()
		if closed.has(key):
			continue
		closed[key] = true
		expanded += 1
		var node: Vector2i = Vector2i(key % w, key / w)
		var h: float = _h(node, goal)
		if h < best_h:
			best_h = h
			best_key = key
		if node == goal:
			best_key = key
			break
		var base_g: float = g[key]
		for edge: Array in neighbors(node.x, node.y):
			var nk: int = int(edge[1]) * w + int(edge[0])
			if closed.has(nk):
				continue
			var ng: float = base_g + float(edge[3])
			if ng < float(g.get(nk, INF)):
				g[nk] = ng
				came[nk] = [key, int(edge[2])]
				heap.push(ng + _h(Vector2i(edge[0], edge[1]), goal), nk)
	var path: Array[Vector3i] = []
	var cur: int = best_key
	while came.has(cur):
		var info: Array = came[cur]
		path.push_front(Vector3i(cur % w, cur / w, int(info[1])))
		cur = int(info[0])
	return path


## Weighted (slightly greedy) estimate: fewer expansions, near-optimal paths.
func _h(a: Vector2i, b: Vector2i) -> float:
	return (absf(a.x - b.x) + absf(a.y - b.y) * 0.7) * 1.25


## Edges from a node: Array of [x, y, move, cost].
func neighbors(x: int, y: int) -> Array:
	var out: Array = []
	var grounded: bool = support(x, y + 1)
	# ladders and ropes
	if climbable_at(x, y) or KFBlocks.is_climbable(world.get_block(x, y + 1)):
		if body_free(x, y - 1) and (climbable_at(x, y - 1) or standable(x, y - 1)):
			out.append([x, y - 1, Move.CLIMB, 1.2])
		if body_free(x, y + 1) and (climbable_at(x, y + 1) or standable(x, y + 1)):
			out.append([x, y + 1, Move.CLIMB, 1.2])
	for dx: int in [-1, 1]:
		var nx: int = x + dx
		if standable(nx, y):
			out.append([nx, y, Move.WALK, 1.0])
		elif grounded and passable(x, y - 3) and standable(nx, y - 1):
			out.append([nx, y - 1, Move.WALK, 1.4])
		elif grounded and passable(x, y - 3) and passable(x, y - 4) and standable(nx, y - 2):
			out.append([nx, y - 2, Move.JUMP, 3.0])
		elif grounded and passable(x, y - 3) and passable(x, y - 4) and passable(x, y - 5) and standable(nx, y - 3) \
				and not passable(nx, y - 1):
			out.append([nx, y - 3, Move.JUMP, 4.5])
		elif _breakable_wall(nx, y):
			out.append([nx, y, Move.BREAK, _break_cost(nx, y)])
		if body_free(nx, y) and not support(nx, y + 1) and not climbable_at(nx, y):
			for k: int in range(1, MAX_FALL_CELLS + 1):
				if not passable(nx, y + k):
					break
				if standable(nx, y + k):
					out.append([nx, y + k, Move.FALL, 1.0 + k * 0.3])
					break
		if grounded and not standable(nx, y) and passable(x, y - 3) and passable(x, y - 4):
			for dist: int in range(2, 5):
				for dy: int in [-1, 0, 1, 2]:
					if dist == 4 and dy < 1:
						continue
					var tx: int = x + dx * dist
					var ty: int = y + dy
					if standable(tx, ty) and _arc_clear(x, y, dx, dist, ty):
						out.append([tx, ty, Move.JUMP, dist + 2.0])
						break
	if grounded and KFBody.is_one_way(world, x, y + 1, team) and not KFBlocks.is_climbable(world.get_block(x, y + 1)):
		for k: int in range(1, MAX_FALL_CELLS + 2):
			if not passable(x, y + k) and k > 1:
				break
			if k > 1 and standable(x, y + k):
				out.append([x, y + k, Move.DROP, 1.5 + k * 0.3])
				break
	return out


func _arc_clear(x: int, y: int, dx: int, dist: int, ty: int) -> bool:
	var top: int = mini(y, ty) - 4
	for i: int in range(1, dist + 1):
		var c: int = x + dx * i
		var bottom: int = ty if i == dist else mini(y, ty)
		for r: int in range(top, bottom + 1):
			if not passable(c, r):
				return false
	return true


func _breakable_wall(x: int, y: int) -> bool:
	if breaks == "" or not support(x, y + 1):
		return false
	var any: bool = false
	for r: int in [y, y - 1, y - 2]:
		var id: int = world.get_block(x, r)
		if passable(x, r):
			continue
		if not can_break_block(id):
			return false
		any = true
	return any


func _break_cost(x: int, y: int) -> float:
	var cost: float = 3.0
	for r: int in [y, y - 1, y - 2]:
		if not passable(x, r):
			var id: int = world.get_block(x, r)
			cost += KFBlocks.HP[id] * (6.0 if KFBlocks.is_natural(id) else 2.0)
	return cost
