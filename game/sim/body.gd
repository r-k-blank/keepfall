class_name KFBody
extends RefCounted
## Kinematic AABB movement against the block grid (no physics engine).
## Positions are the feet: bottom centre of the box, in art pixels.
## One-way surfaces: wooden platforms, scaffolds, the top rung of a ladder and
## the top of a door that belongs to the body's own team. `team` -1 means
## "no team": every door is solid. `leafy` bodies (Archers) also stand on the
## leaves of trees.

const T: int = KFBlocks.TILE
const STEP_HEIGHT: int = KFBlocks.TILE


static func rect_at(pos: Vector2, size: Vector2) -> Rect2:
	return Rect2(pos.x - size.x * 0.5, pos.y - size.y, size.x, size.y)


static func is_one_way(world: KFWorldGrid, x: int, y: int, team: int = -1, leafy: bool = false) -> bool:
	var id: int = world.get_block(x, y)
	if leafy:
		if id == KFBlocks.LEAVES:
			return true
		if id == KFBlocks.TRUNK:
			return world.get_block(x, y - 1) != KFBlocks.TRUNK
	if id == KFBlocks.PLATFORM or id == KFBlocks.SCAFFOLD:
		return true
	if id == KFBlocks.LADDER:
		return world.get_block(x, y - 1) != KFBlocks.LADDER
	if team >= 0 and KFBlocks.door_team(id) == team:
		return world.get_block(x, y - 1) != id
	return false


## `prev_bottom` is the feet height before a downward step, or INF to ignore
## one-way surfaces. `skip_row` disables one-way surfaces on one row (dropping).
static func blocked(world: KFWorldGrid, rect: Rect2, prev_bottom: float, skip_row: int, team: int = -1, leafy: bool = false) -> bool:
	var x0: int = floori(rect.position.x / T)
	var x1: int = floori((rect.end.x - 0.001) / T)
	var y0: int = floori(rect.position.y / T)
	var y1: int = floori((rect.end.y - 0.001) / T)
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			if KFBlocks.blocks_team(world.get_block(x, y), team):
				return true
			if y != skip_row and prev_bottom <= y * T + 0.01 and rect.end.y > y * T and is_one_way(world, x, y, team, leafy):
				return true
	return false


## Moves a box and returns {pos, vel, grounded, hit_wall, hit_ceiling, stepped}.
static func move(world: KFWorldGrid, pos: Vector2, vel: Vector2, size: Vector2, dt: float,
		can_step: bool, skip_row: int, team: int = -1, leafy: bool = false, step_height: int = STEP_HEIGHT) -> Dictionary:
	var p: Vector2 = pos
	var v: Vector2 = vel
	var result: Dictionary = {"grounded": false, "hit_wall": false, "hit_ceiling": false, "stepped": false}
	var dx: float = v.x * dt
	if absf(dx) > 0.0:
		var steps: int = ceili(absf(dx))
		var inc: float = dx / steps
		for i: int in steps:
			var cand: Vector2 = Vector2(p.x + inc, p.y)
			if not blocked(world, rect_at(cand, size), INF, skip_row, team):
				p = cand
				continue
			var lifted_ok: bool = false
			if can_step:
				for up: int in range(1, step_height + 1):
					var lifted: Vector2 = Vector2(cand.x, cand.y - up)
					if not blocked(world, rect_at(lifted, size), INF, skip_row, team) \
							and not blocked(world, rect_at(Vector2(p.x, p.y - up), size), INF, skip_row, team):
						p = lifted
						lifted_ok = true
						result["stepped"] = true
						break
			if not lifted_ok:
				v.x = 0.0
				result["hit_wall"] = true
				break
	var dy: float = v.y * dt
	if absf(dy) > 0.0:
		var steps_y: int = ceili(absf(dy))
		var inc_y: float = dy / steps_y
		for i: int in steps_y:
			var cand_y: Vector2 = Vector2(p.x, p.y + inc_y)
			var prev_bottom: float = p.y if inc_y > 0.0 else INF
			if blocked(world, rect_at(cand_y, size), prev_bottom, skip_row, team, leafy):
				if inc_y > 0.0:
					result["grounded"] = true
					p.y = floorf((cand_y.y - 0.001) / T) * T
				else:
					result["hit_ceiling"] = true
				v.y = 0.0
				break
			p = cand_y
	if not result["grounded"] and v.y >= 0.0:
		result["grounded"] = blocked(world, rect_at(p + Vector2(0.0, 1.0), size), p.y, skip_row, team, leafy)
	result["pos"] = p
	result["vel"] = v
	return result
