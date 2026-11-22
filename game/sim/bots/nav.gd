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
##
## Speed matters on phones: cells are read straight from the grid's byte array
## through a per-team table of block properties, and "standable" answers are
## cached in a byte array. Call refresh() after the world may have changed.

enum Move { WALK, JUMP, FALL, CLIMB, DROP, BREAK }

const MAX_FALL_CELLS: int = 7
const NODE_LIMIT: int = 450
const DIRS: Array[int] = [-1, 1]

const F_BLOCK: int = 1       ## stops this team's body
const F_ONEWAY: int = 2      ## platform or scaffold
const F_LADDER: int = 4      ## one-way at its top rung
const F_OWNDOOR: int = 8     ## own team's door: one-way at its top
const F_CLIMB: int = 16      ## ladder or rope
const F_BREAK: int = 32      ## this bot may break it
const F_HAZARD: int = 64     ## enemy spikes: walkable, but better avoided
const F_TRUNK: int = 128     ## tree trunk: one-way at its top (tree climbers)

var world: KFWorldGrid
var team: int = 0
## Which blocks this bot may break: "wood" (wooden placed blocks and enemy
## doors), "placed" (any placed block and enemy doors) or "" (nothing).
## Bots never tunnel through natural ground: tunnels trap everyone.
var breaks: String = ""
var _flags: PackedByteArray = PackedByteArray()
var _cells: PackedByteArray = PackedByteArray()
var _stand: PackedByteArray = PackedByteArray()     ## 0 unknown, 1 no, 2 yes
var _w: int = 0
var _hgt: int = 0


func setup(grid: KFWorldGrid, for_team: int, can_break: String, tree_climber: bool = false) -> void:
	world = grid
	team = for_team
	breaks = can_break
	_flags.resize(256)
	_flags.fill(F_BLOCK)
	for id: int in KFBlocks.COUNT:
		var f: int = 0
		if KFBlocks.blocks_team(id, team):
			f |= F_BLOCK
		if id == KFBlocks.PLATFORM or id == KFBlocks.SCAFFOLD or (tree_climber and id == KFBlocks.LEAVES):
			f |= F_ONEWAY
		if id == KFBlocks.LADDER:
			f |= F_LADDER
		if KFBlocks.door_team(id) == team:
			f |= F_OWNDOOR
		if KFBlocks.climbable_by(id, tree_climber):
			f |= F_CLIMB
		if tree_climber and id == KFBlocks.TRUNK:
			f |= F_TRUNK
		var spikes: int = KFBlocks.spike_team(id)
		if spikes >= 0 and spikes != team:
			f |= F_HAZARD
		if can_break_block(id):
			f |= F_BREAK
		_flags[id] = f
	refresh()


## Re-reads the grid and forgets cached answers (cheap: shares the array).
func refresh() -> void:
	_cells = world.cells
	_w = world.width
	_hgt = world.height
	if _stand.size() != _w * _hgt:
		_stand.resize(_w * _hgt)
	_stand.fill(0)


func clear_cache() -> void:
	refresh()


