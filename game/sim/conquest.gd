class_name KFConquest
extends RefCounted
## Conquest rules. Each team has a flag on its stand. Carry the enemy flag to
## your own stand while your flag is at home to score. First to 3 captures, or
## the leader when time runs out, wins. A build phase with a barrier in the
## middle comes first. Events go to the owning session's `events`.

enum Phase { BUILD, WAR, ENDED }
enum Flag { HOME, CARRIED, DROPPED }

const BUILD_TIME: float = 90.0
const WAR_TIME: float = 390.0
const CAPTURES_TO_WIN: int = 3
const FLAG_RETURN_TIME: float = 15.0
const RESPAWN_BUILD: float = 1.0
const RESPAWN_WAR: float = 6.0
const BARRIER_HALF: float = 24.0
const FLAG_SIZE: Vector2 = Vector2(8, 14)
const BASE_RADIUS: float = 80.0

## The owning session, held weakly: the session owns the mode, not the reverse.
var session: KFSession:
	get:
		return _owner.get_ref() as KFSession
var _owner: WeakRef
var phase: int = Phase.BUILD
var time_left: float = 0.0
var build_time: float = BUILD_TIME
var war_time: float = WAR_TIME
var score: Array[int] = [0, 0]
var winner: int = -1
var flag_home: Array[Vector2] = []
var flag_pos: Array[Vector2] = []
var flag_state: Array[int] = [Flag.HOME, Flag.HOME]
var flag_carrier: Array[int] = [-1, -1]
var flag_timer: Array[float] = [0.0, 0.0]
var spawns: Array[Vector2] = []
var stands: Array[Vector2i] = []
var mid_x: float = 0.0
var ground: int = 0
## False for modes without flags (Duel): presentation and bots skip flag logic.
var has_flags: bool = true


func setup(owner: KFSession, meta: Dictionary, settings: Dictionary) -> void:
	_owner = weakref(owner)
	build_time = float(settings.get("build_time", BUILD_TIME))
	war_time = float(settings.get("war_time", WAR_TIME))
	for v: Vector2 in meta["flags"]:
		flag_home.append(v)
		flag_pos.append(v)
	for v: Vector2 in meta["spawns"]:
		spawns.append(v)
	for c: Vector2i in meta["stands"]:
		stands.append(c)
	mid_x = float(meta["mid_x"])
	ground = int(meta["ground"])
	if build_time > 0.0:
		phase = Phase.BUILD
		time_left = build_time
	else:
		phase = Phase.WAR
		time_left = war_time


func combat_allowed() -> bool:
	return phase == Phase.WAR


func spawn_point(team: int) -> Vector2:
	return spawns[team]


func respawn_time() -> float:
	return RESPAWN_BUILD if phase == Phase.BUILD else RESPAWN_WAR


func in_base(p: KFPlayerSim) -> bool:
	return absf(p.pos.x - spawns[p.team].x) <= BASE_RADIUS


func stand_rect(team: int) -> Rect2:
	var home: Vector2 = flag_home[team]
	return Rect2(home.x - FLAG_SIZE.x * 0.5 - 4.0, home.y - FLAG_SIZE.y, FLAG_SIZE.x + 8.0, FLAG_SIZE.y)


func flag_rect(team: int) -> Rect2:
	var p: Vector2 = flag_pos[team]
	return Rect2(p.x - FLAG_SIZE.x * 0.5, p.y - FLAG_SIZE.y, FLAG_SIZE.x, FLAG_SIZE.y)


## No building on the flag stands, the spawns, or (during the build phase) on
## the other side of the barrier.
func can_build(cell: Vector2i, team: int) -> bool:
	for t: int in 2:
		var stand: Vector2i = stands[t]
		if absi(cell.x - stand.x) <= 2 and cell.y >= stand.y - 6 and cell.y <= stand.y:
			return false
		var sp: Vector2i = KFWorldGrid.cell_at(spawns[t] - Vector2(0.0, 1.0))
		if absi(cell.x - sp.x) <= 2 and cell.y >= sp.y - 3 and cell.y <= sp.y:
			return false
	if phase == Phase.BUILD:
		var x: float = cell.x * KFBlocks.TILE + KFBlocks.TILE * 0.5
		return x < mid_x - BARRIER_HALF if team == 0 else x > mid_x + BARRIER_HALF
	return true


## Keeps players on their own side while the barrier stands.
func constrain(p: KFPlayerSim) -> void:
	if phase != Phase.BUILD:
		return
	var half_w: float = KFPlayerSim.SIZE.x * 0.5
	if p.team == 0 and p.pos.x > mid_x - BARRIER_HALF - half_w:
		p.pos.x = mid_x - BARRIER_HALF - half_w
		p.vel.x = minf(p.vel.x, 0.0)
	elif p.team == 1 and p.pos.x < mid_x + BARRIER_HALF + half_w:
		p.pos.x = mid_x + BARRIER_HALF + half_w
		p.vel.x = maxf(p.vel.x, 0.0)


