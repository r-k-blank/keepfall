class_name KFBot
extends RefCounted
## Bot v1. Decides 4 times a second (objective, target, building) and drives a
## KFIntent every tick (path following, combat timing), exactly like a device.
## Difficulty changes reaction time, aim and blocking, never health or damage.

enum Role { ATTACK, DEFEND }

const THINK_INTERVAL: float = 0.25
const REPATH_INTERVAL: float = 2.0
const WAYPOINT_SPAN: int = 26
## Nodes a path search may expand per tick (all bots share one search slot).
const SEARCH_SLICE: int = 40
const LEVELS: Array[Dictionary] = [
	{"name": "EASY", "reaction": 0.55, "aim_error": 0.42, "block": 0.2, "power": 0.35, "range": 0.75, "pace": 1.8},
	{"name": "NORMAL", "reaction": 0.32, "aim_error": 0.3, "block": 0.55, "power": 0.55, "range": 0.9, "pace": 1.3},
	{"name": "HARD", "reaction": 0.18, "aim_error": 0.15, "block": 0.75, "power": 0.7, "range": 1.0, "pace": 0.8},
]
## Castle plan for the red team as [blueprint, origin x]; blue mirrors it.
## The tower is the gatehouse: its team doors are the way out, its top is
## the archers' perch, and a bomb on its doors brings it down. A low wall
## covers the flag.
const CASTLE: Array = [[0, 26], [2, 16]]
const ENGAGE_RANGE: Array[float] = [110.0, 175.0, 40.0]
const NAMES: PackedStringArray = ["ALDRIC", "BRANN", "CYRA", "DAIN", "ELSA", "FINN", "GARR", "HILDA",
	"IVO", "JUNA", "KAEL", "LYSA"]

var s: KFSession
var p: KFPlayerSim
var nav: KFNav = KFNav.new()
var level: Dictionary = LEVELS[1]
var role: int = Role.ATTACK
var rng: KFWorldGen.Rng

var path: Array[Vector3i] = []
var path_i: int = 0
var path_goal: Vector2i = Vector2i(-999, -999)
var repath_timer: float = 0.0
var think_timer: float = 0.0
var goal: Vector2i = Vector2i.ZERO
var goal_hold: bool = false
var target: KFPlayerSim = null
var seen_timer: float = 0.0
var charge_goal: float = 0.0
var aim_offset: float = 0.0
var shield_timer: float = 0.0
var threat_prev: bool = false
var jump_ticks: int = 0
var stuck_timer: float = 0.0
var stuck_count: int = 0
var last_pos: Vector2 = Vector2.ZERO
var wiggle: float = 0.0
var wiggle_dir: float = 1.0
var break_timer: float = 0.0
var build_site: int = -1
var site_timer: float = 0.0
var skipped: Dictionary = {}
var dagger_toggle: bool = false
var shot_pause: float = 0.0
var trap_anchor: Vector2 = Vector2.ZERO
var trap_timer: float = 0.0
var wave_wait: float = 0.0
var unreachable: KFPlayerSim = null
var unreachable_timer: float = 0.0
var chasing: bool = false
var watched_draws: Dictionary = {}       ## archer id -> action serial already judged
var _search: KFPathSearch = null         ## a path search in progress (sliced over ticks)
var _search_chasing: bool = false
var retreat_timer: float = 0.0
var retreat_dir: float = 0.0
var engine_time: float = 0.0          ## time in the crew seat
var engine_rest: float = 0.0          ## time before looking at engines again
var engine_aim: Vector2 = Vector2.INF
var engine_aim_timer: float = 0.0
var want_seat: bool = false
var perch_cell: Vector2i = Vector2i(-1, -1)   ## treetop this Archer snipes from
var perch_timer: float = 0.0
var want_engine: int = -1             ## kind this Builder is about to place
## Set by go_to(): the bot walks to a fixed cell and ignores objectives (tests, demos).
var fixed_goal: bool = false
## Diagnostics for the simulation lab.
var stuck_events: int = 0
var replans: int = 0


func setup(session: KFSession, player: KFPlayerSim, difficulty: int, bot_role: int) -> void:
	s = session
	p = player
	level = LEVELS[clampi(difficulty, 0, LEVELS.size() - 1)]
	role = bot_role
	rng = KFWorldGen.Rng.new(KFWorldGen.stable_hash("%s:BOT:%d" % [s.seed_text, p.id]))
	var breaks: String = ""
	if p.cls == KFClasses.KNIGHT:
		breaks = "wood"
	elif p.cls == KFClasses.BUILDER:
		breaks = "placed"
	nav.setup(s.world, p.team, breaks, p.tree_climber())
	last_pos = p.pos


func think(dt: float) -> KFIntent:
	var it: KFIntent = KFIntent.new()
	if not p.alive:
		path.clear()
		path_i = 0
		target = null
		build_site = -1
		return it
	think_timer -= dt
	repath_timer -= dt
	if think_timer <= 0.0:
		think_timer = THINK_INTERVAL + rng.randf() * 0.05
		nav.refresh()
		_decide()
	shot_pause = maxf(0.0, shot_pause - dt)
	engine_rest = maxf(0.0, engine_rest - dt)
	if p.machine >= 0:
		_operate(it, dt)
		return it
	if want_seat:
		want_seat = false
		engine_time = 0.0
		it.interact = true
		return it
	if want_engine >= 0:
		_place_engine(it)
		return it
	if retreat_timer > 0.0:
		retreat_timer -= dt
		it.move.x = retreat_dir
		if p.current_item() != KFItems.SWORD:
			it.select_slot = 0
		return it
	var controls_motion: bool = _fight(it, dt)
	if not controls_motion and (_strike_throne(it) or _strike_engine(it)):
		controls_motion = true
	if not controls_motion:
		if not _build(it, dt):
			_move(it)
	if p.cls == KFClasses.KNIGHT:
		_shield_from_archers(it)
	_unstick(it, dt)
	if jump_ticks > 0:
		it.jump_held = true
		jump_ticks -= 1
	return it


