class_name KFSession
extends RefCounted
## One match worth of simulation: world, structure, players, projectiles and
## falling chunks, plus an optional game mode (KFConquest). Presentation reads
## state and drains `events`; it never mutates the session.

enum Place { OK, INVALID, OCCUPIED, OUT_OF_REACH, BODY, NO_SUPPORT, NO_RESOURCES, ZONE }
enum Dig { OK, EMPTY, UNBREAKABLE, OUT_OF_REACH, NOT_EXPOSED }

const BUILD_REACH: float = 52.0
const DIG_REACH: float = 36.0
const DIG_INTERVAL: float = 0.24
const SWING_TIME: float = 0.21
const PLACE_INTERVAL: float = 0.14
const QUEUE_INTERVAL: float = 0.05
const BLUEPRINT_INTERVAL: float = 0.15
const MAX_QUEUE: int = 48
const PICK_DAMAGE: int = 1
const SANDBOX_RESPAWN: float = 3.0
const MAX_PROJECTILES: int = 60
## A felled tree topples for this long, then strikes everyone in its lane.
const TREE_FALL_TIME: float = 0.9
const KEG_FUSE: float = 1.3
const KEG_RADIUS: float = 38.0
const KEG_BLOCK_DAMAGE: int = 10
const KEG_PLAYER_DAMAGE: int = 9
const SPIKE_INTERVAL: float = 0.7
## Archers in the leaves are invisible to enemies farther than this.
const HIDE_RANGE: float = 34.0
const REVEAL_TIME: float = 1.5

var world: KFWorldGrid
var structure: KFStructure
var mode: KFConquest = null
var players: Array[KFPlayerSim] = []
var chunks: Array[KFFallingChunk] = []
var projectiles: Array[KFProjectile] = []
var temp_blocks: Array[Dictionary] = []
## Supplies shared by each team (see KFPlayerSim.stash).
var team_stash: Array[Dictionary] = [{}, {}]
var falling_trees: Array[Dictionary] = []
var lit_kegs: Array[Dictionary] = []
var machines: Array[KFMachine] = []
var _next_machine_id: int = 1
var _batching: bool = false
var _batch: Array[Vector2i] = []
var events: Array[Dictionary] = []
var spawn: Vector2 = Vector2.ZERO
var seed_text: String = ""
var biome: String = "greenvale"
## Time of day, visual only (KFMapGen.SKIES).
var sky: String = "day"
var tick: int = 0
var last_dt: float = 1.0 / 30.0
## Path searches bots may still run this tick (refilled by KFMatch each tick).
var nav_tokens: int = 1
var _next_chunk_id: int = 1
var _next_projectile_id: int = 1
var _empty_intent: KFIntent = KFIntent.new()


## Sandbox: the Phase 0 test map with one Builder.
func setup(seed_value: String) -> void:
	world = KFWorldGrid.new()
	var meta: Dictionary = KFWorldGen.generate(world, seed_value)
	seed_text = meta["seed"]
	spawn = meta["spawn"]
	_setup_structure()
	var player: KFPlayerSim = add_player(0, KFClasses.BUILDER, "YOU", false)
	player.pos = spawn
	player.invuln = 0.0


## Conquest: symmetric map, two teams and flags. Players are added by the caller
## (see KFMatch) and spawned with spawn_all().
## Siege: the Conquest map, a ready castle and a Throne for the defenders.
func setup_siege(seed_value: String, settings: Dictionary = {}) -> void:
	world = KFWorldGrid.new()
	var meta: Dictionary = KFMapGen.conquest(world, seed_value)
	seed_text = meta["seed"]
	biome = String(meta.get("biome", "greenvale"))
	sky = String(meta.get("sky", "day"))
	_setup_structure()
	mode = KFSiege.new()
	mode.setup(self, meta, settings)
	spawn = mode.spawn_point(0)


## Training: the course for one class, its dummies are added by KFMatch.
func setup_training(cls: int) -> void:
	world = KFWorldGrid.new()
	var meta: Dictionary = KFMapGen.training(world, cls)
	seed_text = meta["seed"]
	biome = String(meta["biome"])
	sky = String(meta["sky"])
	_setup_structure()
	mode = KFTraining.new()
	mode.setup(self, meta, {"class": cls})
	spawn = mode.spawn_point(0)


## Duel: a small arena, two sides, best of three rounds.
func setup_duel(seed_value: String, settings: Dictionary = {}) -> void:
	world = KFWorldGrid.new()
	var meta: Dictionary = KFMapGen.duel(world, seed_value)
	seed_text = meta["seed"]
	biome = String(meta.get("biome", "greenvale"))
	sky = String(meta.get("sky", "day"))
	_setup_structure()
	mode = KFDuel.new()
	mode.setup(self, meta, settings)
	spawn = mode.spawn_point(0)


func setup_conquest(seed_value: String, settings: Dictionary = {}) -> void:
	world = KFWorldGrid.new()
	var meta: Dictionary = KFMapGen.conquest(world, seed_value)
	seed_text = meta["seed"]
	biome = String(meta.get("biome", "greenvale"))
	sky = String(meta.get("sky", "day"))
	_setup_structure()
	mode = KFConquest.new()
	mode.setup(self, meta, settings)
	spawn = mode.spawn_point(0)


## A hand-made world (rule tests). No players are added.
func setup_world(grid: KFWorldGrid, spawn_pos: Vector2) -> void:
	world = grid
	seed_text = "CUSTOM"
	spawn = spawn_pos
	_setup_structure()


