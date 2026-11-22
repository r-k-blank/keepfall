class_name KFPlayerSim
extends RefCounted
## Player state and movement. Tools, combat and rules are resolved by
## KFSession and KFCombat, which own the world rules.

const TOOL_PICKAXE: int = KFItems.PICKAXE
const SIZE: Vector2 = Vector2(7, 20)
const CHEST: float = 12.0
const RUN_SPEED: float = 70.0
const GROUND_ACCEL: float = 700.0
const GROUND_DECEL: float = 950.0
const AIR_ACCEL: float = 480.0
const AIR_DECEL: float = 260.0
const STUN_DECEL: float = 220.0
const GRAVITY: float = 720.0
const JUMP_SPEED: float = 172.0
const JUMP_CUT: float = 0.5
const MAX_FALL: float = 340.0
const COYOTE_TIME: float = 0.1
const JUMP_BUFFER_TIME: float = 0.12
const CLIMB_SPEED: float = 48.0
const DROP_TIME: float = 0.25
const DEADZONE: float = 0.2
## Landing faster than this hurts (about 8 tiles of free fall).
const FALL_HURT_SPEED: float = 300.0
const SHIELD_SLOW: float = 0.45
const CHARGE_SLOW: float = 0.75
const FLAG_SLOW: float = 0.95
const SPIKE_SLOW: float = 0.5
## A second jump off a wall the body is pushing against (once per airtime).
## Together with a normal jump it clears three tiles, not four.
const WALL_HOP_SPEED: float = 120.0

var id: int = 0
var name: String = "YOU"
var is_bot: bool = false
var team: int = 0
var cls: int = KFClasses.BUILDER
var next_cls: int = KFClasses.BUILDER
var pos: Vector2 = Vector2.ZERO
var prev_pos: Vector2 = Vector2.ZERO   ## position at the start of the last step (render interpolation)
var vel: Vector2 = Vector2.ZERO
var facing: int = 1
var grounded: bool = false
var climbing: bool = false
var coyote: float = 0.0
var jump_buffer: float = 0.0
var jump_cut_ready: bool = false
var drop_row: int = -1
var drop_timer: float = 0.0
var wall_hops: int = 0

# health and life cycle
var health: int = 6
var max_health: int = 6
var alive: bool = true
var respawn_timer: float = 0.0
var invuln: float = 0.0
var stun: float = 0.0
var hurt_flash: float = 0.0        ## presentation hint, counts down after a hit
var pending_fall_damage: int = 0
var carrying: int = -1             ## team index of the carried flag, -1 none
var spike_timer: float = 0.0       ## time until spikes may hurt again
var in_spikes: bool = false
var machine: int = -1              ## id of the siege engine this player crews
var reveal_timer: float = 0.0      ## an Archer who just shot or was hit is visible in the leaves

# combat
var attack: int = 0                ## KFCombat.Attack
var attack_t: float = 0.0
var attack_hit: bool = false
var attack_hits: Array[int] = []
var charge: float = 0.0
var charging: bool = false
var shielding: bool = false
var cooldown: float = 0.0
var special_cd: float = 0.0
var rush_timer: float = 0.0
var bombs: int = 0
var prev_use: bool = false
var prev_secondary: bool = false
var aim_dir: Vector2 = Vector2.RIGHT
var aim_manual: bool = false       ## aim_dir was set by the player during this draw

# building
var hotbar: Array[int] = [TOOL_PICKAXE, KFBlocks.WOOD_BLOCK, KFBlocks.STONE_BLOCK, KFBlocks.PLATFORM, KFBlocks.LADDER]
var selected: int = 0
var inventory: Dictionary = {"wood": 60, "stone": 30, "gold": 0, "coal": 0, "iron": 0}
## Shared by the whole team (same Dictionary object): what Knights and Archers
## gather goes here and Builders spend from it.
var stash: Dictionary = {}
var tool_timer: float = 0.0
var swing_timer: float = 0.0
var repair_timer: float = 0.0
var action_serial: int = 0          ## increments on every hit/placement (drives animation)
var place_queue: Array[Vector2i] = []
var blueprint_job: Array[Vector3i] = []
var prev_use_blueprint: bool = false
var aim_cell: Vector2i = Vector2i.ZERO
var aim_valid: bool = false
var aim_active: bool = false

# match stats
var kills: int = 0
var deaths: int = 0
var captures: int = 0
var blocks_placed: int = 0


func current_item() -> int:
	return hotbar[clampi(selected, 0, hotbar.size() - 1)]


func chest() -> Vector2:
	return pos + Vector2(0.0, -CHEST)


func rect() -> Rect2:
	return KFBody.rect_at(pos, SIZE)