## Sends the bot to a fixed cell, ignoring the game mode.
func go_to(cell: Vector2i) -> void:
	fixed_goal = true
	goal = cell
	goal_hold = true
	repath_timer = 0.0
	_search = null


# ------------------------------------------------------------------ decisions
func _decide() -> void:
	_pick_target()
	if fixed_goal:
		return
	var m: KFConquest = s.mode
	if m == null:
		_set_goal(KFNav.feet_cell(p), true)
		return
	var own: int = p.team
	var enemy: int = 1 - own
	var dir: int = 1 if own == 0 else -1
	if m is KFSiege:
		_decide_siege(m as KFSiege, own, dir)
		return
	if not m.has_flags:
		for o: KFPlayerSim in s.players:
			if o.team != own and o.alive:
				_set_goal(KFNav.feet_cell(o), false)
				return
		_set_goal(KFNav.feet_cell(p), true)
		return
	if m.phase == KFConquest.Phase.BUILD:
		if p.cls != KFClasses.BUILDER:
			_set_goal(_ground_cell(m.stands[own].x + dir * 10), true)
		return
	if p.carrying >= 0:
		_set_goal(_flag_cell(m.flag_home[own]), false)
		return
	unreachable_timer -= THINK_INTERVAL
	chasing = false
	if target != null and _should_chase() and not (target == unreachable and unreachable_timer > 0.0):
		chasing = true
		_set_goal(KFNav.feet_cell(target), false)
		return
	if m.flag_state[own] == KFConquest.Flag.CARRIED:
		var thief: KFPlayerSim = s.player_by_id(m.flag_carrier[own])
		if thief != null:
			_set_goal(KFNav.feet_cell(thief), false)
			return
	if m.flag_state[own] == KFConquest.Flag.DROPPED:
		_set_goal(_flag_cell(m.flag_pos[own]), false)
		return
	if m.flag_state[enemy] == KFConquest.Flag.DROPPED:
		_set_goal(_flag_cell(m.flag_pos[enemy]), false)
		return
	if p.cls == KFClasses.BUILDER:
		if _next_site() >= 0:
			return
		if _decide_engine(m, enemy, dir):
			return
		var lead: KFPlayerSim = _pushing_mate()
		var enemy_stand: int = m.stands[enemy].x
		var near_enemy: bool = absi(KFNav.feet_cell(p).x - enemy_stand) < 30
		if lead == null and not near_enemy:
			_set_goal(_ground_cell(m.stands[own].x + dir * 11), true)
			return
		if lead != null and not near_enemy:
			_set_goal(nav.landing(KFNav.feet_cell(lead) + Vector2i(-dir * 3, -2)), false)
			return
	if p.cls == KFClasses.ARCHER:
		var escort: KFPlayerSim = _pushing_mate()
		if escort != null:
			var behind: int = -1 if escort.team == 0 else 1
			_set_goal(nav.landing(KFNav.feet_cell(escort) + Vector2i(behind * 6, -2)), false)
			return
	if role == Role.DEFEND:
		var perch: Vector2i = _tower_top()
		if p.cls == KFClasses.ARCHER and nav.standable(perch.x, perch.y):
			_set_goal(perch, true)
		else:
			_set_goal(_ground_cell(m.stands[own].x + dir * 9), true)
		return
	if m.flag_state[enemy] == KFConquest.Flag.CARRIED:
		var mate: KFPlayerSim = s.player_by_id(m.flag_carrier[enemy])
		if mate != null and mate != p:
			_set_goal(KFNav.feet_cell(mate), false)
			return
	if p.cls == KFClasses.KNIGHT and _wave_hold(m, dir):
		return
	if p.cls == KFClasses.ARCHER and _snipe_from_tree(m, dir):
		return
	_set_goal(_flag_cell(m.flag_home[enemy]), false)


## Archers without a Knight to escort climb a tall tree near the front and
## shoot from the crown, where nobody sees them until they do.
func _snipe_from_tree(m: KFConquest, dir: int) -> bool:
	perch_timer -= THINK_INTERVAL
	if perch_timer <= 0.0:
		perch_timer = 14.0 + rng.randf() * 8.0
		perch_cell = _find_perch(m, dir) if rng.randf() < 0.75 else Vector2i(-1, -1)
	if perch_cell.x < 0 or not nav.standable(perch_cell.x, perch_cell.y):
		return false
	_set_goal(perch_cell, true)
	return true


## The best treetop between the own gate and a little past the middle.
func _find_perch(m: KFConquest, dir: int) -> Vector2i:
	var mid: int = int(m.mid_x / KFBlocks.TILE)
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: float = 0.0
	for k: int in range(-32, 6):
		var x: int = mid + k * dir
		var top: int = 2
		while top < s.world.height - 4 and s.world.get_block(x, top) == KFBlocks.AIR:
			top += 1
		if s.world.get_block(x, top) != KFBlocks.LEAVES:
			continue
		var trunk: bool = false
		for y: int in range(top, mini(top + 8, s.world.height)):
			trunk = trunk or s.world.get_block(x, y) == KFBlocks.TRUNK
		if not trunk or not nav.standable(x, top - 1):
			continue
		var score: float = 30.0 - absf(k + 8.0) + (s.world.surface[x] - top) * 0.8 + rng.randf() * 6.0
		if score > best_score:
			best_score = score
			best = Vector2i(x, top - 1)
	return best