func _setup_structure() -> void:
	structure = KFStructure.new()
	for lost: Array in structure.setup(world):
		_spawn_chunk(lost, -1)


func add_player(team: int, cls: int, player_name: String, bot: bool) -> KFPlayerSim:
	var p: KFPlayerSim = KFPlayerSim.new()
	p.id = players.size()
	p.team = team
	p.name = player_name
	p.is_bot = bot
	p.stash = team_stash[clampi(team, 0, 1)]
	p.spawn_as(cls, spawn)
	players.append(p)
	return p


func spawn_all() -> void:
	for p: KFPlayerSim in players:
		p.spawn_as(p.next_cls, respawn_point(p))
		p.invuln = 0.0


func player_by_id(pid: int) -> KFPlayerSim:
	return players[pid] if pid >= 0 and pid < players.size() else null


func respawn_point(p: KFPlayerSim) -> Vector2:
	if mode is KFDuel:
		return mode.spawn_point(p.team)
	if mode is KFTraining:
		return (mode as KFTraining).dummy_spot(p) if p.team == 1 else (mode as KFTraining).checkpoint()
	if mode != null:
		var base: Vector2 = mode.spawn_point(p.team)
		var lane: int = (p.id % 3) - 1
		return base + Vector2(lane * 6.0, 0.0)
	return spawn


func step(dt: float, intents: Array[KFIntent]) -> void:
	tick += 1
	last_dt = dt
	var frozen: bool = mode != null and mode.phase == KFConquest.Phase.ENDED
	for i: int in players.size():
		var p: KFPlayerSim = players[i]
		var intent: KFIntent = intents[i] if i < intents.size() and not frozen else _empty_intent
		if intent.choose_class >= 0 and intent.choose_class < KFClasses.COUNT:
			_choose_class(p, intent.choose_class)
		if not p.alive:
			_step_dead(p, dt)
			continue
		if intent.respawn_request:
			kill(p, null)
			continue
		if p.machine >= 0 or intent.interact:
			_step_crew(p, intent, dt)
			if p.machine >= 0:
				continue
		p.step_motion(intent, dt, world)
		if mode != null:
			mode.constrain(p)
		_step_spikes(p)
		if not p.alive:
			continue
		KFCombat.step_player(self, p, intent, dt)
		if p.cls == KFClasses.BUILDER:
			_step_tool(p, intent)
			_step_blueprint(p)
		if p.pending_fall_damage > 0:
			var amount: int = p.pending_fall_damage
			p.pending_fall_damage = 0
			hit_player(p, amount, null, Vector2.ZERO, 0.0, false)
	_step_machines(dt)
	_step_projectiles(dt)
	_step_chunks(dt)
	_step_temp_blocks(dt)
	_step_falling_trees(dt)
	_step_kegs(dt)
	if mode != null:
		mode.step(dt)


func take_events() -> Array[Dictionary]:
	var out: Array[Dictionary] = events
	events = []
	return out


# ------------------------------------------------------------------ life and damage
## Applies damage from `attacker` (null for the world). Returns a KFCombat.Hit.
func hit_player(target: KFPlayerSim, amount: int, attacker: KFPlayerSim, dir: Vector2, knock: float,
		blockable: bool = true) -> int:
	if not target.alive or target.invuln > 0.0:
		return KFCombat.Hit.NONE
	if attacker != null and attacker != target and attacker.team == target.team:
		return KFCombat.Hit.NONE
	if mode != null and not mode.combat_allowed():
		return KFCombat.Hit.NONE
	if blockable and target.shielding and dir.x != 0.0 and signf(dir.x) == -target.facing:
		target.vel.x = dir.x * knock * 0.5
		events.append({"type": "blocked", "id": target.id, "pos": target.chest() + Vector2(target.facing * 4.0, 0.0)})
		return KFCombat.Hit.BLOCKED
	target.health -= amount
	target.hurt_flash = 0.2
	target.reveal_timer = REVEAL_TIME
	target.charging = false
	target.charge = 0.0
	target.attack = KFCombat.Attack.NONE
	if knock > 0.0:
		target.vel = Vector2(dir.x * knock, minf(target.vel.y, -knock * 0.45 + dir.y * knock * 0.5))
		target.grounded = false
		target.stun = maxf(target.stun, 0.12 + knock / 1500.0)
	events.append({"type": "hurt", "id": target.id, "amount": amount, "pos": target.chest(),
		"attacker": attacker.id if attacker != null else -1})
	if target.health <= 0:
		kill(target, attacker)
	return KFCombat.Hit.HIT


func kill(target: KFPlayerSim, killer: KFPlayerSim) -> void:
	target.alive = false
	target.health = 0
	target.deaths += 1
	target.respawn_timer = mode.respawn_time() if mode != null else SANDBOX_RESPAWN
	target.shielding = false
	target.charging = false
	target.attack = KFCombat.Attack.NONE
	target.rush_timer = 0.0
	target.place_queue.clear()
	target.blueprint_job.clear()
	target.aim_active = false
	_leave_machine(target)
	if mode != null and target.carrying >= 0:
		mode.drop_flag(target)
	if mode != null:
		mode.on_death(target)
	if killer != null and killer != target:
		killer.kills += 1
	events.append({"type": "killed", "victim": target.id, "killer": killer.id if killer != null and killer != target else -1,
		"pos": target.chest()})


func _step_dead(p: KFPlayerSim, dt: float) -> void:
	p.respawn_timer -= dt
	if p.respawn_timer <= 0.0:
		p.spawn_as(p.next_cls, respawn_point(p))
		events.append({"type": "respawned", "id": p.id})


