class_name KFSession
extends RefCounted
## One match worth of simulation: world, structure, players and falling chunks.
## Presentation reads state and drains `events`; it never mutates the session.

enum Place { OK, INVALID, OCCUPIED, OUT_OF_REACH, BODY, NO_SUPPORT, NO_RESOURCES }
enum Dig { OK, EMPTY, UNBREAKABLE, OUT_OF_REACH, NOT_EXPOSED }

const BUILD_REACH: float = 44.0
const DIG_REACH: float = 36.0
const DIG_INTERVAL: float = 0.24
const SWING_TIME: float = 0.21
const PLACE_INTERVAL: float = 0.14
const QUEUE_INTERVAL: float = 0.05
const MAX_QUEUE: int = 48
const PICK_DAMAGE: int = 1

var world: KFWorldGrid
var structure: KFStructure
var players: Array[KFPlayerSim] = []
var chunks: Array[KFFallingChunk] = []
var events: Array[Dictionary] = []
var spawn: Vector2 = Vector2.ZERO
var seed_text: String = ""
var tick: int = 0
var _next_chunk_id: int = 1


func setup(seed_value: String) -> void:
	world = KFWorldGrid.new()
	var meta: Dictionary = KFWorldGen.generate(world, seed_value)
	seed_text = meta["seed"]
	spawn = meta["spawn"]
	structure = KFStructure.new()
	for lost: Array in structure.setup(world):
		_spawn_chunk(lost)
	var player: KFPlayerSim = KFPlayerSim.new()
	player.pos = spawn
	players.append(player)


func step(dt: float, intents: Array[KFIntent]) -> void:
	tick += 1
	for i: int in players.size():
		var intent: KFIntent = intents[i] if i < intents.size() else KFIntent.new()
		var player: KFPlayerSim = players[i]
		player.step_motion(intent, dt, world)
		_step_tool(player, intent)
	_step_chunks(dt)


func take_events() -> Array[Dictionary]:
	var out: Array[Dictionary] = events
	events = []
	return out


# ------------------------------------------------------------------ rules
func can_place(player: KFPlayerSim, cell: Vector2i, block: int) -> int:
	if not world.in_bounds(cell.x, cell.y) or not KFBlocks.is_placed(block):
		return Place.INVALID
	if world.get_block(cell.x, cell.y) != KFBlocks.AIR:
		return Place.OCCUPIED
	if KFWorldGrid.cell_center(cell).distance_to(player.chest()) > BUILD_REACH:
		return Place.OUT_OF_REACH
	if KFBlocks.is_solid(block):
		var cell_rect: Rect2 = Rect2(cell.x * KFBlocks.TILE, cell.y * KFBlocks.TILE, KFBlocks.TILE, KFBlocks.TILE)
		for other: KFPlayerSim in players:
			if other.rect().intersects(cell_rect):
				return Place.BODY
		for chunk: KFFallingChunk in chunks:
			if chunk.world_rect().intersects(cell_rect):
				return Place.BODY
	if structure.strength_if_placed(cell, block) < 0:
		return Place.NO_SUPPORT
	if not player.can_afford(KFBlocks.cost(block)):
		return Place.NO_RESOURCES
	return Place.OK


func can_dig(player: KFPlayerSim, cell: Vector2i) -> int:
	var block: int = world.get_block(cell.x, cell.y)
	if not world.in_bounds(cell.x, cell.y) or block == KFBlocks.AIR:
		return Dig.EMPTY
	if not KFBlocks.is_breakable(block):
		return Dig.UNBREAKABLE
	if KFWorldGrid.cell_center(cell).distance_to(player.chest()) > DIG_REACH:
		return Dig.OUT_OF_REACH
	if KFBlocks.is_solid(block) and not world.is_exposed(cell.x, cell.y):
		return Dig.NOT_EXPOSED
	return Dig.OK


func place_block(player: KFPlayerSim, cell: Vector2i, block: int) -> bool:
	if can_place(player, cell, block) != Place.OK:
		return false
	player.pay(KFBlocks.cost(block))
	world.set_block(cell.x, cell.y, block)
	for lost: Array in structure.on_placed(cell):
		_spawn_chunk(lost)
	player.action_serial += 1
	events.append({"type": "placed", "cell": cell, "block": block})
	return true


## Removes a block (dig, explosion, ...), pays drops and resolves collapses.
func remove_block(cell: Vector2i, by: KFPlayerSim = null) -> void:
	var block: int = world.get_block(cell.x, cell.y)
	if block == KFBlocks.AIR or not world.in_bounds(cell.x, cell.y):
		return
	if by != null:
		by.earn(KFBlocks.drop(block))
	world.set_block(cell.x, cell.y, KFBlocks.AIR)
	events.append({"type": "broken", "cell": cell, "block": block})
	if block == KFBlocks.TRUNK:
		_fell_tree(cell, by)
	for lost: Array in structure.on_removed(cell):
		_spawn_chunk(lost)


# ------------------------------------------------------------------ smart cursor
func smart_dig_target(player: KFPlayerSim, aim: Vector2) -> Vector2i:
	var dir: Vector2 = aim.normalized() if aim.length() > 0.35 else Vector2(player.facing, 0.0)
	# Horizontal aim casts rays at chest, feet and head height and takes the
	# nearest diggable hit (ties prefer the earlier ray).
	var heights: Array[float] = [-10.0]
	if absf(dir.y) < 0.5:
		heights = [-12.0, -3.0, -18.0]
	var best: Vector2i = KFWorldGrid.cell_at(player.chest() + dir * 10.0)
	var best_d: float = INF
	for h: float in heights:
		var origin: Vector2 = player.pos + Vector2(0.0, h)
		var d: float = 4.0
		while d <= DIG_REACH + 4.0 and d < best_d:
			var cell: Vector2i = KFWorldGrid.cell_at(origin + dir * d)
			if world.get_block(cell.x, cell.y) != KFBlocks.AIR:
				if can_dig(player, cell) == Dig.OK:
					best = cell
					best_d = d
				break
			d += 2.0
	return best