## Knights gather before mid-map until a teammate joins (or a short wait
## runs out), so attacks arrive as groups instead of one at a time.
func _wave_hold(m: KFConquest, dir: int) -> bool:
	var stage_x: int = int(m.mid_x / KFBlocks.TILE) - dir * 12
	var feet: Vector2i = KFNav.feet_cell(p)
	if (feet.x - stage_x) * dir > 2:
		wave_wait = 0.0
		return false
	for o: KFPlayerSim in s.players:
		if o != p and o.alive and o.team == p.team and absf(o.pos.x - p.pos.x) < 14.0 * KFBlocks.TILE:
			return false
	if absi(feet.x - stage_x) <= 2:
		wave_wait += THINK_INTERVAL
		if wave_wait > 7.0:
			return false
	_set_goal(_ground_cell(stage_x), true)
	return true


## Siege: attackers march on the Throne (breaking walls on the way) and
## strike it; defenders hold near it and fight whoever comes.
func _decide_siege(m: KFSiege, own: int, dir: int) -> void:
	if m.phase == KFConquest.Phase.BUILD:
		if p.cls != KFClasses.BUILDER:
			_set_goal(_ground_cell(m.stands[own].x + dir * 10), true)
		return
	if target != null and _should_chase():
		chasing = true
		_set_goal(KFNav.feet_cell(target), false)
		return
	var stand: Vector2i = m.stands[m.DEFENDERS]
	if p.cls == KFClasses.BUILDER and _next_site() < 0 and _decide_engine(m, 1 - own, dir):
		return
	if own == m.attackers():
		var side: int = -1 if m.attackers() == 0 else 1
		_set_goal(nav.landing(Vector2i(stand.x + side * 2, stand.y - 1)), true)
		return
	if p.cls == KFClasses.BUILDER and _next_site() >= 0:
		return
	var raid: KFMachine = _enemy_engine_near(stand.x * KFBlocks.TILE, 420.0)
	if raid != null and p.cls != KFClasses.ARCHER:
		_set_goal(_ground_cell(floori(raid.pos.x / KFBlocks.TILE) - dir), false)
		return
	var perch: Vector2i = _tower_top()
	if p.cls == KFClasses.ARCHER and nav.standable(perch.x, perch.y):
		_set_goal(perch, true)
		return
	_set_goal(_ground_cell(stand.x + dir * 6), true)


## At the Throne: face it and hit it with whatever the class has.
func _strike_throne(it: KFIntent) -> bool:
	var m: KFSiege = s.mode as KFSiege
	if m == null or p.team != m.attackers() or m.phase != KFConquest.Phase.WAR:
		return false
	var cell: Vector2i = m.throne_target(p.chest())
	if cell.x < 0 or KFWorldGrid.cell_center(cell).distance_to(p.chest()) > 22.0:
		return false
	var side: float = signf(KFWorldGrid.cell_center(cell).x - p.pos.x)
	it.move.x = side * 0.25
	match p.cls:
		KFClasses.KNIGHT:
			if p.bombs > 0 and p.attack == KFCombat.Attack.NONE and not p.charging:
				if p.current_item() != KFItems.BOMB:
					it.select_slot = 1
				elif p.cooldown <= 0.0 and not p.prev_use:
					it.use_held = true
					it.aim = Vector2(side, -0.3).normalized()
					retreat_timer = 2.6
					retreat_dir = -side
				return true
			if p.current_item() != KFItems.SWORD:
				it.select_slot = 0
			it.use_held = not (p.charging and p.charge >= KFCombat.POWER_CHARGE + 0.05)
		KFClasses.BUILDER:
			it.select_slot = 0
			it.use_held = true
			it.has_target = true
			it.target_cell = cell
		_:
			return false
	return true


# ------------------------------------------------------------------ siege engines
func _enemy_engine_near(x: float, reach: float) -> KFMachine:
	var best: KFMachine = null
	var best_d: float = reach
	for engine: KFMachine in s.machines:
		if engine.team != p.team and absf(engine.pos.x - x) < best_d:
			best = engine
			best_d = absf(engine.pos.x - x)
	return best


## Next to an enemy engine: hack it to pieces.
func _strike_engine(it: KFIntent) -> bool:
	if p.cls == KFClasses.ARCHER or p.carrying >= 0 or (s.mode != null and not s.mode.combat_allowed()):
		return false
	var engine: KFMachine = _enemy_engine_near(p.pos.x, 24.0)
	if engine == null or absf(engine.pos.y - p.pos.y) > 18.0:
		return false
	var side: float = signf(engine.pos.x - p.pos.x)
	it.move.x = side * 0.3
	it.select_slot = 0
	if p.cls == KFClasses.KNIGHT:
		it.use_held = not (p.charging and p.charge >= KFCombat.POWER_CHARGE + 0.05)
	else:
		it.use_held = true
		it.has_target = true
		it.target_cell = KFWorldGrid.cell_at(engine.pos - Vector2(0, 6))
	return true