func _choose_class(p: KFPlayerSim, cls: int) -> void:
	p.next_cls = cls
	if p.alive and cls != p.cls and (mode == null or mode.in_base(p)):
		var keep: Vector2 = p.pos
		p.spawn_as(cls, keep)
		p.invuln = 0.0
		events.append({"type": "class_changed", "id": p.id})


func damage_block(cell: Vector2i, amount: int, by: KFPlayerSim) -> void:
	var block: int = world.get_block(cell.x, cell.y)
	if not KFBlocks.is_breakable(block) or not world.in_bounds(cell.x, cell.y):
		return
	events.append({"type": "dig_hit", "cell": cell, "block": block})
	if block == KFBlocks.KEG:
		light_keg(cell, by)
		return
	if world.add_damage(cell.x, cell.y, amount):
		remove_block(cell, by)


## An Archer sitting in the leaves is hidden from enemies who are not close,
## until they shoot, draw or get hurt.
func hidden_from(viewer: KFPlayerSim, o: KFPlayerSim) -> bool:
	if o.cls != KFClasses.ARCHER or o.reveal_timer > 0.0 or o.charging:
		return false
	var c: Vector2i = KFWorldGrid.cell_at(o.chest())
	if world.get_block(c.x, c.y) != KFBlocks.LEAVES:
		return false
	return viewer.chest().distance_to(o.chest()) > HIDE_RANGE


# ------------------------------------------------------------------ hazards
## Enemy spikes slow and hurt whoever walks on them, more after a fall. They
## wear out with use.
func _step_spikes(p: KFPlayerSim) -> void:
	if not p.in_spikes or p.spike_timer > 0.0 or (mode != null and not mode.combat_allowed()):
		return
	p.spike_timer = SPIKE_INTERVAL
	var amount: int = 1 + (2 if p.pending_fall_damage > 0 else 0)
	if hit_player(p, amount, null, Vector2.ZERO, 0.0, false) == KFCombat.Hit.NONE:
		return
	var cell: Vector2i = p.spike_cell(world)
	if KFBlocks.spike_team(world.get_block(cell.x, cell.y)) >= 0:
		events.append({"type": "dig_hit", "cell": cell, "block": world.get_block(cell.x, cell.y)})
		if world.add_damage(cell.x, cell.y, 1):
			remove_block(cell, null)


func light_keg(cell: Vector2i, by: KFPlayerSim, fuse: float = KEG_FUSE) -> void:
	for k: Dictionary in lit_kegs:
		if k["cell"] == cell:
			k["t"] = minf(float(k["t"]), fuse)
			return
	lit_kegs.append({"cell": cell, "t": fuse, "by": by.id if by != null else -1})
	events.append({"type": "keg_lit", "cell": cell})


func _step_kegs(dt: float) -> void:
	if lit_kegs.is_empty():
		return
	var due: Array[Dictionary] = []
	var waiting: Array[Dictionary] = []
	for k: Dictionary in lit_kegs:
		var cell: Vector2i = k["cell"]
		if world.get_block(cell.x, cell.y) != KFBlocks.KEG:
			continue
		k["t"] = float(k["t"]) - dt
		if float(k["t"]) <= 0.0:
			due.append(k)
		else:
			waiting.append(k)
	lit_kegs = waiting
	for k: Dictionary in due:
		var cell: Vector2i = k["cell"]
		remove_block(cell, null)
		KFCombat.explode_at(self, KFWorldGrid.cell_center(cell), player_by_id(int(k["by"])), KEG_RADIUS,
			KEG_BLOCK_DAMAGE, KEG_PLAYER_DAMAGE, KFCombat.BOMB_KNOCK * 1.3)


func _step_falling_trees(dt: float) -> void:
	if falling_trees.is_empty():
		return
	var remaining: Array[Dictionary] = []
	for tree: Dictionary in falling_trees:
		tree["t"] = float(tree["t"]) + dt
		if float(tree["t"]) < TREE_FALL_TIME:
			remaining.append(tree)
			continue
		var base: Vector2i = tree["cell"]
		var dir: float = float(tree["dir"])
		var length: float = float(tree["height"]) * KFBlocks.TILE
		var foot: Vector2 = KFWorldGrid.cell_center(base)
		var lane: Rect2 = Rect2(minf(foot.x, foot.x + dir * length), foot.y - 20.0, length, 30.0)
		var by: KFPlayerSim = player_by_id(int(tree["by"]))
		for o: KFPlayerSim in players:
			if o.alive and o != by and lane.intersects(o.rect()):
				hit_player(o, clampi(1 + int(tree["height"]) / 3, 2, 6), by, Vector2(dir, -0.2), 150.0, false)
		for m: KFMachine in machines.duplicate():
			if lane.intersects(m.rect()):
				damage_machine(m, 6, by)
		events.append({"type": "tree_landed", "pos": foot + Vector2(dir * length * 0.5, 4.0), "length": length, "dir": dir})
	falling_trees = remaining


# ------------------------------------------------------------------ projectiles
func spawn_projectile(kind: int, owner: KFPlayerSim, at: Vector2, velocity: Vector2, damage: int) -> KFProjectile:
	var proj: KFProjectile = KFProjectile.new()
	proj.id = _next_projectile_id
	_next_projectile_id += 1
	proj.kind = kind
	proj.owner_id = owner.id
	proj.team = owner.team
	proj.pos = at
	proj.origin = at
	proj.vel = velocity
	proj.damage = damage
	proj.angle = velocity.angle()
	if projectiles.size() >= MAX_PROJECTILES:
		projectiles.pop_front()
	projectiles.append(proj)
	events.append({"type": "projectile", "kind": kind, "id": proj.id, "owner": owner.id})
	return proj