func blocks_projectile(pos: Vector2) -> bool:
	return phase == Phase.BUILD and absf(pos.x - mid_x) < BARRIER_HALF


## Called by the session when a player dies (Siege counts respawn tickets).
func on_death(_p: KFPlayerSim) -> void:
	pass


func drop_flag(p: KFPlayerSim) -> void:
	var t: int = p.carrying
	if t < 0:
		return
	p.carrying = -1
	flag_state[t] = Flag.DROPPED
	flag_carrier[t] = -1
	flag_pos[t] = _ground_below(p.pos)
	flag_timer[t] = FLAG_RETURN_TIME
	session.events.append({"type": "flag_dropped", "team": t, "by": p.id})


func step(dt: float) -> void:
	if phase == Phase.ENDED:
		return
	time_left -= dt
	if phase == Phase.BUILD and time_left <= 0.0:
		phase = Phase.WAR
		time_left = war_time
		session.events.append({"type": "phase", "phase": phase})
	elif phase == Phase.WAR and time_left <= 0.0:
		_end(_leader())
		return
	if phase != Phase.WAR or not has_flags:
		return
	for t: int in 2:
		match flag_state[t]:
			Flag.CARRIED:
				_step_carried(t)
			Flag.DROPPED:
				flag_timer[t] -= dt
				if flag_timer[t] <= 0.0:
					_return_home(t, -1)
				else:
					_touch_loose_flag(t)
			Flag.HOME:
				_touch_loose_flag(t)
		if phase == Phase.ENDED:
			return


func _step_carried(t: int) -> void:
	var carrier: KFPlayerSim = session.player_by_id(flag_carrier[t])
	if carrier == null or not carrier.alive:
		return
	flag_pos[t] = carrier.pos
	var own: int = carrier.team
	if flag_state[own] == Flag.HOME and carrier.rect().intersects(stand_rect(own)):
		score[own] += 1
		carrier.captures += 1
		carrier.carrying = -1
		flag_carrier[t] = -1
		flag_state[t] = Flag.HOME
		flag_pos[t] = flag_home[t]
		session.events.append({"type": "flag_captured", "team": own, "by": carrier.id})
		if score[own] >= CAPTURES_TO_WIN:
			_end(own)


func _touch_loose_flag(t: int) -> void:
	var r: Rect2 = flag_rect(t)
	for p: KFPlayerSim in session.players:
		if not p.alive or not p.rect().intersects(r):
			continue
		if p.team == t:
			if flag_state[t] == Flag.DROPPED:
				_return_home(t, p.id)
				return
		elif p.carrying < 0:
			flag_state[t] = Flag.CARRIED
			flag_carrier[t] = p.id
			p.carrying = t
			p.blueprint_job.clear()
			session.events.append({"type": "flag_taken", "team": t, "by": p.id})
			return


func _return_home(t: int, by: int) -> void:
	flag_state[t] = Flag.HOME
	flag_carrier[t] = -1
	flag_pos[t] = flag_home[t]
	session.events.append({"type": "flag_returned", "team": t, "by": by})


## Leader at the time limit: captures first, then kills as the tie-breaker.
func _leader() -> int:
	if score[0] != score[1]:
		return 0 if score[0] > score[1] else 1
	var kills: Array[int] = team_kills()
	if kills[0] != kills[1]:
		return 0 if kills[0] > kills[1] else 1
	return -1


func team_kills() -> Array[int]:
	var kills: Array[int] = [0, 0]
	for p: KFPlayerSim in session.players:
		kills[p.team] += p.kills
	return kills


## True when the match ended on the kill tie-breaker rather than captures.
func won_on_kills() -> bool:
	return phase == Phase.ENDED and winner >= 0 and score[0] == score[1]


func _end(team: int) -> void:
	phase = Phase.ENDED
	winner = team
	time_left = 0.0
	session.events.append({"type": "match_end", "winner": team})


func _ground_below(at: Vector2) -> Vector2:
	var world: KFWorldGrid = session.world
	var x: int = floori(at.x / KFBlocks.TILE)
	var y: int = floori((at.y - 0.5) / KFBlocks.TILE)
	while y < world.height - 1 and not KFBlocks.is_solid(world.get_block(x, y + 1)) \
			and world.get_block(x, y + 1) != KFBlocks.PLATFORM:
		y += 1
	if KFBlocks.is_solid(world.get_block(x, y)):
		return at
	return Vector2(at.x, (y + 1) * KFBlocks.TILE)