## Builders crew a free engine that has something to shoot at, or build a
## catapult within range of the enemy castle when a push is under way.
func _decide_engine(m: KFConquest, enemy: int, dir: int) -> bool:
	if engine_rest > 0.0 or m.phase != KFConquest.Phase.WAR or p.carrying >= 0:
		return false
	for engine: KFMachine in s.machines:
		if engine.team != p.team or engine.crew >= 0 or engine.kind == KFMachine.Kind.RAM:
			continue
		if _engine_target(engine, _engine_reach(engine)) == Vector2.INF:
			continue
		if engine.pos.distance_to(p.pos) < KFMachine.MOUNT_RANGE * 0.8:
			want_seat = true
		else:
			_set_goal(_ground_cell(floori(engine.seat().x / KFBlocks.TILE)), true)
		return true
	if s.machine_count(p.team) > 0 or not p.can_afford(KFMachine.COSTS[KFMachine.Kind.CATAPULT]):
		return false
	var siege: bool = m is KFSiege and p.team == (m as KFSiege).attackers()
	if not siege and _pushing_mate() == null:
		return false
	var castle: Vector2 = _castle_point(enemy)
	if castle == Vector2.INF:
		return false
	var stage: int = floori(castle.x / KFBlocks.TILE) - dir * 27
	var feet: Vector2i = KFNav.feet_cell(p)
	if absi(feet.x - stage) > 3:
		_set_goal(_ground_cell(stage), true)
		return true
	want_engine = KFMachine.Kind.CATAPULT
	engine_time = 0.0
	return true


func _place_engine(it: KFIntent) -> void:
	engine_time += s.last_dt
	var item: int = KFItems.machine_item(want_engine)
	if engine_time > 3.0 or s.machine_count(p.team) > 0:
		want_engine = -1
		engine_rest = 0.5 if s.machine_count(p.team) > 0 else 20.0
		return
	if p.current_item() != item:
		it.select_slot = p.hotbar.find(item)
		return
	var dir: int = 1 if p.team == 0 else -1
	var reach: int = 1 + int(engine_time * 2.0) % 4
	it.has_target = true
	it.target_cell = KFNav.feet_cell(p) + Vector2i(dir * reach, -1)
	it.use_held = not p.prev_use_blueprint


## Middle of the first enemy castle piece still standing, or INF.
func _castle_point(enemy: int) -> Vector2:
	var sites: Array = KFSiege.CASTLE if s.mode is KFSiege else CASTLE
	for spec: Array in sites:
		var dims: Vector2i = KFBlueprints.size(int(spec[0]))
		var x0: int = int(spec[1])
		if enemy == 1:
			x0 = KFMapGen.mirror_x(x0 + dims.x - 1)
		var sum: Vector2 = Vector2.ZERO
		var n: int = 0
		for e: Vector3i in KFBlueprints.cells(int(spec[0]), Vector2i(x0, s.mode.ground - 1), enemy, enemy == 1):
			if s.world.get_block(e.x, e.y) == e.z:
				sum += KFWorldGrid.cell_center(Vector2i(e.x, e.y))
				n += 1
		if n >= 3:
			return sum / n
	return Vector2.INF


## What an engine should shoot: the enemy castle (then the Throne) for a
## catapult, the nearest visible enemy for a ballista.
func _engine_target(engine: KFMachine, reach: float) -> Vector2:
	var enemy: int = 1 - p.team
	if engine.kind == KFMachine.Kind.CATAPULT:
		var castle: Vector2 = _castle_point(enemy)
		if castle == Vector2.INF and s.mode is KFSiege and p.team == (s.mode as KFSiege).attackers():
			var cell: Vector2i = (s.mode as KFSiege).throne_target(engine.pos)
			castle = KFWorldGrid.cell_center(cell) if cell.x >= 0 else Vector2.INF
		if castle != Vector2.INF and absf(castle.x - engine.pos.x) < reach:
			return castle
	var best: Vector2 = Vector2.INF
	var best_d: float = minf(reach, 270.0)
	for o: KFPlayerSim in s.players:
		if not o.alive or o.team == p.team or s.hidden_from(p, o):
			continue
		var d: float = o.chest().distance_to(engine.pos)
		if d < best_d and d > 30.0 and (engine.kind == KFMachine.Kind.CATAPULT or KFCombat.line_of_sight(s.world, engine.muzzle(), o.chest(), p.team)):
			best = o.chest()
			best_d = d
	return best


## Siege attackers haul their engines all the way to the castle.
func _engine_reach(engine: KFMachine) -> float:
	if engine.kind == KFMachine.Kind.CATAPULT and s.mode is KFSiege and p.team == (s.mode as KFSiege).attackers():
		return 2000.0
	return 420.0


func _operate(it: KFIntent, dt: float) -> void:
	var engine: KFMachine = s.machine_by_id(p.machine)
	if engine == null:
		return
	engine_time += dt
	engine_aim_timer -= dt
	if engine_aim_timer <= 0.0:
		engine_aim_timer = 0.5
		engine_aim = _engine_target(engine, _engine_reach(engine))
		aim_offset = (rng.randf() - 0.5) * 0.35 * float(level["aim_error"])
	var foe_close: bool = false
	for o: KFPlayerSim in s.players:
		if o.alive and o.team != p.team and o.pos.distance_to(p.pos) < 40.0:
			foe_close = true
	if absf(engine.vel.x) > 4.0:
		engine_time = minf(engine_time, 20.0)      # still rolling into range
	if foe_close or engine_time > 45.0 or engine_aim == Vector2.INF:
		it.interact = true
		engine_rest = 8.0
		return
	var dx: float = engine_aim.x - engine.pos.x
	if engine.kind == KFMachine.Kind.CATAPULT and absf(dx) > 245.0:
		it.move.x = signf(dx)
		return
	var dir: Vector2
	if engine.kind == KFMachine.Kind.CATAPULT:
		dir = KFCombat.lob_dir(engine.muzzle(), engine_aim, KFMachine.BOULDER_SPEED.y, KFProjectile.BOULDER_GRAVITY)
	else:
		dir = KFCombat.ballistic_dir(engine.muzzle(), engine_aim, KFMachine.BOLT_SPEED.y, KFProjectile.BOLT_GRAVITY)
	it.aim = dir.rotated(aim_offset)
	it.use_held = engine.reload <= 0.0 and engine.charge < 1.0


