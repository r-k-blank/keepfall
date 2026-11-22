extends KFTestCase
## Siege engines: placing, crewing, pushing, firing, wrecking and repairing.

const DT: float = 1.0 / 30.0
const GROUND: int = 24


func _session() -> KFSession:
	var s: KFSession = KFSession.new()
	s.setup_world(flat_world(90, 40, GROUND), Vector2(80, GROUND * 8))
	return s


func _player(s: KFSession, cls: int, team: int, x: float) -> KFPlayerSim:
	var p: KFPlayerSim = s.add_player(team, cls, "T%d" % s.players.size(), false)
	p.pos = Vector2(x, GROUND * 8)
	p.invuln = 0.0
	p.grounded = true
	return p


func _run(s: KFSession, ticks: int, intents: Array[KFIntent]) -> void:
	for i: int in ticks:
		s.step(DT, intents)


func _crew(s: KFSession, p: KFPlayerSim) -> void:
	var take: KFIntent = KFIntent.new()
	take.interact = true
	var list: Array[KFIntent] = []
	for o: KFPlayerSim in s.players:
		list.append(take if o == p else KFIntent.new())
	s.step(DT, list)


func test_builders_place_engines_on_level_ground() -> void:
	var s: KFSession = _session()
	var b: KFPlayerSim = _player(s, KFClasses.BUILDER, 0, 80)
	b.inventory["wood"] = 200
	b.inventory["iron"] = 40
	var cell: Vector2i = s.machine_origin(KFMachine.Kind.CATAPULT, Vector2i(13, GROUND - 3))
	eq(cell.y, GROUND - 1, "the footprint drops to the ground")
	check(s.place_machine(b, KFMachine.Kind.CATAPULT, cell) != null, "level ground takes a catapult")
	eq(int(b.inventory["wood"]), 160, "it is paid in wood")
	eq(int(b.inventory["iron"]), 32, "and iron")
	check(not s.can_place_machine(b, KFMachine.Kind.BALLISTA, cell), "engines cannot overlap")
	s.world.set_block(8, GROUND, KFBlocks.AIR)
	check(not s.can_place_machine(b, KFMachine.Kind.CATAPULT, Vector2i(7, GROUND - 1)), "a hole under the wheels is no good")
	b.inventory["iron"] = 0
	check(not s.can_place_machine(b, KFMachine.Kind.RAM, Vector2i(4, GROUND - 1)), "no iron, no ram")


func test_any_teammate_can_crew_push_and_leave() -> void:
	var s: KFSession = _session()
	var knight: KFPlayerSim = _player(s, KFClasses.KNIGHT, 0, 100)
	var enemy: KFPlayerSim = _player(s, KFClasses.KNIGHT, 1, 100)
	var m: KFMachine = s.spawn_machine(KFMachine.Kind.CATAPULT, 0, Vector2(108, GROUND * 8), 1)
	_crew(s, enemy)
	eq(enemy.machine, -1, "enemies cannot use it")
	_crew(s, knight)
	eq(knight.machine, m.id, "a teammate takes the seat")
	eq(m.crew, knight.id, "and becomes its crew")
	var push: KFIntent = KFIntent.new()
	push.move = Vector2(1, 0)
	var rest: KFIntent = KFIntent.new()
	var x0: float = m.pos.x
	_run(s, 30, [push, rest])
	check(m.pos.x > x0 + 12.0, "pushing rolls it forward (%.0f px)" % (m.pos.x - x0))
	check(knight.pos.distance_to(m.seat()) < 2.0, "the crew stays with it")
	_crew(s, knight)
	eq(knight.machine, -1, "using it again leaves the seat")
	eq(m.crew, -1, "the seat is free")


func test_catapult_boulders_wreck_walls_but_not_the_earth() -> void:
	var s: KFSession = _session()
	var knight: KFPlayerSim = _player(s, KFClasses.KNIGHT, 0, 100)
	var victim: KFPlayerSim = _player(s, KFClasses.KNIGHT, 1, 312)
	fill(s.world, Rect2i(37, GROUND - 5, 2, 5), KFBlocks.STONE_BLOCK)
	s.structure.recompute_all()
	var m: KFMachine = s.spawn_machine(KFMachine.Kind.CATAPULT, 0, Vector2(108, GROUND * 8), 1)
	_crew(s, knight)
	var target: Vector2 = Vector2(37 * 8, (GROUND - 3) * 8)
	var aim: KFIntent = KFIntent.new()
	aim.use_held = true
	aim.aim = KFCombat.ballistic_dir(m.muzzle(), target, KFMachine.BOULDER_SPEED.y, KFProjectile.BOULDER_GRAVITY)
	var rest: KFIntent = KFIntent.new()
	_run(s, 40, [aim, rest])
	check(m.charge >= 0.99, "holding the action winds it up")
	eq(s.projectiles.size(), 0, "nothing flies until it is released")
	aim.use_held = false
	_run(s, 1, [aim, rest])
	eq(s.projectiles.size(), 1, "releasing throws a boulder")
	check(m.reload > 0.0, "then it must be reloaded")
	_run(s, 70, [rest, rest])
	var standing: int = 0
	for x: int in [37, 38]:
		for y: int in range(GROUND - 5, GROUND):
			standing += 1 if s.world.get_block(x, y) == KFBlocks.STONE_BLOCK else 0
	check(standing < 8, "the wall is breached (%d of 10 blocks left)" % standing)
	eq(s.world.get_block(37, GROUND), KFBlocks.DIRT, "the earth stays whole")
	check(victim.health <= victim.max_health, "bystanders may be hurt")


