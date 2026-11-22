class_name KFProjectile
extends RefCounted
## Arrows, rope arrows, bombs, catapult boulders and ballista bolts. Movement is stepped per pixel against the
## grid; hits on players are resolved by KFCombat, which owns the rules.

enum Kind { ARROW, BOMB, ROPE_ARROW, BOULDER, BOLT }

const ARROW_GRAVITY: float = 380.0
const BOMB_GRAVITY: float = 520.0
const BOULDER_GRAVITY: float = 420.0
const BOLT_GRAVITY: float = 130.0
const STUCK_LIFE: float = 3.0
const BOMB_FUSE: float = 2.2
const MAX_LIFE: float = 6.0

var id: int = 0
var kind: int = Kind.ARROW
var owner_id: int = -1
var team: int = 0
var pos: Vector2 = Vector2.ZERO
var prev_pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var damage: int = 1
var origin: Vector2 = Vector2.ZERO
var alive: bool = true
var stuck: bool = false
var life: float = MAX_LIFE
var fuse: float = BOMB_FUSE
var angle: float = 0.0
var stuck_cell: Vector2i = Vector2i.ZERO
var hit_ids: Array[int] = []       ## players a bolt already went through


func gravity() -> float:
	match kind:
		Kind.BOULDER:
			return BOULDER_GRAVITY
		Kind.BOLT:
			return BOLT_GRAVITY
	return ARROW_GRAVITY


## Moves the projectile. Returns true on the tick it hits a block.
func step(dt: float, world: KFWorldGrid) -> bool:
	prev_pos = pos
	life -= dt
	if kind == Kind.BOMB:
		fuse -= dt
		return _step_bomb(dt, world)
	if stuck:
		return false
	var vy_start: float = vel.y
	vel.y += gravity() * dt
	angle = angle + vel.x * dt * 0.05 if kind == Kind.BOULDER else vel.angle()
	var delta: Vector2 = Vector2(vel.x, (vy_start + vel.y) * 0.5) * dt
	var steps: int = maxi(1, ceili(delta.length() / 2.0))
	var inc: Vector2 = delta / steps
	for i: int in steps:
		var next: Vector2 = pos + inc
		var cell: Vector2i = KFWorldGrid.cell_at(next)
		if KFBlocks.blocks_team(world.get_block(cell.x, cell.y), team):
			stuck = true
			stuck_cell = cell
			vel = Vector2.ZERO
			life = STUCK_LIFE
			return true
		pos = next
	return false


func _step_bomb(dt: float, world: KFWorldGrid) -> bool:
	vel.y = minf(vel.y + BOMB_GRAVITY * dt, 400.0)
	var hit: bool = false
	var dx: float = vel.x * dt
	if _solid_at(world, pos + Vector2(dx, 0.0)):
		vel.x *= -0.4
		hit = true
	else:
		pos.x += dx
	var dy: float = vel.y * dt
	if _solid_at(world, pos + Vector2(0.0, dy)):
		if vel.y > 0.0:
			vel.x *= 0.3
		vel.y *= -0.35
		if absf(vel.y) < 25.0:
			vel.y = 0.0
		hit = true
	else:
		pos.y += dy
	angle += vel.x * dt * 0.2
	return hit


func _solid_at(world: KFWorldGrid, p: Vector2) -> bool:
	var cell: Vector2i = KFWorldGrid.cell_at(p)
	var id_: int = world.get_block(cell.x, cell.y)
	return KFBlocks.blocks_team(id_, team) or id_ == KFBlocks.PLATFORM