func _should_chase() -> bool:
	if p.cls == KFClasses.BUILDER or seen_timer > 0.0:
		return false
	if target.carrying == p.team:
		return true
	if role == Role.DEFEND and p.cls != KFClasses.ARCHER:
		return absf(target.pos.x - s.mode.spawns[p.team].x) < 260.0
	# Attackers keep to the objective and only turn for nearby enemies,
	# except Knights, who hunt down archers shooting at them.
	# Targets up on walls and towers are left alone: chasing them only ends in
	# standing at the foot of the wall.
	var d: float = p.chest().distance_to(target.chest())
	if target.pos.y < p.pos.y - 3.0 * KFBlocks.TILE:
		return false
	if p.cls == KFClasses.KNIGHT and target.cls == KFClasses.ARCHER:
		return d < 160.0
	return d < (70.0 if p.cls == KFClasses.KNIGHT else 40.0)


## A living teammate Knight that is out pushing toward the enemy.
func _pushing_mate() -> KFPlayerSim:
	var home: float = s.mode.spawns[p.team].x
	for o: KFPlayerSim in s.players:
		if o.team == p.team and o != p and o.alive and o.cls == KFClasses.KNIGHT and absf(o.pos.x - home) > 200.0:
			return o
	return null


func _pick_target() -> void:
	var m: KFConquest = s.mode
	if m != null and not m.combat_allowed():
		target = null
		return
	var reach: float = ENGAGE_RANGE[p.cls] * float(level["range"])
	if p.carrying >= 0:
		reach = 22.0
	var best: KFPlayerSim = null
	var best_d: float = reach
	for o: KFPlayerSim in s.players:
		if not o.alive or o.team == p.team or s.hidden_from(p, o):
			continue
		var d: float = p.chest().distance_to(o.chest())
		if o.carrying == p.team:
			d *= 0.5
		if d < best_d and (d < 26.0 or KFCombat.line_of_sight(s.world, p.chest(), o.chest(), p.team)):
			best = o
			best_d = d
	if best != target:
		target = best
		seen_timer = float(level["reaction"]) * (0.8 + rng.randf() * 0.5)


func _set_goal(cell: Vector2i, hold: bool) -> void:
	goal_hold = hold
	if cell.distance_squared_to(goal) > 4 or path.is_empty():
		goal = cell
		repath_timer = 0.0
		_search = null
	goal = cell


# ------------------------------------------------------------------ combat
func _fight(it: KFIntent, dt: float) -> bool:
	shield_timer = maxf(0.0, shield_timer - dt)
	if target == null or not target.alive:
		target = null
		return false
	if s.mode != null and not s.mode.combat_allowed():
		return false
	seen_timer -= dt
	if seen_timer > 0.0:
		return false
	var d: Vector2 = target.pos - p.pos
	match p.cls:
		KFClasses.KNIGHT:
			return _fight_knight(it, d)
		KFClasses.ARCHER:
			return _fight_archer(it, d)
	return _fight_builder(it, d)


func _fight_knight(it: KFIntent, d: Vector2) -> bool:
	var adx: float = absf(d.x)
	var close: bool = adx < 26.0 and absf(d.y) < 18.0
	if p.carrying >= 0 and not close:
		return false
	if p.current_item() != KFItems.SWORD:
		it.select_slot = 0
	var threat: bool = _arrow_threat() or (target.cls == KFClasses.KNIGHT and adx < 28.0 and absf(d.y) < 18.0 \
			and ((target.charging and target.charge > 0.2) or (target.attack != KFCombat.Attack.NONE and target.attack_t < 0.08)))
	if threat and not threat_prev and rng.randf() < float(level["block"]):
		shield_timer = 0.3 + rng.randf() * 0.25
	threat_prev = threat
	# Walk into arrow fire behind the shield, re-deciding about once a second.
	if not close and target.cls == KFClasses.ARCHER and adx < 170.0 and shield_timer <= 0.0 and not p.charging:
		if rng.randf() < float(level["block"]) * 0.04:
			shield_timer = 0.8 + rng.randf() * 0.8
	if shield_timer > 0.0 and not p.charging:
		it.secondary_held = true
		if close:
			it.move.x = signf(d.x) * 0.3
		return close
	if p.charging:
		var reach: float = 17.0 if p.charge >= KFCombat.POWER_CHARGE else 14.0
		var ready: bool = p.charge >= charge_goal and adx <= reach + 5.0 and absf(d.y) < 18.0
		it.use_held = not ready and p.charge < KFCombat.MAX_CHARGE - 0.05
	elif close and p.attack == KFCombat.Attack.NONE and p.cooldown <= 0.0:
		it.use_held = true
		if rng.randf() < float(level["power"]):
			charge_goal = KFCombat.POWER_CHARGE + 0.02 + rng.randf() * 0.12
		else:
			charge_goal = 0.04 + rng.randf() * 0.1
	if not close:
		return false
	if adx > 11.0:
		it.move.x = signf(d.x)
	elif adx < 6.0:
		it.move.x = -signf(d.x) * 0.25
	else:
		it.move.x = signf(d.x) * 0.25
	if d.y < -12.0 and p.grounded:
		it.jump_pressed = true
		jump_ticks = 12
	return true