func _step_projectiles(dt: float) -> void:
	var remaining: Array[KFProjectile] = []
	for proj: KFProjectile in projectiles:
		var before: Vector2 = proj.pos
		var hit_block: bool = proj.step(dt, world)
		if proj.kind == KFProjectile.Kind.BOMB:
			if proj.fuse <= 0.0:
				KFCombat.explode(self, proj)
				proj.alive = false
		elif proj.kind == KFProjectile.Kind.BOULDER:
			if hit_block or _path_hits_enemy(proj, before):
				KFCombat.explode_at(self, proj.pos, player_by_id(proj.owner_id), KFMachine.BOULDER_RADIUS,
					KFMachine.BOULDER_BLOCK_DAMAGE, KFMachine.BOULDER_PLAYER_DAMAGE, KFMachine.BOULDER_KNOCK, "impact")
				proj.alive = false
		else:
			if proj.kind == KFProjectile.Kind.ARROW and (not proj.stuck or hit_block):
				_arrow_vs_players(proj, before)
			elif proj.kind == KFProjectile.Kind.BOLT and not proj.stuck:
				_bolt_vs_players(proj, before)
			if proj.alive and hit_block:
				if proj.kind == KFProjectile.Kind.BOLT:
					damage_block(proj.stuck_cell, KFMachine.BOLT_BLOCK_DAMAGE, player_by_id(proj.owner_id))
					events.append({"type": "arrow_stuck", "pos": proj.pos, "cell": proj.stuck_cell})
				elif proj.kind == KFProjectile.Kind.ROPE_ARROW:
					spawn_rope(KFWorldGrid.cell_at(proj.pos))
					proj.alive = false
				else:
					events.append({"type": "arrow_stuck", "pos": proj.pos, "cell": proj.stuck_cell})
			if proj.life <= 0.0:
				proj.alive = false
		if mode != null and proj.alive and mode.blocks_projectile(proj.pos):
			proj.alive = false
		if proj.pos.y > world.height * KFBlocks.TILE + 16 or proj.pos.x < -16 or proj.pos.x > world.width * KFBlocks.TILE + 16:
			proj.alive = false
		if proj.alive:
			remaining.append(proj)
	projectiles = remaining


## A boulder bursts on the first enemy or enemy engine in its way.
func _path_hits_enemy(proj: KFProjectile, from: Vector2) -> bool:
	var samples: int = maxi(1, ceili(from.distance_to(proj.pos) / 3.0))
	for k: int in range(1, samples + 1):
		var point: Vector2 = from.lerp(proj.pos, float(k) / samples)
		for o: KFPlayerSim in players:
			if o.alive and o.team != proj.team and o.rect().grow(2.0).has_point(point):
				proj.pos = point
				return true
		for m: KFMachine in machines:
			if m.team != proj.team and m.rect().grow(1.0).has_point(point):
				proj.pos = point
				return true
	return false


## Bolts go through several bodies before they are spent.
func _bolt_vs_players(proj: KFProjectile, from: Vector2) -> void:
	var samples: int = maxi(1, ceili(from.distance_to(proj.pos) / 2.0))
	for k: int in range(1, samples + 1):
		var point: Vector2 = from.lerp(proj.pos, float(k) / samples)
		for m: KFMachine in machines:
			if m.team != proj.team and m.rect().has_point(point):
				damage_machine(m, KFMachine.BOLT_BLOCK_DAMAGE, player_by_id(proj.owner_id))
				proj.alive = false
				return
		for o: KFPlayerSim in players:
			if not o.alive or o.team == proj.team or proj.hit_ids.has(o.id) or not o.rect().grow(1.0).has_point(point):
				continue
			proj.hit_ids.append(o.id)
			hit_player(o, KFMachine.BOLT_DAMAGE, player_by_id(proj.owner_id), Vector2(signf(proj.vel.x), -0.2), KFMachine.BOLT_KNOCK)
			if proj.hit_ids.size() >= KFMachine.BOLT_PIERCE:
				proj.alive = false
				return


func _arrow_vs_players(proj: KFProjectile, from: Vector2) -> void:
	var dist: float = from.distance_to(proj.pos)
	var samples: int = maxi(1, ceili(dist / 2.0))
	for k: int in range(1, samples + 1):
		var point: Vector2 = from.lerp(proj.pos, float(k) / samples)
		for o: KFPlayerSim in players:
			if not o.alive or o.team == proj.team:
				continue
			if o.rect().grow(1.0).has_point(point):
				var dir: Vector2 = proj.vel.normalized() if proj.vel.length() > 1.0 else Vector2(signf(o.pos.x - from.x), 0.0)
				var amount: int = proj.damage
				if proj.origin.distance_to(proj.pos) > KFCombat.ARROW_FAR:
					amount = maxi(1, amount - 1)
				hit_player(o, amount, player_by_id(proj.owner_id), dir, KFCombat.ARROW_KNOCK)
				proj.alive = false
				return


# ------------------------------------------------------------------ siege engines
func machine_by_id(mid: int) -> KFMachine:
	for m: KFMachine in machines:
		if m.id == mid:
			return m
	return null


func machine_count(team: int) -> int:
	var n: int = 0
	for m: KFMachine in machines:
		n += 1 if m.team == team else 0
	return n


