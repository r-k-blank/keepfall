class_name KFPlayerSim
extends RefCounted
## Player movement state. Tool use is resolved by KFSession, which owns the world rules.

const TOOL_PICKAXE: int = -1
const SIZE: Vector2 = Vector2(7, 20)
const CHEST: float = 12.0
const RUN_SPEED: float = 70.0
const GROUND_ACCEL: float = 700.0
const GROUND_DECEL: float = 950.0
const AIR_ACCEL: float = 480.0
const AIR_DECEL: float = 260.0
const GRAVITY: float = 720.0
const JUMP_SPEED: float = 172.0
const JUMP_CUT: float = 0.5
const MAX_FALL: float = 340.0
const COYOTE_TIME: float = 0.1
const JUMP_BUFFER_TIME: float = 0.12
const CLIMB_SPEED: float = 48.0
const DROP_TIME: float = 0.25
const DEADZONE: float = 0.2

var id: int = 0
var team: String = "red"
var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: int = 1
var grounded: bool = false
var climbing: bool = false
var coyote: float = 0.0
var jump_buffer: float = 0.0
var jump_cut_ready: bool = false
var drop_row: int = -1
var drop_timer: float = 0.0

var hotbar: Array[int] = [TOOL_PICKAXE, KFBlocks.WOOD_BLOCK, KFBlocks.STONE_BLOCK, KFBlocks.PLATFORM, KFBlocks.LADDER]
var selected: int = 0
var inventory: Dictionary = {"wood": 60, "stone": 30, "gold": 0}
var tool_timer: float = 0.0
var swing_timer: float = 0.0
var action_serial: int = 0          ## increments on every hit/placement (drives animation)
var place_queue: Array[Vector2i] = []
var aim_cell: Vector2i = Vector2i.ZERO
var aim_valid: bool = false
var aim_active: bool = false


func current_item() -> int:
	return hotbar[clampi(selected, 0, hotbar.size() - 1)]


func chest() -> Vector2:
	return pos + Vector2(0.0, -CHEST)


func rect() -> Rect2:
	return KFBody.rect_at(pos, SIZE)


func can_afford(cost: Dictionary) -> bool:
	for key: String in cost:
		if int(inventory.get(key, 0)) < int(cost[key]):
			return false
	return true


func pay(cost: Dictionary) -> void:
	for key: String in cost:
		inventory[key] = int(inventory.get(key, 0)) - int(cost[key])


func earn(gain: Dictionary) -> void:
	for key: String in gain:
		inventory[key] = int(inventory.get(key, 0)) + int(gain[key])


func step_motion(intent: KFIntent, dt: float, world: KFWorldGrid) -> void:
	tool_timer = maxf(0.0, tool_timer - dt)
	swing_timer = maxf(0.0, swing_timer - dt)
	drop_timer = maxf(0.0, drop_timer - dt)
	coyote = maxf(0.0, coyote - dt)
	jump_buffer = maxf(0.0, jump_buffer - dt)
	if intent.select_slot >= 0 and intent.select_slot < hotbar.size():
		selected = intent.select_slot

	var mx: float = clampf(intent.move.x, -1.0, 1.0)
	var my: float = clampf(intent.move.y, -1.0, 1.0)
	if absf(mx) < DEADZONE:
		mx = 0.0
	if mx != 0.0:
		facing = 1 if mx > 0.0 else -1

	var on_ladder: bool = _overlaps(world, KFBlocks.LADDER)
	var ladder_below: bool = world.get_block(floori(pos.x / KFBlocks.TILE), floori(pos.y / KFBlocks.TILE)) == KFBlocks.LADDER
	if not climbing:
		if on_ladder and my < -0.5:
			climbing = true
		elif ladder_below and grounded and my > 0.5:
			climbing = true
			drop_row = floori(pos.y / KFBlocks.TILE)
			drop_timer = DROP_TIME
	elif not on_ladder and not ladder_below:
		climbing = false

	if intent.jump_pressed:
		jump_buffer = JUMP_BUFFER_TIME
	if grounded:
		coyote = COYOTE_TIME
	if jump_buffer > 0.0 and (coyote > 0.0 or climbing):
		vel.y = -JUMP_SPEED
		jump_buffer = 0.0
		coyote = 0.0
		climbing = false
		grounded = false
		jump_cut_ready = true
	if jump_cut_ready and not intent.jump_held and vel.y < -40.0:
		vel.y *= JUMP_CUT
		jump_cut_ready = false
	if vel.y >= 0.0:
		jump_cut_ready = false

	if climbing:
		vel.x = mx * RUN_SPEED * 0.5
		vel.y = my * CLIMB_SPEED if absf(my) > DEADZONE else 0.0
	else:
		var target: float = mx * RUN_SPEED
		var accel: float
		if grounded:
			accel = GROUND_ACCEL if mx != 0.0 else GROUND_DECEL
		else:
			accel = AIR_ACCEL if mx != 0.0 else AIR_DECEL
		vel.x = move_toward(vel.x, target, accel * dt)
		vel.y = minf(vel.y + GRAVITY * dt, MAX_FALL)
		if grounded and my > 0.6 and drop_timer <= 0.0:
			var row: int = floori(pos.y / KFBlocks.TILE)
			if KFBody.is_one_way(world, floori(pos.x / KFBlocks.TILE), row):
				drop_row = row
				drop_timer = DROP_TIME

	var skip: int = drop_row if drop_timer > 0.0 else -1
	var res: Dictionary = KFBody.move(world, pos, vel, SIZE, dt, grounded and not climbing, skip)
	pos = res["pos"]
	vel = res["vel"]
	grounded = res["grounded"]
	if climbing and grounded and my > 0.5 and not _overlaps(world, KFBlocks.LADDER):
		climbing = false


func _overlaps(world: KFWorldGrid, block: int) -> bool:
	var r: Rect2 = rect()
	var x: int = floori(pos.x / KFBlocks.TILE)
	for y: int in range(floori(r.position.y / KFBlocks.TILE), floori((r.end.y - 0.001) / KFBlocks.TILE) + 1):
		if world.get_block(x, y) == block:
			return true
	return false