func _fight_archer(it: KFIntent, d: Vector2) -> bool:
	var adx: float = absf(d.x)
	if adx < 16.0 and absf(d.y) < 16.0:
		dagger_toggle = not dagger_toggle
		it.secondary_held = dagger_toggle
		it.move.x = -signf(d.x) * 0.25 if adx < 6.0 else signf(d.x) * 0.25
		return true
	var visible: bool = KFCombat.line_of_sight(s.world, p.chest(), target.chest(), p.team)
	if visible:
		var lead: Vector2 = target.chest() + target.vel * (p.chest().distance_to(target.chest()) / KFCombat.ARROW_SPEED[2]) * 0.6
		var dir: Vector2 = KFCombat.ballistic_dir(p.chest(), lead, KFCombat.ARROW_SPEED[2], KFProjectile.ARROW_GRAVITY)
		if p.charging:
			it.aim = dir.rotated(aim_offset)
			it.use_held = p.charge < charge_goal
			if not it.use_held:
				shot_pause = (0.3 + rng.randf() * 0.6) * float(level["pace"])
		elif p.cooldown <= 0.0 and p.attack == KFCombat.Attack.NONE and shot_pause <= 0.0 and not _shielded_from_me(target):
			it.aim = dir
			it.use_held = true
			charge_goal = KFCombat.BOW_STAGE_TIMES[1] + 0.02 + rng.randf() * 0.2
			aim_offset = (rng.randf() - 0.5) * 2.0 * float(level["aim_error"])
	if adx > 150.0 or not visible:
		return false
	if adx < 30.0:
		it.move.x = -signf(d.x)
	elif goal_hold or adx < 120.0:
		it.move.x = 0.0
	else:
		return false
	return true


## A raised shield turned toward this bot: arrows would only bounce.
func _shielded_from_me(o: KFPlayerSim) -> bool:
	return o.shielding and signf(p.pos.x - o.pos.x) == o.facing


func _fight_builder(it: KFIntent, d: Vector2) -> bool:
	if absf(d.x) < 14.0 and absf(d.y) < 16.0:
		it.select_slot = 0
		it.use_held = true
		# Aim at the enemy, never at the ground: a missed swing must not dig pits.
		it.has_target = true
		it.target_cell = KFWorldGrid.cell_at(target.chest())
		it.move.x = signf(d.x) * 0.25
		return true
	return false


## Knights raise the shield when an enemy archer draws at them, judging each
## draw once (by skill), and keep it up until the arrow is loosed.
func _shield_from_archers(it: KFIntent) -> void:
	if p.charging or p.attack != KFCombat.Attack.NONE or (s.mode != null and not s.mode.combat_allowed()):
		return
	for o: KFPlayerSim in s.players:
		if o.team == p.team or not o.alive or o.cls != KFClasses.ARCHER or not o.charging:
			continue
		if p.chest().distance_to(o.chest()) > 190.0:
			continue
		if int(watched_draws.get(o.id, -1)) != o.action_serial:
			watched_draws[o.id] = o.action_serial
			if rng.randf() < float(level["block"]) + 0.2 and KFCombat.line_of_sight(s.world, o.chest(), p.chest(), o.team):
				shield_timer = maxf(shield_timer, 1.0)
		if shield_timer > 0.0:
			it.secondary_held = true
			if absf(o.pos.x - p.pos.x) > 2.0 and absf(it.move.x) < 0.2:
				it.move.x = signf(o.pos.x - p.pos.x) * 0.25
			return


func _arrow_threat() -> bool:
	for proj: KFProjectile in s.projectiles:
		if proj.team == p.team or proj.stuck or proj.kind != KFProjectile.Kind.ARROW:
			continue
		var to_me: Vector2 = p.chest() - proj.pos
		if to_me.length() < 56.0 and to_me.dot(proj.vel) > 0.0:
			return true
	return false


# ------------------------------------------------------------------ building
## Builder plan: raise the castle blueprints in order. Returns true while it
## controls the bot this tick.
func _build(it: KFIntent, dt: float) -> bool:
	if p.cls != KFClasses.BUILDER or s.mode == null or p.carrying >= 0:
		return false
	if s.mode.phase == KFConquest.Phase.WAR and target != null and absf(target.pos.x - p.pos.x) < 60.0:
		return false
	var site: int = build_site if not p.blueprint_job.is_empty() and build_site >= 0 else _next_site()
	if site < 0:
		return false
	if site != build_site:
		build_site = site
		site_timer = 0.0
	site_timer += dt
	if site_timer > 25.0:
		skipped[site] = true
		p.blueprint_job.clear()
		return false
	var spec: Array = CASTLE[site]
	var origin: Vector2i = _site_origin(site)
	var dims: Vector2i = KFBlueprints.size(int(spec[0]))
	var stand_x: int = origin.x - 1 if p.team == 0 else origin.x + dims.x
	var stand: Vector2i = _ground_cell(stand_x)
	var feet: Vector2i = KFNav.feet_cell(p)
	# Stand on the far half of the cell next to the site: a centred body still
	# pokes 0.5-2 px into the first column and would block its own blocks.
	var spot: float = stand.x * KFBlocks.TILE + (2.0 if p.team == 0 else 6.0)
	var at_stand: bool = feet == stand and absf(p.pos.x - spot) < 1.2 and p.grounded
	if not at_stand:
		if feet == stand and p.grounded:
			it.move.x = signf(spot - p.pos.x) * 0.3
		else:
			_set_goal(stand, true)
			_move(it)
		return true
	if p.blueprint_job.is_empty():
		var index: int = int(spec[0])
		if not s.blueprint_fits(p, index, origin):
			skipped[site] = true
			return true
		it.select_slot = p.hotbar.find(KFItems.blueprint_item(index))
		it.place_blueprint = true
		it.blueprint_cell = Vector2i(origin.x + dims.x / 2, origin.y)
	return true