func spawn_machine(kind: int, team: int, at: Vector2, face: int) -> KFMachine:
	var m: KFMachine = KFMachine.new()
	m.setup(_next_machine_id, kind, team, at, face)
	_next_machine_id += 1
	machines.append(m)
	events.append({"type": "machine_built", "pos": at + Vector2(0, -8), "kind": kind, "team": team})
	return m


## Engines need level ground `CELLS` wide with two free rows, out of protected
## zones, within reach and affordable.
func can_place_machine(p: KFPlayerSim, kind: int, cell: Vector2i) -> bool:
	if machine_count(p.team) >= KFMachine.MAX_PER_TEAM or not p.can_afford(KFMachine.COSTS[kind]):
		return false
	if KFWorldGrid.cell_center(cell).distance_to(p.chest()) > BUILD_REACH:
		return false
	for x: int in range(cell.x, cell.x + KFMachine.CELLS[kind]):
		if not KFBlocks.blocks_team(world.get_block(x, cell.y + 1), p.team):
			return false
		for y: int in [cell.y, cell.y - 1]:
			if KFBlocks.blocks_team(world.get_block(x, y), p.team) or not world.in_bounds(x, y):
				return false
			if mode != null and not mode.can_build(Vector2i(x, y), p.team):
				return false
	var spot: Rect2 = Rect2(cell.x * KFBlocks.TILE, (cell.y - 1) * KFBlocks.TILE, KFMachine.CELLS[kind] * KFBlocks.TILE, 16.0)
	for m: KFMachine in machines:
		if m.rect().intersects(spot):
			return false
	return true


## Left cell of the footprint for an engine centred on `cell`, set on the ground.
func machine_origin(kind: int, cell: Vector2i) -> Vector2i:
	var x0: int = cell.x - KFMachine.CELLS[kind] / 2
	var y: int = cell.y
	for i: int in 8:
		if KFBlocks.is_solid(world.get_block(cell.x, y + 1)):
			break
		y += 1
	return Vector2i(x0, y)


func place_machine(p: KFPlayerSim, kind: int, cell: Vector2i) -> KFMachine:
	if not can_place_machine(p, kind, cell):
		return null
	p.pay(KFMachine.COSTS[kind])
	p.action_serial += 1
	p.swing_timer = SWING_TIME
	var at: Vector2 = Vector2((cell.x + KFMachine.CELLS[kind] * 0.5) * KFBlocks.TILE, (cell.y + 1) * KFBlocks.TILE)
	return spawn_machine(kind, p.team, at, p.facing)


## The own engine a player could crew from where they stand, or null.
func machine_near(p: KFPlayerSim) -> KFMachine:
	var best: KFMachine = null
	var best_d: float = KFMachine.MOUNT_RANGE
	for m: KFMachine in machines:
		if m.team != p.team or (m.crew >= 0 and m.crew != p.id):
			continue
		var d: float = m.pos.distance_to(p.pos)
		if d < best_d:
			best = m
			best_d = d
	return best


func _leave_machine(p: KFPlayerSim) -> void:
	if p.machine < 0:
		return
	var m: KFMachine = machine_by_id(p.machine)
	if m != null and m.crew == p.id:
		m.crew = -1
		m.charge = 0.0
	p.machine = -1
	p.vel = Vector2.ZERO


## Takes or leaves the crew seat and drives the engine while seated.
func _step_crew(p: KFPlayerSim, intent: KFIntent, dt: float) -> void:
	var m: KFMachine = machine_by_id(p.machine) if p.machine >= 0 else null
	if p.machine < 0:
		m = machine_near(p)
		if m == null or p.carrying >= 0 or p.stun > 0.0:
			return
		m.crew = p.id
		p.machine = m.id
		p.charging = false
		p.shielding = false
		p.climbing = false
		p.attack = KFCombat.Attack.NONE
		p.blueprint_job.clear()
		events.append({"type": "crewed", "id": p.id, "pos": m.pos})
		return
	if m == null or m.crew != p.id or intent.interact or intent.jump_pressed or p.stun > 0.25:
		_leave_machine(p)
		return
	p.prev_pos = p.pos
	p.tick_timers(dt)
	p.prev_use = intent.use_held
	p.aim_active = false
	p.aim_manual = intent.aim.length() > 0.3 and (intent.aim - intent.move).length() > 0.01
	if p.aim_manual:
		p.aim_dir = intent.aim.normalized()
	if m.operate(intent, p.aim_dir if p.aim_manual else Vector2.ZERO, dt):
		_fire_machine(m, p)
	p.charge = m.charge
	p.facing = m.facing
	p.grounded = true
	p.vel = m.vel
	p.pos = m.seat()


func _fire_machine(m: KFMachine, p: KFPlayerSim) -> void:
	if mode != null and not mode.combat_allowed():
		m.charge = 0.0
		return
	var dir: Vector2 = m.aim
	match m.kind:
		KFMachine.Kind.CATAPULT:
			# an engine never throws at its own feet
			dir = Vector2(m.facing * maxf(0.2, absf(dir.x)), minf(dir.y, -0.1)).normalized()
			spawn_projectile(KFProjectile.Kind.BOULDER, p, m.muzzle(), dir * m.shot_speed(), KFMachine.BOULDER_PLAYER_DAMAGE)
		KFMachine.Kind.BALLISTA:
			spawn_projectile(KFProjectile.Kind.BOLT, p, m.muzzle(), dir * m.shot_speed(), KFMachine.BOLT_DAMAGE)
		KFMachine.Kind.RAM:
			_ram_blow(m, p)
	m.fired()
	p.action_serial += 1
	p.reveal_timer = REVEAL_TIME
	events.append({"type": "machine_fired", "pos": m.pos + Vector2(0, -8), "kind": m.kind, "id": m.id})


