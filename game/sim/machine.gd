class_name KFMachine
extends RefCounted
## A siege engine on wheels. Builders place it; any teammate next to it can
## take the crew seat, push it and fire it:
##   CATAPULT  lobs boulders that blast buildings (charge = power)
##   BALLISTA  shoots fast bolts that go through several enemies
##   RAM       batters whatever is in front, under a roof that stops arrows
## Positions are the bottom centre, like bodies.

enum Kind { CATAPULT, BALLISTA, RAM }

const COUNT: int = 3
const NAMES: PackedStringArray = ["catapult", "ballista", "ram"]
const LABELS: PackedStringArray = ["CATAPULT", "BALLISTA", "RAM"]
const COSTS: Array[Dictionary] = [{"wood": 40, "iron": 8}, {"wood": 25, "iron": 6}, {"wood": 35, "iron": 4}]
const MAX_HP: PackedInt32Array = [30, 18, 40]
const SIZES: Array[Vector2] = [Vector2(20, 14), Vector2(15, 13), Vector2(22, 16)]
## Cells a machine needs: level ground this wide, two rows free.
const CELLS: PackedInt32Array = [3, 2, 3]
const RELOAD: PackedFloat32Array = [4.2, 1.9, 1.3]
const CHARGE_TIME: PackedFloat32Array = [1.1, 0.7, 0.0]
const PUSH_SPEED: PackedFloat32Array = [22.0, 26.0, 40.0]
const MAX_PER_TEAM: int = 4
const MOUNT_RANGE: float = 20.0
## Engines are hauled over steps of two blocks, so any walkable slope works.
const STEP: int = 17
const GRAVITY: float = 720.0
## Time for the arm, string or log to complete its blow (presentation).
const SWING_TIME: float = 0.3

const BOULDER_SPEED: Vector2 = Vector2(150.0, 335.0)     ## at no and at full charge
const BOULDER_RADIUS: float = 22.0
const BOULDER_BLOCK_DAMAGE: int = 7
const BOULDER_PLAYER_DAMAGE: int = 6
const BOULDER_KNOCK: float = 190.0
const BOLT_SPEED: Vector2 = Vector2(260.0, 440.0)
const BOLT_DAMAGE: int = 5
const BOLT_BLOCK_DAMAGE: int = 5
const BOLT_PIERCE: int = 3
const BOLT_KNOCK: float = 150.0
const RAM_REACH: float = 12.0
const RAM_BLOCK_DAMAGE: int = 7
const RAM_PLAYER_DAMAGE: int = 4

var id: int = 0
var kind: int = Kind.CATAPULT
var team: int = 0
var pos: Vector2 = Vector2.ZERO
var prev_pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: int = 1
var hp: int = 10
var crew: int = -1
var push: float = 0.0
var charge: float = 0.0            ## 0..1
var reload: float = 0.0
var swing: float = 0.0             ## counts down after a shot
var hit_flash: float = 0.0
var aim: Vector2 = Vector2.RIGHT
var roll: float = 0.0              ## distance rolled (wheels)


func setup(machine_id: int, machine_kind: int, for_team: int, at: Vector2, face: int) -> void:
	id = machine_id
	kind = machine_kind
	team = for_team
	pos = at
	prev_pos = at
	facing = face
	hp = MAX_HP[kind]
	aim = Vector2(face, -1.0).normalized() if kind == Kind.CATAPULT else Vector2(face, 0.0)


func rect() -> Rect2:
	return KFBody.rect_at(pos, SIZES[kind])


func seat() -> Vector2:
	return pos + Vector2(-facing * (SIZES[kind].x * 0.5 + 1.0 if kind != Kind.RAM else 3.0), 0.0)


func muzzle() -> Vector2:
	match kind:
		Kind.CATAPULT:
			return pos + Vector2(facing * 2.0, -19.0)
		Kind.BALLISTA:
			return pos + Vector2(facing * 2.0, -10.0) + aim * 8.0
	return pos + Vector2(facing * 11.0, -8.0)


static func projectile_gravity(machine_kind: int) -> float:
	return KFProjectile.BOULDER_GRAVITY if machine_kind == Kind.CATAPULT else KFProjectile.BOLT_GRAVITY


func shot_speed() -> float:
	var span: Vector2 = BOULDER_SPEED if kind == Kind.CATAPULT else BOLT_SPEED
	return lerpf(span.x, span.y, charge)


## Rolls and falls. Walls, doors and steep steps stop it.
func step(dt: float, world: KFWorldGrid) -> void:
	prev_pos = pos
	reload = maxf(0.0, reload - dt)
	swing = maxf(0.0, swing - dt)
	hit_flash = maxf(0.0, hit_flash - dt)
	vel.x = move_toward(vel.x, push * PUSH_SPEED[kind], 160.0 * dt)
	vel.y = minf(vel.y + GRAVITY * dt, 360.0)
	var grounded: bool = KFBody.blocked(world, KFBody.rect_at(pos + Vector2(0, 1), SIZES[kind]), pos.y, -1, team)
	var res: Dictionary = KFBody.move(world, pos, vel, SIZES[kind], dt, grounded, -1, team, false, STEP)
	var moved: Vector2 = res["pos"]
	roll += absf(moved.x - pos.x)
	pos = moved
	vel = res["vel"]
	push = 0.0


## Crew input for one tick. Returns true when a shot or blow is released.
func operate(intent: KFIntent, manual_aim: Vector2, dt: float) -> bool:
	if absf(intent.move.x) > 0.3 and charge <= 0.0:
		push = clampf(intent.move.x, -1.0, 1.0)
		facing = 1 if intent.move.x > 0.0 else -1
	if manual_aim.length() > 0.3:
		aim = manual_aim.normalized()
		if absf(aim.x) > 0.1:
			facing = 1 if aim.x > 0.0 else -1
	elif signf(aim.x) != float(facing):
		aim.x = -aim.x
	if reload > 0.0:
		charge = 0.0
		return false
	if CHARGE_TIME[kind] <= 0.0:
		return intent.use_held
	if intent.use_held:
		charge = minf(1.0, charge + dt / CHARGE_TIME[kind])
		return false
	return charge > 0.0


func fired() -> void:
	reload = RELOAD[kind]
	swing = SWING_TIME
	charge = 0.0