func smart_place_target(player: KFPlayerSim, block: int, aim: Vector2) -> Vector2i:
	var t: int = KFBlocks.TILE
	var r: Rect2 = player.rect()
	var left: int = floori(r.position.x / t)
	var right: int = floori((r.end.x - 0.001) / t)
	var front: int = right + 1 if player.facing > 0 else left - 1
	var feet: int = floori((player.pos.y - 0.001) / t)
	var head: int = floori(r.position.y / t)
	var center_col: int = floori(player.pos.x / t)
	var candidates: Array[Vector2i] = []
	if aim.y > 0.5:
		candidates = [Vector2i(front, feet + 1), Vector2i(front, feet)]
	elif aim.y < -0.5:
		candidates = [Vector2i(center_col, head - 1), Vector2i(front, head - 1)]
	else:
		candidates = [Vector2i(front, feet), Vector2i(front, feet - 1), Vector2i(front, feet - 2), Vector2i(front, feet + 1)]
	for cell: Vector2i in candidates:
		if can_place(player, cell, block) == Place.OK:
			return cell
	return candidates[0]


# ------------------------------------------------------------------ internals
func _step_tool(player: KFPlayerSim, intent: KFIntent) -> void:
	var item: int = player.current_item()
	player.aim_active = false
	if item == KFPlayerSim.TOOL_PICKAXE:
		player.place_queue.clear()
		var wants_aim: bool = intent.use_held or intent.has_target
		if not wants_aim:
			return
		var target: Vector2i = intent.target_cell if intent.has_target else smart_dig_target(player, intent.aim)
		var check: int = can_dig(player, target)
		player.aim_active = true
		player.aim_cell = target
		player.aim_valid = check == Dig.OK
		if check != Dig.OK or not intent.use_held or player.tool_timer > 0.0:
			return
		player.tool_timer = DIG_INTERVAL
		player.swing_timer = SWING_TIME
		player.action_serial += 1
		var center_x: float = KFWorldGrid.cell_center(target).x
		if absf(center_x - player.pos.x) > 2.0:
			player.facing = 1 if center_x > player.pos.x else -1
		var block: int = world.get_block(target.x, target.y)
		events.append({"type": "dig_hit", "cell": target, "block": block})
		if world.add_damage(target.x, target.y, PICK_DAMAGE):
			remove_block(target, player)
		return

	for cell: Vector2i in intent.line_cells:
		if player.place_queue.size() < MAX_QUEUE and not player.place_queue.has(cell):
			player.place_queue.append(cell)
	if not player.place_queue.is_empty():
		if player.tool_timer > 0.0:
			return
		while not player.place_queue.is_empty():
			var queued: Vector2i = player.place_queue.pop_front()
			if place_block(player, queued, item):
				player.tool_timer = QUEUE_INTERVAL
				player.swing_timer = SWING_TIME * 0.6
				return
		return
	var explicit: bool = intent.has_target
	var target_cell: Vector2i = intent.target_cell if explicit else smart_place_target(player, item, intent.aim)
	if explicit or intent.use_held:
		player.aim_active = true
		player.aim_cell = target_cell
		player.aim_valid = can_place(player, target_cell, item) == Place.OK
	if intent.use_held and not explicit and player.tool_timer <= 0.0 and player.aim_valid:
		if place_block(player, target_cell, item):
			player.tool_timer = PLACE_INTERVAL
			player.swing_timer = SWING_TIME * 0.6


func _fell_tree(cut: Vector2i, by: KFPlayerSim) -> void:
	var top: int = cut.y
	var y: int = cut.y - 1
	while world.get_block(cut.x, y) == KFBlocks.TRUNK:
		top = y
		if by != null:
			by.earn(KFBlocks.drop(KFBlocks.TRUNK))
		world.set_block(cut.x, y, KFBlocks.AIR)
		events.append({"type": "broken", "cell": Vector2i(cut.x, y), "block": KFBlocks.TRUNK})
		y -= 1
	for yy: int in range(top - 4, top + 2):
		for xx: int in range(cut.x - 3, cut.x + 4):
			if world.get_block(xx, yy) == KFBlocks.LEAVES:
				world.set_block(xx, yy, KFBlocks.AIR)
				events.append({"type": "broken", "cell": Vector2i(xx, yy), "block": KFBlocks.LEAVES})


func _spawn_chunk(cells: Array) -> void:
	if cells.is_empty():
		return
	var min_cell: Vector2i = cells[0]
	for c: Vector2i in cells:
		min_cell = Vector2i(mini(min_cell.x, c.x), mini(min_cell.y, c.y))
	var entries: Array[Vector3i] = []
	for c: Vector2i in cells:
		entries.append(Vector3i(c.x - min_cell.x, c.y - min_cell.y, world.get_block(c.x, c.y)))
		world.set_block(c.x, c.y, KFBlocks.AIR)
		structure.clear(c)
	var chunk: KFFallingChunk = KFFallingChunk.new()
	chunk.id = _next_chunk_id
	_next_chunk_id += 1
	chunk.setup(min_cell, entries)
	chunks.append(chunk)
	events.append({"type": "chunk_spawned", "chunk": chunk})


func _step_chunks(dt: float) -> void:
	var remaining: Array[KFFallingChunk] = []
	for chunk: KFFallingChunk in chunks:
		if chunk.step(dt, world):
			events.append({"type": "chunk_shattered", "chunk": chunk})
		else:
			remaining.append(chunk)
	chunks = remaining