func _ram_blow(m: KFMachine, p: KFPlayerSim) -> void:
	var x: float = m.pos.x + m.facing * (KFMachine.SIZES[m.kind].x * 0.5 + 2.0)
	var head: Rect2 = Rect2(minf(x, x + m.facing * KFMachine.RAM_REACH), m.pos.y - 18.0, KFMachine.RAM_REACH, 18.0)
	var column: int = floori(x / KFBlocks.TILE)
	for step_x: int in 2:
		var any: bool = false
		for h: float in [3.0, 10.0, 17.0]:
			var cell: Vector2i = Vector2i(column + step_x * m.facing, floori((m.pos.y - h) / KFBlocks.TILE))
			var id: int = world.get_block(cell.x, cell.y)
			if KFBlocks.is_breakable(id) and not KFBlocks.is_natural(id) and KFBlocks.door_team(id) != m.team:
				damage_block(cell, KFMachine.RAM_BLOCK_DAMAGE, p)
				any = true
		if any:
			break
	for o: KFPlayerSim in players:
		if o.alive and o.team != m.team and head.intersects(o.rect()):
			hit_player(o, KFMachine.RAM_PLAYER_DAMAGE, p, Vector2(m.facing, -0.2), 210.0, false)
	for other: KFMachine in machines:
		if other.team != m.team and head.intersects(other.rect()):
			damage_machine(other, KFMachine.RAM_BLOCK_DAMAGE, p)


func damage_machine(m: KFMachine, amount: int, by: KFPlayerSim) -> void:
	if mode != null and not mode.combat_allowed():
		return
	m.hp -= amount
	m.hit_flash = 0.15
	events.append({"type": "machine_hit", "pos": m.pos + Vector2(0, -8), "id": m.id})
	if m.hp > 0:
		return
	var driver: KFPlayerSim = player_by_id(m.crew)
	if driver != null:
		_leave_machine(driver)
	machines.erase(m)
	if by != null:
		by.earn({"wood": int(KFMachine.COSTS[m.kind]["wood"]) / 4})
	events.append({"type": "machine_broken", "pos": m.pos + Vector2(0, -8), "kind": m.kind})


func _step_machines(dt: float) -> void:
	for m: KFMachine in machines.duplicate():
		m.step(dt, world)
		if mode != null and mode.phase == KFConquest.Phase.BUILD:
			var limit: float = KFConquest.BARRIER_HALF + KFMachine.SIZES[m.kind].x * 0.5
			if m.team == 0:
				m.pos.x = minf(m.pos.x, mode.mid_x - limit)
			else:
				m.pos.x = maxf(m.pos.x, mode.mid_x + limit)
		if m.pos.y > world.height * KFBlocks.TILE:
			damage_machine(m, 999, null)
	for p: KFPlayerSim in players:
		if p.machine >= 0:
			var seat_of: KFMachine = machine_by_id(p.machine)
			if seat_of != null:
				p.pos = seat_of.seat()


# ------------------------------------------------------------------ temporary blocks
func spawn_rope(start: Vector2i) -> int:
	var placed: int = 0
	var cell: Vector2i = start
	for i: int in KFCombat.ROPE_LENGTH:
		if world.get_block(cell.x, cell.y) != KFBlocks.AIR or not world.in_bounds(cell.x, cell.y):
			break
		_place_temp(cell, KFBlocks.ROPE, KFCombat.ROPE_LIFE)
		placed += 1
		cell.y += 1
	if placed > 0:
		events.append({"type": "rope", "cell": start, "length": placed})
	return placed


func spawn_scaffold(p: KFPlayerSim) -> bool:
	var row: int = floori(p.pos.y / KFBlocks.TILE)
	var x: int = floori(p.pos.x / KFBlocks.TILE) + p.facing
	var placed: int = 0
	for i: int in KFCombat.SCAFFOLD_LENGTH:
		var cell: Vector2i = Vector2i(x + i * p.facing, row)
		if world.get_block(cell.x, cell.y) != KFBlocks.AIR or not world.in_bounds(cell.x, cell.y):
			if placed > 0 or KFBlocks.is_solid(world.get_block(cell.x, cell.y)):
				break
			continue
		if mode != null and not mode.can_build(cell, p.team):
			break
		_place_temp(cell, KFBlocks.SCAFFOLD, KFCombat.SCAFFOLD_LIFE)
		placed += 1
	if placed > 0:
		events.append({"type": "scaffold", "id": p.id})
	return placed > 0


func _place_temp(cell: Vector2i, block: int, life: float) -> void:
	world.set_block(cell.x, cell.y, block)
	temp_blocks.append({"cell": cell, "block": block, "t": life})
	events.append({"type": "placed", "cell": cell, "block": block})


func _step_temp_blocks(dt: float) -> void:
	if temp_blocks.is_empty():
		return
	var remaining: Array[Dictionary] = []
	for entry: Dictionary in temp_blocks:
		entry["t"] = float(entry["t"]) - dt
		var cell: Vector2i = entry["cell"]
		if world.get_block(cell.x, cell.y) != int(entry["block"]):
			continue
		if float(entry["t"]) <= 0.0:
			remove_block(cell, null)
		else:
			remaining.append(entry)
	temp_blocks = remaining