func _id(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= _w or y >= _hgt:
		return KFBlocks.BEDROCK
	return _cells[y * _w + x]


func passable(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= _w or y >= _hgt:
		return false
	return _flags[_cells[y * _w + x]] & F_BLOCK == 0


func support(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= _w or y >= _hgt:
		return true
	var id: int = _cells[y * _w + x]
	var f: int = _flags[id]
	if f & (F_BLOCK | F_ONEWAY):
		return true
	if f & F_LADDER:
		return _id(x, y - 1) != KFBlocks.LADDER
	if f & (F_OWNDOOR | F_TRUNK):
		return _id(x, y - 1) != id
	return false


## One-way surfaces only (what a body can drop through).
func _one_way(x: int, y: int) -> bool:
	var id: int = _id(x, y)
	var f: int = _flags[id]
	if f & F_ONEWAY:
		return true
	if f & F_LADDER:
		return _id(x, y - 1) != KFBlocks.LADDER
	if f & (F_OWNDOOR | F_TRUNK):
		return _id(x, y - 1) != id
	return false


func _climb(x: int, y: int) -> bool:
	return _flags[_id(x, y)] & F_CLIMB != 0


func body_free(x: int, y: int) -> bool:
	return passable(x, y) and passable(x, y - 1) and passable(x, y - 2)


func climbable_at(x: int, y: int) -> bool:
	return _climb(x, y) or _climb(x, y - 1) or _climb(x, y - 2)


func standable(x: int, y: int) -> bool:
	if x < 0 or y < 2 or x >= _w or y >= _hgt:
		return false
	var i: int = y * _w + x
	var known: int = _stand[i]
	if known != 0:
		return known == 2
	var ok: bool = body_free(x, y) and (support(x, y + 1) or climbable_at(x, y))
	_stand[i] = 2 if ok else 1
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
	var search: KFPathSearch = KFPathSearch.new()
	search.start(self, start, goal, limit)
	search.step(limit + 1)
	return search.result()


func heuristic(a: Vector2i, b: Vector2i) -> float:
	return _h(a, b)


## Weighted (slightly greedy) estimate: fewer expansions, near-optimal paths.
func _h(a: Vector2i, b: Vector2i) -> float:
	return (absf(a.x - b.x) + absf(a.y - b.y) * 0.7) * 1.25


## Edges from a node: Array of [x, y, move, cost].
func neighbors(x: int, y: int) -> Array:
	var out: Array = []
	var grounded: bool = support(x, y + 1)
	# ladders and ropes
	if climbable_at(x, y) or _climb(x, y + 1):
		if body_free(x, y - 1) and (climbable_at(x, y - 1) or standable(x, y - 1)):
			out.append([x, y - 1, Move.CLIMB, 1.2])
		if body_free(x, y + 1) and (climbable_at(x, y + 1) or standable(x, y + 1)):
			out.append([x, y + 1, Move.CLIMB, 1.2])
	# straight up through a platform or a layer of leaves
	if grounded:
		for up: int in [1, 2]:
			if _one_way(x, y - up + 1) and standable(x, y - up):
				out.append([x, y - up, Move.JUMP, 1.6 + up * 0.4])
				break
	var head1: bool = passable(x, y - 3)
	var head2: bool = head1 and passable(x, y - 4)
	for dx: int in DIRS:
		var nx: int = x + dx
		if standable(nx, y):
			out.append([nx, y, Move.WALK, 1.0 if _flags[_id(nx, y)] & F_HAZARD == 0 else 7.0])
		elif grounded and head1 and standable(nx, y - 1):
			out.append([nx, y - 1, Move.WALK, 1.4])
		elif grounded and head2 and standable(nx, y - 2):
			out.append([nx, y - 2, Move.JUMP, 3.0])
		elif grounded and head2 and passable(x, y - 5) and standable(nx, y - 3) and not passable(nx, y - 1):
			out.append([nx, y - 3, Move.JUMP, 4.5])
		elif _breakable_wall(nx, y):
			out.append([nx, y, Move.BREAK, _break_cost(nx, y)])
		var gap: bool = body_free(nx, y) and not support(nx, y + 1) and not climbable_at(nx, y)
		if not gap:
			continue
		for k: int in range(1, MAX_FALL_CELLS + 1):
			if not passable(nx, y + k):
				break
			if standable(nx, y + k):
				out.append([nx, y + k, Move.FALL, 1.0 + k * 0.3])
				break
		# Jumps across only over a real gap (walls are handled by the jump-up
		# edges above); checking every slope was the costliest part of a search.
		if grounded and head2:
			for dist: int in range(2, 5):
				for dy: int in [-1, 0, 1, 2]:
					if dist == 4 and dy < 1:
						continue
					var tx: int = x + dx * dist
					var ty: int = y + dy
					if standable(tx, ty) and _arc_clear(x, y, dx, dist, ty):
						out.append([tx, ty, Move.JUMP, dist + 2.0])
						break
	if grounded and _one_way(x, y + 1) and not _climb(x, y + 1):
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
	for k: int in 3:
		var r: int = y - k
		if passable(x, r):
			continue
		if _flags[_id(x, r)] & F_BREAK == 0:
			return false
		any = true
	return any


func _break_cost(x: int, y: int) -> float:
	var cost: float = 3.0
	for k: int in 3:
		if not passable(x, y - k):
			var id: int = _id(x, y - k)
			cost += KFBlocks.HP[id] * (6.0 if KFBlocks.is_natural(id) else 2.0)
	return cost