func _site_origin(site: int) -> Vector2i:
	var spec: Array = CASTLE[site]
	var dims: Vector2i = KFBlueprints.size(int(spec[0]))
	var x0: int = int(spec[1])
	if p.team == 1:
		x0 = KFMapGen.mirror_x(x0 + dims.x - 1)
	return Vector2i(x0, s.mode.ground - 1)


func _next_site() -> int:
	for site: int in CASTLE.size():
		if skipped.has(site):
			continue
		var index: int = int(CASTLE[site][0])
		var missing: Dictionary = {}
		var any_missing: bool = false
		for e: Vector3i in KFBlueprints.cells(index, _site_origin(site), p.team, p.team == 1):
			var here: int = s.world.get_block(e.x, e.y)
			if here == e.z:
				continue
			if here != KFBlocks.AIR:
				any_missing = false
				missing.clear()
				break
			any_missing = true
			for key: String in KFBlocks.cost(e.z):
				missing[key] = int(missing.get(key, 0)) + int(KFBlocks.cost(e.z)[key])
		if any_missing and p.can_afford(missing):
			return site
	return -1


func _tower_top() -> Vector2i:
	var origin: Vector2i = _site_origin(0)
	return Vector2i(origin.x + 1, origin.y - 6)


# ------------------------------------------------------------------ movement
func _move(it: KFIntent) -> void:
	var feet: Vector2i = KFNav.feet_cell(p)
	if goal_hold and absi(feet.x - goal.x) <= 1 and feet.y == goal.y and p.grounded:
		path.clear()
		var tx: float = goal.x * KFBlocks.TILE + 4.0
		if absf(tx - p.pos.x) > 2.0 and p.grounded:
			it.move.x = signf(tx - p.pos.x) * 0.5
		return
	# Bots take turns to search paths so several never search on the same tick.
	# Path searches are the only expensive bot work: at most one per tick for
	# all bots together (a shared token), so a phone never gets a spike.
	# A finished (or empty) path may replan early, but never more than twice a
	# second: unreachable goals would otherwise search on every tick.
	var wants: bool = repath_timer <= 0.0 or (path_i >= path.size() and feet != goal and repath_timer < REPATH_INTERVAL - 0.5)
	if (_search != null or wants) and s.nav_tokens > 0:
		s.nav_tokens -= 1
		_replan(feet)
	_follow(it, feet)


## Advances (or starts) the sliced path search; the old path is followed
## until the new one is ready.
func _replan(feet: Vector2i) -> void:
	if _search == null:
		_search = KFPathSearch.new()
		_search.start(nav, feet, _waypoint(feet), KFNav.NODE_LIMIT)
		_search_chasing = chasing
		repath_timer = REPATH_INTERVAL + rng.randf() * 0.5
	if not _search.step(SEARCH_SLICE):
		return
	var waypoint: Vector2i = _search.goal
	path = _search.result()
	_search = null
	path_i = 0
	for k: int in mini(path.size(), 6):
		if path[k].x == feet.x and path[k].y == feet.y:
			path_i = k + 1
	var end: Vector2i = feet if path.is_empty() else Vector2i(path[-1].x, path[-1].y)
	if _search_chasing and target != null and end.distance_squared_to(waypoint) > 9:
		# Can't get there (up a wall, down a pit): leave that enemy alone a while.
		unreachable = target
		unreachable_timer = 5.0
	path_goal = goal
	repath_timer = REPATH_INTERVAL + rng.randf() * 0.5
	replans += 1


## Far goals are approached through surface waypoints at most WAYPOINT_SPAN
## columns ahead, so the search budget is never exhausted and bots never
## follow a greedy partial path into a dead end.
func _waypoint(feet: Vector2i) -> Vector2i:
	if absi(goal.x - feet.x) <= WAYPOINT_SPAN:
		return goal
	var x: int = feet.x + signi(goal.x - feet.x) * WAYPOINT_SPAN
	return _ground_cell(x)