# ------------------------------------------------------------------ rules
func can_place(player: KFPlayerSim, cell: Vector2i, block: int) -> int:
	if not world.in_bounds(cell.x, cell.y) or not KFBlocks.is_placed(block):
		return Place.INVALID
	if world.get_block(cell.x, cell.y) != KFBlocks.AIR:
		return Place.OCCUPIED
	if KFWorldGrid.cell_center(cell).distance_to(player.chest()) > BUILD_REACH:
		return Place.OUT_OF_REACH
	if mode != null and not mode.can_build(cell, player.team):
		return Place.ZONE
	if KFBlocks.is_solid(block):
		var cell_rect: Rect2 = Rect2(cell.x * KFBlocks.TILE, cell.y * KFBlocks.TILE, KFBlocks.TILE, KFBlocks.TILE)
		for other: KFPlayerSim in players:
			if other.alive and other.rect().intersects(cell_rect):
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
		_spawn_chunk(lost, player.id)
	player.action_serial += 1
	player.blocks_placed += 1
	events.append({"type": "placed", "cell": cell, "block": block})
	return true


## Removes a block (dig, explosion, ...), pays drops and resolves collapses.
func remove_block(cell: Vector2i, by: KFPlayerSim = null) -> void:
	var block: int = world.get_block(cell.x, cell.y)
	if block == KFBlocks.AIR or not world.in_bounds(cell.x, cell.y):
		return
	var gain: Dictionary = KFBlocks.drop(block)
	if by != null and not gain.is_empty():
		by.earn(gain)
		if block != KFBlocks.TRUNK:
			events.append({"type": "gathered", "id": by.id, "gain": gain, "pos": KFWorldGrid.cell_center(cell)})
	world.set_block(cell.x, cell.y, KFBlocks.AIR)
	events.append({"type": "broken", "cell": cell, "block": block})
	if block == KFBlocks.TRUNK:
		_fell_tree(cell, by)
	if _batching:
		_batch.append(cell)
		return
	for lost: Array in structure.on_removed(cell):
		_spawn_chunk(lost, by.id if by != null else -1)


## Between begin_batch() and end_batch() removed blocks wait for one shared
## support check (blasts remove dozens of blocks at once).
func begin_batch() -> void:
	_batching = true
	_batch.clear()


func end_batch(by: KFPlayerSim) -> void:
	_batching = false
	if _batch.is_empty():
		return
	var cells: Array[Vector2i] = _batch.duplicate()
	_batch.clear()
	for lost: Array in structure.on_removed_many(cells):
		_spawn_chunk(lost, by.id if by != null else -1)


# ------------------------------------------------------------------ blueprints
## Bottom-left origin for a blueprint centred on `cell`, dropped onto the ground below.
func blueprint_origin(index: int, cell: Vector2i) -> Vector2i:
	var dims: Vector2i = KFBlueprints.size(index)
	var x0: int = cell.x - dims.x / 2
	var y: int = cell.y
	for i: int in 12:
		var supported: bool = false
		for c: int in dims.x:
			if KFBlocks.is_solid(world.get_block(x0 + c, y + 1)):
				supported = true
				break
		if supported:
			break
		y += 1
	return Vector2i(x0, y)


## Whether the blueprint can start at `origin`: every cell free (or already
## built as planned), inside the map and not in a protected zone.
func blueprint_fits(player: KFPlayerSim, index: int, origin: Vector2i) -> bool:
	var supported: bool = false
	for e: Vector3i in KFBlueprints.cells(index, origin, player.team, player.team == 1):
		var here: int = world.get_block(e.x, e.y)
		if not world.in_bounds(e.x, e.y) or (here != KFBlocks.AIR and here != e.z):
			return false
		if mode != null and not mode.can_build(Vector2i(e.x, e.y), player.team):
			return false
		if e.y == origin.y and KFBlocks.is_solid(world.get_block(e.x, e.y + 1)):
			supported = true
	return supported


func start_blueprint(player: KFPlayerSim, index: int, origin: Vector2i) -> bool:
	if player.cls != KFClasses.BUILDER or index < 0 or index >= KFBlueprints.COUNT:
		return false
	if not blueprint_fits(player, index, origin):
		return false
	player.blueprint_job = KFBlueprints.cells(index, origin, player.team, player.team == 1)
	events.append({"type": "blueprint", "id": player.id, "index": index, "origin": origin})
	return true