## True for classes that climb trunks and stand on leaves.
func tree_climber() -> bool:
	return cls == KFClasses.ARCHER


## Own supplies plus the team stash.
func supply(key: String) -> int:
	return int(inventory.get(key, 0)) + int(stash.get(key, 0))


func can_afford(cost: Dictionary) -> bool:
	for key: String in cost:
		if supply(key) < int(cost[key]):
			return false
	return true


## Pays from the own supplies first, the rest from the team stash.
func pay(cost: Dictionary) -> void:
	for key: String in cost:
		var need: int = int(cost[key])
		var own: int = mini(need, int(inventory.get(key, 0)))
		inventory[key] = int(inventory.get(key, 0)) - own
		if need > own:
			stash[key] = int(stash.get(key, 0)) - (need - own)


## Builders carry what they gather; Knights and Archers hand it to the team.
func earn(gain: Dictionary) -> void:
	for key: String in gain:
		var store: Dictionary = inventory if cls == KFClasses.BUILDER else stash
		store[key] = int(store.get(key, 0)) + int(gain[key])


## Resets class-dependent state for a (re)spawn at `at`.
func spawn_as(new_cls: int, at: Vector2) -> void:
	cls = new_cls
	next_cls = new_cls
	max_health = KFClasses.MAX_HEALTH[cls]
	health = max_health
	alive = true
	pos = at
	prev_pos = at
	vel = Vector2.ZERO
	grounded = false
	climbing = false
	stun = 0.0
	invuln = 1.5
	hurt_flash = 0.0
	pending_fall_damage = 0
	carrying = -1
	spike_timer = 0.0
	in_spikes = false
	machine = -1
	reveal_timer = 0.0
	attack = 0
	attack_t = 0.0
	charge = 0.0
	charging = false
	shielding = false
	cooldown = 0.0
	special_cd = 0.0
	rush_timer = 0.0
	bombs = KFClasses.KNIGHT_BOMBS if cls == KFClasses.KNIGHT else 0
	hotbar = KFClasses.hotbar(cls, team)
	selected = 0
	place_queue.clear()
	blueprint_job.clear()
	aim_active = false
	if cls == KFClasses.BUILDER:
		for key: String in KFClasses.BUILDER_KIT:
			inventory[key] = maxi(int(inventory.get(key, 0)), int(KFClasses.BUILDER_KIT[key]))


func speed_factor() -> float:
	var f: float = KFClasses.SPEED[cls]
	if shielding:
		f *= SHIELD_SLOW
	elif charging:
		f *= CHARGE_SLOW
	if carrying >= 0:
		f *= FLAG_SLOW
	if in_spikes:
		f *= SPIKE_SLOW
	return f


func tick_timers(dt: float) -> void:
	tool_timer = maxf(0.0, tool_timer - dt)
	swing_timer = maxf(0.0, swing_timer - dt)
	drop_timer = maxf(0.0, drop_timer - dt)
	coyote = maxf(0.0, coyote - dt)
	jump_buffer = maxf(0.0, jump_buffer - dt)
	invuln = maxf(0.0, invuln - dt)
	hurt_flash = maxf(0.0, hurt_flash - dt)
	stun = maxf(0.0, stun - dt)
	reveal_timer = maxf(0.0, reveal_timer - dt)
	spike_timer = maxf(0.0, spike_timer - dt)