func _follow(it: KFIntent, feet: Vector2i) -> void:
	if path_i >= path.size():
		return
	for k: int in range(path_i, mini(path_i + 5, path.size())):
		if path[k].x == feet.x and path[k].y == feet.y:
			path_i = k + 1
			break
	if path_i >= path.size():
		return
	var node: Vector3i = path[path_i]
	var prev: Vector2i = Vector2i(path[path_i - 1].x, path[path_i - 1].y) if path_i > 0 else feet
	var tx: float = node.x * KFBlocks.TILE + 4.0
	var dxp: float = tx - p.pos.x
	match node.z:
		KFNav.Move.WALK, KFNav.Move.FALL:
			it.move.x = signf(dxp) if absf(dxp) > 1.0 else 0.0
		KFNav.Move.JUMP:
			it.move.x = signf(dxp)
			var dist: int = absi(node.x - prev.x)
			var ready: bool = dist <= 1 or absf(p.vel.x) > 40.0 or absf(p.pos.x - (prev.x * KFBlocks.TILE + 4.0)) > 2.0
			if p.grounded and feet == prev and jump_ticks <= 0 and ready:
				it.jump_pressed = true
				jump_ticks = 20
			elif not p.grounded and prev.y - node.y >= 3 and p.vel.y > -50.0 and p.wall_hops > 0:
				it.jump_pressed = true
		KFNav.Move.CLIMB:
			it.move.y = -1.0 if node.y < feet.y else 1.0
			it.move.x = signf(dxp) * 0.6 if absf(dxp) > 1.5 else 0.0
		KFNav.Move.DROP:
			it.move.y = 1.0
			it.move.x = signf(dxp) * 0.4 if absf(dxp) > 2.0 else 0.0
		KFNav.Move.BREAK:
			_break(it, node)


func _break(it: KFIntent, node: Vector3i) -> void:
	var cell: Vector2i = Vector2i(-1, -1)
	for r: int in [node.y, node.y - 1, node.y - 2]:
		if not nav.passable(node.x, r):
			cell = Vector2i(node.x, r)
			break
	if cell.x < 0:
		return
	var side: float = signf(node.x * KFBlocks.TILE + 4.0 - p.pos.x)
	it.move.x = side * 0.25
	break_timer += s.last_dt
	if break_timer > 8.0:
		break_timer = 0.0
		repath_timer = 0.0
		return
	var structure: bool = KFBlocks.is_placed(s.world.get_block(cell.x, cell.y))
	if p.cls == KFClasses.KNIGHT and structure and p.bombs > 0 and not p.charging and p.attack == KFCombat.Attack.NONE:
		if p.current_item() != KFItems.BOMB:
			it.select_slot = 1
		elif p.cooldown <= 0.0 and not p.prev_use:
			it.use_held = true
			it.aim = Vector2(side, -0.35).normalized()
			retreat_timer = 2.8
			retreat_dir = -side
		return
	if p.cls == KFClasses.KNIGHT:
		if p.current_item() != KFItems.SWORD:
			it.select_slot = 0
		if p.charging:
			it.use_held = p.charge < KFCombat.POWER_CHARGE + 0.05
		elif p.attack == KFCombat.Attack.NONE and p.cooldown <= 0.0:
			it.use_held = true
	elif p.cls == KFClasses.BUILDER:
		it.select_slot = 0
		it.use_held = true
		it.has_target = true
		it.target_cell = cell


func _unstick(it: KFIntent, dt: float) -> void:
	_check_trapped(it, dt)
	if wiggle > 0.0:
		wiggle -= dt
		it.move.x = wiggle_dir
		return
	var moving_goal: bool = not path.is_empty() and path_i < path.size()
	if not moving_goal or p.charging or p.shielding:
		stuck_timer = 0.0
		last_pos = p.pos
		return
	if p.pos.distance_to(last_pos) > 3.0:
		last_pos = p.pos
		stuck_timer = 0.0
		stuck_count = 0
		break_timer = 0.0 if path[path_i].z != KFNav.Move.BREAK else break_timer
		return
	stuck_timer += dt
	if path[path_i].z == KFNav.Move.BREAK:
		return
	if stuck_timer > 1.2:
		stuck_timer = 0.0
		stuck_count += 1
		repath_timer = 0.0
		if stuck_count >= 2 and p.cls == KFClasses.ARCHER and p.special_cd <= 0.0:
			# Trapped archers hang a rope above themselves and climb out.
			it.special_pressed = true
			it.aim = Vector2(signf(goal.x - KFNav.feet_cell(p).x) * 0.15, -1.0).normalized()
		if stuck_count >= 2:
			stuck_events += 1
			wiggle = 0.4
			wiggle_dir = -1.0 if rng.randf() < 0.5 else 1.0
			it.jump_pressed = true
			jump_ticks = 14


## No real progress toward a goal for a long time (a pit, a sealed pocket):
## give up the life and respawn, as a stuck player would.
func _check_trapped(it: KFIntent, dt: float) -> void:
	var breaking: bool = path_i < path.size() and path[path_i].z == KFNav.Move.BREAK
	var walking: bool = not goal_hold and not breaking and not p.charging \
			and KFNav.feet_cell(p).distance_squared_to(goal) > 9 and s.mode != null \
			and s.mode.phase == KFConquest.Phase.WAR
	if not walking or p.pos.distance_to(trap_anchor) > 24.0:
		trap_anchor = p.pos
		trap_timer = 0.0
		return
	trap_timer += dt
	if trap_timer > 12.0:
		it.respawn_request = true
		trap_timer = 0.0


# ------------------------------------------------------------------ helpers
## The first cell from the top where a body stands on real ground (treetops
## and half-climbed trunks do not count).
func _ground_cell(x: int) -> Vector2i:
	var y: int = 2
	while y < s.world.height - 1:
		if nav.standable(x, y) and nav.support(x, y + 1) and s.world.get_block(x, y + 1) != KFBlocks.LEAVES:
			break
		y += 1
	return Vector2i(x, y)


func _flag_cell(at: Vector2) -> Vector2i:
	return KFWorldGrid.cell_at(at - Vector2(0.0, 0.01))