func _step_blueprint(p: KFPlayerSim) -> void:
	if p.blueprint_job.is_empty() or p.tool_timer > 0.0:
		return
	var i: int = 0
	while i < p.blueprint_job.size():
		var e: Vector3i = p.blueprint_job[i]
		var cell: Vector2i = Vector2i(e.x, e.y)
		var here: int = world.get_block(cell.x, cell.y)
		if here != KFBlocks.AIR:
			p.blueprint_job.remove_at(i)
			continue
		var reason: int = can_place(p, cell, e.z)
		if reason == Place.OK:
			place_block(p, cell, e.z)
			p.blueprint_job.remove_at(i)
			p.tool_timer = BLUEPRINT_INTERVAL
			p.swing_timer = SWING_TIME * 0.6
			return
		if reason == Place.OUT_OF_REACH or reason == Place.NO_RESOURCES or reason == Place.BODY:
			return
		if reason == Place.NO_SUPPORT:
			i += 1
			continue
		p.blueprint_job.remove_at(i)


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
	if KFItems.is_blueprint(item):
		player.place_queue.clear()
		var index: int = KFItems.blueprint_index(item)
		var cell: Vector2i = intent.target_cell if intent.has_target else \
				Vector2i(floori(player.pos.x / KFBlocks.TILE) + player.facing * 3, floori((player.pos.y - 0.001) / KFBlocks.TILE))
		var origin: Vector2i = blueprint_origin(index, cell)
		player.aim_active = intent.has_target or intent.use_held
		player.aim_cell = origin
		player.aim_valid = blueprint_fits(player, index, origin)
		if intent.place_blueprint:
			start_blueprint(player, index, blueprint_origin(index, intent.blueprint_cell))
		elif intent.use_held and not intent.has_target and not player.prev_use_blueprint:
			start_blueprint(player, index, origin)
		player.prev_use_blueprint = intent.use_held
		return
	if KFItems.is_machine(item):
		player.place_queue.clear()
		var kind: int = KFItems.machine_kind(item)
		var at: Vector2i = intent.target_cell if intent.has_target else \
				Vector2i(floori(player.pos.x / KFBlocks.TILE) + player.facing * 3, floori((player.pos.y - 0.001) / KFBlocks.TILE))
		var spot: Vector2i = machine_origin(kind, at)
		player.aim_active = intent.has_target or intent.use_held
		player.aim_cell = spot
		player.aim_valid = can_place_machine(player, kind, spot)
		if intent.use_held and not player.prev_use_blueprint:
			place_machine(player, kind, spot)
		player.prev_use_blueprint = intent.use_held
		return
	if item == KFItems.PICKAXE:
		player.place_queue.clear()
		var wants_aim: bool = intent.use_held or intent.has_target
		if not wants_aim:
			return
		if intent.use_held and KFCombat.try_pick_attack(self, player):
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
		damage_block(target, PICK_DAMAGE, player)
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


## Everything above the cut comes down: the trunk and its own leaves topple
## away from whoever cut it and strike the ground a moment later.
func _fell_tree(cut: Vector2i, by: KFPlayerSim) -> void:
	var cells: Array[Vector3i] = [Vector3i(0, 0, KFBlocks.TRUNK)]
	var seeds: Array[Vector2i] = [cut]
	var y: int = cut.y - 1
	while world.get_block(cut.x, y) == KFBlocks.TRUNK:
		if by != null:
			by.earn(KFBlocks.drop(KFBlocks.TRUNK))
		world.set_block(cut.x, y, KFBlocks.AIR)
		cells.append(Vector3i(0, y - cut.y, KFBlocks.TRUNK))
		seeds.append(Vector2i(cut.x, y))
		y -= 1
	var height: int = cells.size()
	if by != null:
		events.append({"type": "gathered", "id": by.id, "gain": {"wood": 3 * height}, "pos": KFWorldGrid.cell_center(cut)})
	for leaf: Vector2i in _own_leaves(seeds, cut.x):
		world.set_block(leaf.x, leaf.y, KFBlocks.AIR)
		cells.append(Vector3i(leaf.x - cut.x, leaf.y - cut.y, KFBlocks.LEAVES))
	if height < 2:
		for c: Vector3i in cells:
			if c.z == KFBlocks.LEAVES:
				events.append({"type": "broken", "cell": cut + Vector2i(c.x, c.y), "block": KFBlocks.LEAVES})
		return
	var dir: int = 1 if cut.x % 2 == 0 else -1
	if by != null:
		dir = 1 if KFWorldGrid.cell_center(cut).x >= by.pos.x else -1
	falling_trees.append({"cell": cut, "height": height, "dir": dir, "t": 0.0, "by": by.id if by != null else -1})
	events.append({"type": "tree_felled", "cell": cut, "cells": cells, "dir": dir})


## Leaves connected to a trunk that are not closer to another tree's trunk.
func _own_leaves(seeds: Array[Vector2i], trunk_x: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary = {}
	var stack: Array[Vector2i] = seeds.duplicate()
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d: Vector2i in KFStructure.NEIGHBORS:
			var n: Vector2i = c + d
			if seen.has(n) or absi(n.x - trunk_x) > 6 or world.get_block(n.x, n.y) != KFBlocks.LEAVES:
				continue
			seen[n] = true
			if _other_trunk_closer(n, trunk_x):
				continue
			out.append(n)
			stack.append(n)
	return out


func _other_trunk_closer(leaf: Vector2i, trunk_x: int) -> bool:
	var reach: int = absi(leaf.x - trunk_x)
	for x: int in range(leaf.x - reach + 1, leaf.x + reach):
		if x == trunk_x:
			continue
		for y: int in range(leaf.y, leaf.y + 9):
			if world.get_block(x, y) == KFBlocks.TRUNK:
				return true
	return false


func _spawn_chunk(cells: Array, cause: int) -> void:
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
	chunk.cause_id = cause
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
		if chunk.vel_y > 80.0:
			_chunk_vs_players(chunk)
	chunks = remaining


func _chunk_vs_players(chunk: KFFallingChunk) -> void:
	var r: Rect2 = chunk.world_rect()
	var cause: KFPlayerSim = player_by_id(chunk.cause_id)
	for o: KFPlayerSim in players:
		if not o.alive or chunk.hit_ids.has(o.id) or not r.intersects(o.rect()):
			continue
		chunk.hit_ids.append(o.id)
		var amount: int = clampi(1 + chunk.cells.size() / 3, 1, 8)
		var credit: KFPlayerSim = cause if cause != null and cause.team != o.team else null
		hit_player(o, amount, credit, Vector2(signf(o.pos.x - r.get_center().x), 0.0), 80.0, false)