func step_motion(intent: KFIntent, dt: float, world: KFWorldGrid) -> void:
	prev_pos = pos
	tick_timers(dt)
	if not alive:
		return
	if intent.select_slot >= 0 and intent.select_slot < hotbar.size():
		selected = intent.select_slot

	in_spikes = spike_cell(world).x >= 0
	var controlled: bool = stun <= 0.0
	var mx: float = clampf(intent.move.x, -1.0, 1.0) if controlled else 0.0
	var my: float = clampf(intent.move.y, -1.0, 1.0) if controlled else 0.0
	if absf(mx) < DEADZONE:
		mx = 0.0
	if mx != 0.0 and attack == 0 and rush_timer <= 0.0:
		facing = 1 if mx > 0.0 else -1

	var on_ladder: bool = _overlaps_climbable(world)
	var below: int = world.get_block(floori(pos.x / KFBlocks.TILE), floori(pos.y / KFBlocks.TILE))
	var leafy: bool = tree_climber()
	var ladder_below: bool = KFBlocks.climbable_by(below, leafy)
	if not climbing:
		if on_ladder and my < -0.5:
			climbing = true
		elif ladder_below and grounded and my > 0.5:
			climbing = true
			drop_row = floori(pos.y / KFBlocks.TILE)
			drop_timer = DROP_TIME
	elif not on_ladder and not ladder_below:
		climbing = false

	if intent.jump_pressed and controlled:
		jump_buffer = JUMP_BUFFER_TIME
	if grounded or climbing:
		coyote = COYOTE_TIME if grounded else coyote
		wall_hops = 1
	if jump_buffer > 0.0 and (coyote > 0.0 or climbing) and controlled:
		vel.y = -JUMP_SPEED
		jump_buffer = 0.0
		coyote = 0.0
		climbing = false
		grounded = false
		jump_cut_ready = true
	elif jump_buffer > 0.0 and controlled and not grounded and wall_hops > 0 and mx != 0.0 \
			and vel.y > -60.0 and _touching_wall(world, 1 if mx > 0.0 else -1):
		vel.y = -WALL_HOP_SPEED
		wall_hops -= 1
		jump_buffer = 0.0
		jump_cut_ready = false
	if jump_cut_ready and not intent.jump_held and vel.y < -40.0:
		vel.y *= JUMP_CUT
		jump_cut_ready = false
	if vel.y >= 0.0:
		jump_cut_ready = false

	var speed: float = RUN_SPEED * speed_factor()
	var vy_start: float = vel.y
	if rush_timer > 0.0:
		rush_timer = maxf(0.0, rush_timer - dt)
		vel.x = facing * KFCombat.RUSH_SPEED
		vel.y = minf(vel.y + GRAVITY * dt, MAX_FALL)
	elif climbing:
		vel.x = mx * speed * 0.5
		vel.y = my * CLIMB_SPEED if absf(my) > DEADZONE else 0.0
	else:
		var target: float = mx * speed
		var accel: float
		if not controlled:
			accel = STUN_DECEL
		elif grounded:
			accel = GROUND_ACCEL if mx != 0.0 else GROUND_DECEL
		else:
			accel = AIR_ACCEL if mx != 0.0 else AIR_DECEL
		vel.x = move_toward(vel.x, target, accel * dt)
		vel.y = minf(vel.y + GRAVITY * dt, MAX_FALL)
		if grounded and my > 0.6 and drop_timer <= 0.0:
			var row: int = floori(pos.y / KFBlocks.TILE)
			if KFBody.is_one_way(world, floori(pos.x / KFBlocks.TILE), row, team, leafy):
				drop_row = row
				drop_timer = DROP_TIME

	var fall_speed: float = vel.y
	var was_grounded: bool = grounded
	var skip: int = drop_row if drop_timer > 0.0 else -1
	# Trapezoidal step (average of start and end velocity): exact under
	# constant gravity, so jump heights are the same at any tick rate.
	var move_vel: Vector2 = vel if climbing else Vector2(vel.x, (vy_start + vel.y) * 0.5)
	var res: Dictionary = KFBody.move(world, pos, move_vel, SIZE, dt, grounded and not climbing, skip, team, leafy)
	pos = res["pos"]
	var res_vel: Vector2 = res["vel"]
	vel.x = res_vel.x
	if res_vel.y == 0.0 and move_vel.y != 0.0:
		vel.y = 0.0
	grounded = res["grounded"]
	if grounded and not was_grounded and not climbing and fall_speed >= FALL_HURT_SPEED:
		pending_fall_damage = 1 + int((fall_speed - FALL_HURT_SPEED) / 20.0)
	if climbing and grounded and my > 0.5 and not _overlaps_climbable(world):
		climbing = false


## The enemy spike cell under this body, or (-1, -1).
func spike_cell(world: KFWorldGrid) -> Vector2i:
	var row: int = floori((pos.y - 1.0) / KFBlocks.TILE)
	for x: int in [floori(pos.x / KFBlocks.TILE), floori((pos.x - SIZE.x * 0.5) / KFBlocks.TILE), floori((pos.x + SIZE.x * 0.5 - 0.01) / KFBlocks.TILE)]:
		var owner: int = KFBlocks.spike_team(world.get_block(x, row))
		if owner >= 0 and owner != team:
			return Vector2i(x, row)
	return Vector2i(-1, -1)


func _touching_wall(world: KFWorldGrid, dir: int) -> bool:
	return KFBody.blocked(world, KFBody.rect_at(pos + Vector2(dir * 1.0, 0.0), SIZE), INF, -1, team)


func _overlaps_climbable(world: KFWorldGrid) -> bool:
	var r: Rect2 = rect()
	var x: int = floori(pos.x / KFBlocks.TILE)
	for y: int in range(floori(r.position.y / KFBlocks.TILE), floori((r.end.y - 0.001) / KFBlocks.TILE) + 1):
		if KFBlocks.climbable_by(world.get_block(x, y), tree_climber()):
			return true
	return false