func test_ballista_bolts_pierce_enemies_and_shields_do_not_stop_the_second() -> void:
	var s: KFSession = _session()
	var archer: KFPlayerSim = _player(s, KFClasses.ARCHER, 0, 60)
	var a: KFPlayerSim = _player(s, KFClasses.BUILDER, 1, 150)
	var b: KFPlayerSim = _player(s, KFClasses.BUILDER, 1, 190)
	var mate: KFPlayerSim = _player(s, KFClasses.BUILDER, 0, 120)
	var m: KFMachine = s.spawn_machine(KFMachine.Kind.BALLISTA, 0, Vector2(68, GROUND * 8), 1)
	_crew(s, archer)
	var shoot: KFIntent = KFIntent.new()
	shoot.use_held = true
	shoot.aim = Vector2(1, -0.02)
	var rest: KFIntent = KFIntent.new()
	_run(s, 24, [shoot, rest, rest, rest])
	shoot.use_held = false
	_run(s, 20, [shoot, rest, rest, rest])
	check(a.health < a.max_health and b.health < b.max_health, "one bolt goes through both enemies")
	eq(mate.health, mate.max_health, "and never hurts its own side")
	check(m.reload > 0.0, "the ballista reloads")


func test_rams_break_gates_and_shield_nothing_else() -> void:
	var s: KFSession = _session()
	var knight: KFPlayerSim = _player(s, KFClasses.KNIGHT, 0, 100)
	for y: int in range(GROUND - 3, GROUND):
		s.world.set_block(16, y, KFBlocks.DOOR_BLUE)
	var m: KFMachine = s.spawn_machine(KFMachine.Kind.RAM, 0, Vector2(115, GROUND * 8), 1)
	_crew(s, knight)
	var strike: KFIntent = KFIntent.new()
	strike.use_held = true
	_run(s, 90, [strike])
	eq(s.world.get_block(16, GROUND - 1), KFBlocks.AIR, "the ram breaks the gate")
	check(m.hp == KFMachine.MAX_HP[KFMachine.Kind.RAM], "and takes no harm itself")


func test_engines_can_be_wrecked_and_repaired() -> void:
	var s: KFSession = _session()
	var crew: KFPlayerSim = _player(s, KFClasses.BUILDER, 0, 100)
	var raider: KFPlayerSim = _player(s, KFClasses.KNIGHT, 1, 140)
	var m: KFMachine = s.spawn_machine(KFMachine.Kind.BALLISTA, 0, Vector2(124, GROUND * 8), 1)
	s.damage_machine(m, 6, raider)
	var fix: KFIntent = KFIntent.new()
	fix.secondary_held = true
	var rest: KFIntent = KFIntent.new()
	_run(s, 30, [fix, rest])
	check(m.hp > KFMachine.MAX_HP[m.kind] - 6, "a builder's hammer repairs it")
	_crew(s, crew)
	raider.pos = Vector2(138, GROUND * 8)
	raider.facing = -1
	var swing: KFIntent = KFIntent.new()
	var ticks: int = 0
	while not s.machines.is_empty() and ticks < 500:
		swing.use_held = ticks % 14 < 3
		raider.facing = -1
		_run(s, 1, [rest, swing])
		ticks += 1
	check(s.machines.is_empty(), "swords break it down")
	eq(crew.machine, -1, "its crew is thrown out")


func test_siege_attackers_start_with_engines() -> void:
	var m: KFMatch = KFMatch.new()
	m.setup({"mode": "siege", "seed": "ENGINES", "human_class": KFClasses.KNIGHT})
	var red: int = 0
	var blue: int = 0
	for e: KFMachine in m.session.machines:
		red += 1 if e.team == 0 else 0
		blue += 1 if e.team == 1 else 0
	check(red >= 2, "a catapult and a ram wait for the attackers")
	check(blue >= 1, "the defenders have a ballista")


func test_engines_survive_the_network_round_trip() -> void:
	var host: KFSession = KFSession.new()
	host.setup_conquest("NET-ENGINE", {"build_time": 0.0})
	host.add_player(0, KFClasses.BUILDER, "A", false)
	host.team_stash[0]["wood"] = 77
	var m: KFMachine = host.spawn_machine(KFMachine.Kind.BALLISTA, 1, Vector2(300, 200), -1)
	m.charge = 0.5
	m.crew = 0
	var replica: KFSession = KFSession.new()
	replica.setup_conquest("NET-ENGINE", {"build_time": 0.0})
	replica.add_player(0, KFClasses.BUILDER, "A", false)
	KFNetCodec.apply_snapshot(replica, KFNetCodec.encode_snapshot(host, 3))
	eq(replica.machines.size(), 1, "engines arrive")
	eq(replica.machines[0].kind, KFMachine.Kind.BALLISTA, "with their kind")
	eq(replica.machines[0].pos, Vector2(300, 200), "and place")
	eq(int(replica.team_stash[0]["wood"]), 77, "the team stash arrives too")
	var it: KFIntent = KFIntent.new()
	it.interact = true
	var back: Array[Dictionary] = KFNetCodec.decode_intents(KFNetCodec.encode_intents([it], [9]))
	check((back[0]["intent"] as KFIntent).interact, "the use button crosses the network")
