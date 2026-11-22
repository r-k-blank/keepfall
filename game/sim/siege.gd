class_name KFSiege
extends KFConquest
## Siege: the defenders (blue) start with a castle and a Throne on their
## keystone; the attackers (red) share a limited pool of respawns and must
## destroy every throne block before the time runs out. A build phase with
## the usual barrier comes first so the defenders can fortify.

const DEFENDERS: int = 1
const ATTACK_TICKETS: int = 18
const SIEGE_BUILD: float = 120.0
const SIEGE_WAR: float = 300.0
## Defender castle as [blueprint, red-side origin x], mirrored to blue.
const CASTLE: Array = [[0, 26], [1, 31], [2, 16]]

var tickets: int = ATTACK_TICKETS
var throne_cells: Array[Vector2i] = []
var throne_hp_max: int = 0


func setup(owner: KFSession, meta: Dictionary, settings: Dictionary) -> void:
	var s: Dictionary = settings.duplicate()
	s["build_time"] = float(settings.get("build_time", SIEGE_BUILD))
	s["war_time"] = float(settings.get("war_time", SIEGE_WAR))
	super.setup(owner, meta, s)
	has_flags = false
	_raise_castle()


func attackers() -> int:
	return 1 - DEFENDERS


func _raise_castle() -> void:
	var w: KFWorldGrid = session.world
	var stand: Vector2i = stands[DEFENDERS]
	throne_cells.clear()
	for x: int in range(stand.x - 1, stand.x + 2):
		for y: int in [stand.y - 2, stand.y - 1]:
			w.set_block(x, y, KFBlocks.THRONE)
			throne_cells.append(Vector2i(x, y))
	throne_hp_max = throne_cells.size() * KFBlocks.HP[KFBlocks.THRONE]
	for spec: Array in CASTLE:
		var index: int = int(spec[0])
		var dims: Vector2i = KFBlueprints.size(index)
		var origin: Vector2i = Vector2i(KFMapGen.mirror_x(int(spec[1]) + dims.x - 1), ground - 1)
		for e: Vector3i in KFBlueprints.cells(index, origin, DEFENDERS, true):
			w.set_block(e.x, e.y, e.z)
	session.structure.recompute_all()
	_place_engines()


## The attackers bring a catapult and a ram, the defenders own a ballista.
func _place_engines() -> void:
	var t: float = KFBlocks.TILE
	var red: int = attackers()
	for spec: Array in [[KFMachine.Kind.CATAPULT, red, 23], [KFMachine.Kind.RAM, red, 33], [KFMachine.Kind.BALLISTA, DEFENDERS, 23]]:
		var team: int = int(spec[1])
		var column: int = int(spec[2]) if team == 0 else KFMapGen.mirror_x(int(spec[2]))
		session.spawn_machine(int(spec[0]), team, Vector2(column * t + t * 0.5, ground * t), 1 if team == 0 else -1)


func throne_hp() -> int:
	var total: int = 0
	for c: Vector2i in throne_cells:
		if session.world.get_block(c.x, c.y) == KFBlocks.THRONE:
			total += KFBlocks.HP[KFBlocks.THRONE] - session.world.get_damage(c.x, c.y)
	return total


## The nearest throne block still standing (bots aim at it).
func throne_target(from: Vector2) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: float = INF
	for c: Vector2i in throne_cells:
		if session.world.get_block(c.x, c.y) != KFBlocks.THRONE:
			continue
		var d: float = KFWorldGrid.cell_center(c).distance_to(from)
		if d < best_d:
			best = c
			best_d = d
	return best


func on_death(p: KFPlayerSim) -> void:
	if p.team != attackers() or phase != Phase.WAR:
		return
	tickets -= 1
	if tickets < 0:
		p.respawn_timer = 1.0e9


func drop_flag(p: KFPlayerSim) -> void:
	p.carrying = -1


func step(dt: float) -> void:
	if phase == Phase.ENDED:
		return
	time_left -= dt
	if phase == Phase.BUILD:
		if time_left <= 0.0:
			phase = Phase.WAR
			time_left = war_time
			session.events.append({"type": "phase", "phase": phase})
		return
	if throne_hp() <= 0:
		_end(attackers())
		return
	if time_left <= 0.0:
		_end(DEFENDERS)
		return
	if tickets < 0:
		for p: KFPlayerSim in session.players:
			if p.team == attackers() and p.alive:
				return
		_end(DEFENDERS)
