extends KFTestCase
## Conquest rules and maps: symmetry, flags, captures, phases and zones.

const DT: float = 1.0 / 60.0


func _match(build_time: float = 0.0, war_time: float = 300.0) -> KFSession:
	var s: KFSession = KFSession.new()
	s.setup_conquest("CONQUEST-TEST", {"build_time": build_time, "war_time": war_time})
	return s


func _add(s: KFSession, team: int, cls: int) -> KFPlayerSim:
	var p: KFPlayerSim = s.add_player(team, cls, "P", false)
	p.spawn_as(cls, s.respawn_point(p))
	p.invuln = 0.0
	return p


func _tick(s: KFSession, ticks: int) -> void:
	for i: int in ticks:
		var list: Array[KFIntent] = []
		s.step(DT, list)


func _put_on(p: KFPlayerSim, at: Vector2) -> void:
	p.pos = at
	p.vel = Vector2.ZERO


func test_maps_are_mirror_symmetric() -> void:
	for seed_text: String in ["A", "KEEPFALL", "SIEGE-42"]:
		var w: KFWorldGrid = KFWorldGrid.new()
		KFMapGen.conquest(w, seed_text)
		var mismatches: int = 0
		for y: int in w.height:
			for x: int in w.width / 2:
				if w.get_block(x, y) != w.get_block(KFMapGen.mirror_x(x), y):
					mismatches += 1
		eq(mismatches, 0, "seed %s is symmetric" % seed_text)


func test_every_biome_land_and_sky_appears() -> void:
	var biomes: Dictionary = {}
	var lands: Dictionary = {}
	var skies: Dictionary = {}
	for i: int in 60:
		var seed_text: String = "BIOME-%d" % i
		biomes[KFMapGen.biome_for(seed_text)] = true
		lands[KFMapGen.land_for(seed_text)] = true
		skies[KFMapGen.sky_for(seed_text)] = true
	eq(biomes.size(), KFMapGen.BIOMES.size(), "every biome appears")
	eq(lands.size(), KFMapGen.LANDS.size(), "every land form appears")
	eq(skies.size(), KFMapGen.SKIES.size(), "every sky appears")
	var w: KFWorldGrid = KFWorldGrid.new()
	var meta: Dictionary = KFMapGen.conquest(w, "BIOME-3")
	eq(meta["biome"], KFMapGen.biome_for("BIOME-3"), "the biome is a pure function of the seed")


func test_maps_have_ores_tall_trees_and_supported_mines() -> void:
	for i: int in 12:
		var s: KFSession = KFSession.new()
		s.setup_conquest("RICH-%d" % i, {"build_time": 0.0})
		var count: Dictionary = {}
		for id: int in s.world.cells:
			count[id] = int(count.get(id, 0)) + 1
		for ore: int in [KFBlocks.COAL_ORE, KFBlocks.IRON_ORE, KFBlocks.GOLD_ORE, KFBlocks.CRYSTAL]:
			check(int(count.get(ore, 0)) >= 2, "seed %d has %s" % [i, KFBlocks.NAMES[ore]])
		check(int(count.get(KFBlocks.TORCH, 0)) >= 2 and int(count.get(KFBlocks.LADDER, 0)) >= 8, "seed %d has mines" % i)
		eq(s.chunks.size(), 0, "seed %d: nothing in the mines lacks support" % i)
		var tallest: int = 0
		for x: int in s.world.width:
			var run: int = 0
			for y: int in s.world.height:
				run = run + 1 if s.world.get_block(x, y) == KFBlocks.TRUNK else 0
				tallest = maxi(tallest, run)
		check(tallest >= 7, "seed %d has tall trees (tallest %d)" % [i, tallest])


func test_maps_are_deterministic_per_seed() -> void:
	var a: KFWorldGrid = KFWorldGrid.new()
	var b: KFWorldGrid = KFWorldGrid.new()
	var c: KFWorldGrid = KFWorldGrid.new()
	KFMapGen.conquest(a, "same")
	KFMapGen.conquest(b, " SAME ")
	KFMapGen.conquest(c, "other")
	eq(a.checksum(), b.checksum(), "seeds are normalised")
	check(a.checksum() != c.checksum(), "different seeds give different maps")


func test_flag_stands_are_indestructible_and_reachable() -> void:
	for i: int in 24:
		var s: KFSession = KFSession.new()
		s.setup_conquest("REACH-%d" % i, {"build_time": 0.0})
		var m: KFConquest = s.mode
		var nav: KFNav = KFNav.new()
		nav.setup(s.world, 0, "")
		var start: Vector2i = KFWorldGrid.cell_at(m.spawns[0] - Vector2(0, 0.01))
		var goal: Vector2i = KFWorldGrid.cell_at(m.flag_home[1] - Vector2(0, 0.01))
		eq(s.world.get_block(m.stands[1].x, m.stands[1].y), KFBlocks.KEYSTONE, "stand %d is a keystone" % i)
		var path: Array[Vector3i] = nav.find_path(start, goal, 20000)
		check(not path.is_empty() and Vector2i(path[-1].x, path[-1].y) == goal, "seed %d: the enemy flag is reachable on foot" % i)


func test_build_phase_keeps_teams_apart() -> void:
	var s: KFSession = _match(30.0)
	var red: KFPlayerSim = _add(s, 0, KFClasses.KNIGHT)
	var blue: KFPlayerSim = _add(s, 1, KFClasses.KNIGHT)
	_put_on(red, Vector2(s.mode.mid_x - 10.0, red.pos.y))
	_tick(s, 1)
	check(red.pos.x <= s.mode.mid_x - KFConquest.BARRIER_HALF, "red cannot pass the barrier")
	eq(s.hit_player(blue, 2, red, Vector2(1, 0), 10.0), KFCombat.Hit.NONE, "no damage during the build phase")
	var far: Vector2i = KFWorldGrid.cell_at(Vector2(s.mode.mid_x + 60.0, 100.0))
	check(not s.mode.can_build(far, 0), "red cannot build on the blue side")
	check(s.mode.can_build(Vector2i(30, 20), 0), "red can build at home")
	_tick(s, 30 * 60 + 2)
	eq(s.mode.phase, KFConquest.Phase.WAR, "the war starts when the build time ends")
	check(s.mode.can_build(far, 0), "after that the whole map is open")


func test_stands_and_spawns_are_no_build_zones() -> void:
	var s: KFSession = _match()
	var stand: Vector2i = s.mode.stands[0]
	check(not s.mode.can_build(stand + Vector2i(0, -1), 0), "nothing on top of the flag")
	check(not s.mode.can_build(stand + Vector2i(2, -3), 1), "not next to it either")
	var sp: Vector2i = KFWorldGrid.cell_at(s.mode.spawns[1] - Vector2(0, 1))
	check(not s.mode.can_build(sp, 1), "spawns stay free")


func test_taking_and_capturing_the_flag_scores() -> void:
	var s: KFSession = _match()
	var red: KFPlayerSim = _add(s, 0, KFClasses.KNIGHT)
	_put_on(red, s.mode.flag_home[1])
	_tick(s, 1)
	eq(red.carrying, 1, "touching the enemy flag picks it up")
	eq(s.mode.flag_state[1], KFConquest.Flag.CARRIED, "the blue flag is carried")
	_put_on(red, s.mode.flag_home[0])
	_tick(s, 1)
	eq(s.mode.score[0], 1, "bringing it home scores")
	eq(red.carrying, -1, "the flag leaves the carrier")
	eq(s.mode.flag_state[1], KFConquest.Flag.HOME, "and returns to its stand")
	eq(red.captures, 1, "the capture is credited")


func test_capture_needs_your_own_flag_at_home() -> void:
	var s: KFSession = _match()
	var red: KFPlayerSim = _add(s, 0, KFClasses.KNIGHT)
	var blue: KFPlayerSim = _add(s, 1, KFClasses.KNIGHT)
	_put_on(red, s.mode.flag_home[1])
	_put_on(blue, s.mode.flag_home[0])
	_tick(s, 1)
	eq(blue.carrying, 0, "blue took the red flag")
	_put_on(red, s.mode.flag_home[0])
	_tick(s, 1)
	eq(s.mode.score[0], 0, "no capture while the own flag is away")


func test_dropped_flags_return_by_touch_or_time() -> void:
	var s: KFSession = _match()
	var red: KFPlayerSim = _add(s, 0, KFClasses.KNIGHT)
	var blue: KFPlayerSim = _add(s, 1, KFClasses.ARCHER)
	_put_on(red, s.mode.flag_home[1])
	_tick(s, 1)
	_put_on(red, Vector2(s.mode.mid_x, red.pos.y))
	s.kill(red, blue)
	eq(s.mode.flag_state[1], KFConquest.Flag.DROPPED, "the flag drops where the carrier dies")
	_put_on(blue, s.mode.flag_pos[1])
	_tick(s, 1)
	eq(s.mode.flag_state[1], KFConquest.Flag.HOME, "its own team returns it by touching it")
	_tick(s, int(KFConquest.RESPAWN_WAR * 60.0) + 2)
	_put_on(red, s.mode.flag_home[1])
	_tick(s, 1)
	_put_on(red, Vector2(s.mode.mid_x, red.pos.y))
	s.kill(red, blue)
	_put_on(blue, s.mode.spawns[1])
	_tick(s, int(KFConquest.FLAG_RETURN_TIME * 60.0) + 2)
	eq(s.mode.flag_state[1], KFConquest.Flag.HOME, "an untouched flag returns by itself")


func test_three_captures_win_and_freeze_the_match() -> void:
	var s: KFSession = _match()
	var red: KFPlayerSim = _add(s, 0, KFClasses.KNIGHT)
	for i: int in KFConquest.CAPTURES_TO_WIN:
		_put_on(red, s.mode.flag_home[1])
		_tick(s, 1)
		_put_on(red, s.mode.flag_home[0])
		_tick(s, 1)
	eq(s.mode.phase, KFConquest.Phase.ENDED, "the match ends")
	eq(s.mode.winner, 0, "red wins")
	var before: Vector2 = red.pos
	var run: KFIntent = KFIntent.new()
	run.move = Vector2(1, 0)
	var list: Array[KFIntent] = [run]
	for i: int in 30:
		s.step(DT, list)
	check(absf(red.pos.x - before.x) < 1.0, "inputs are ignored after the end")


func test_time_limit_picks_the_leader_then_kills_then_a_draw() -> void:
	var s: KFSession = _match(0.0, 1.0)
	_add(s, 0, KFClasses.KNIGHT)
	_tick(s, 70)
	eq(s.mode.winner, -1, "no score means a draw")
	var s2: KFSession = _match(0.0, 1.0)
	s2.mode.score[1] = 1
	_tick(s2, 70)
	eq(s2.mode.winner, 1, "the leader wins at the time limit")
	var s3: KFSession = _match(0.0, 1.0)
	var red: KFPlayerSim = _add(s3, 0, KFClasses.KNIGHT)
	_add(s3, 1, KFClasses.KNIGHT)
	red.kills = 2
	_tick(s3, 70)
	eq(s3.mode.winner, 0, "equal captures: more kills wins")
	check(s3.mode.won_on_kills(), "and the result says so")


func test_duel_is_best_of_three_rounds() -> void:
	var m: KFMatch = KFMatch.new()
	m.setup({"mode": "duel", "seed": "DUEL-TEST", "human_class": KFClasses.ARCHER})
	var s: KFSession = m.session
	check(s.mode is KFDuel, "duel mode")
	eq(s.players.size(), 2, "one against one")
	eq(s.players[0].cls, KFClasses.KNIGHT, "duels are knights only")
	check(not s.mode.has_flags, "no flags in a duel")
	check(not s.mode.can_build(Vector2i(20, 20), 0), "no building in a duel")
	for round_i: int in 2:
		s.kill(s.players[1], s.players[0])
		var list: Array[KFIntent] = [KFIntent.new(), KFIntent.new()]
		s.step(DT, list)
		eq(s.mode.score[0], round_i + 1, "round %d goes to red" % (round_i + 1))
		for i: int in int(KFDuel.ROUND_PAUSE * 60.0) + 5:
			s.step(DT, list)
		if round_i == 0:
			check(s.players[1].alive, "both fighters are back for the next round")
			eq(s.players[1].health, s.players[1].max_health, "at full health")
	eq(s.mode.phase, KFConquest.Phase.ENDED, "two round wins end the duel")
	eq(s.mode.winner, 0, "red wins")


func test_duel_bots_fight_each_other() -> void:
	var m: KFMatch = KFMatch.new()
	m.setup({"mode": "duel", "seed": "DUEL-BOTS", "human_class": -1, "difficulty": 1})
	for i: int in 30 * 120:
		m.step(1.0 / 30.0)
		if m.finished():
			break
	check(m.finished(), "a bot duel ends within two minutes (score %d:%d)" % [m.session.mode.score[0], m.session.mode.score[1]])


func test_siege_throne_tickets_and_time() -> void:
	var m: KFMatch = KFMatch.new()
	m.setup({"mode": "siege", "seed": "SIEGE-TEST", "human_class": KFClasses.KNIGHT, "build_time": 0.0, "war_time": 60.0})
	var s: KFSession = m.session
	var siege: KFSiege = s.mode as KFSiege
	check(siege != null, "siege mode")
	eq(siege.throne_cells.size(), 6, "a 3x2 throne")
	eq(siege.throne_hp(), siege.throne_hp_max, "the throne starts whole")
	var tower: Vector2i = Vector2i(KFMapGen.mirror_x(28), siege.ground - 2)
	check(s.world.get_block(tower.x, tower.y) != KFBlocks.AIR, "the defenders start with a castle")
	eq(s.chunks.size(), 0, "the ready castle stands on its own")
	var attacker: KFPlayerSim = s.players[0]
	eq(attacker.team, siege.attackers(), "the player attacks")
	var before: int = siege.tickets
	s.kill(attacker, null)
	eq(siege.tickets, before - 1, "an attacker death costs a ticket")
	for c: Vector2i in siege.throne_cells:
		s.remove_block(c, attacker)
	var list: Array[KFIntent] = []
	s.step(DT, list)
	eq(siege.phase, KFConquest.Phase.ENDED, "a destroyed throne ends the siege")
	eq(siege.winner, siege.attackers(), "the attackers win")
	var m2: KFMatch = KFMatch.new()
	m2.setup({"mode": "siege", "seed": "SIEGE-TEST", "human_class": KFClasses.KNIGHT, "build_time": 0.0, "war_time": 1.0})
	for i: int in 70:
		m2.session.step(DT, list)
	eq(m2.session.mode.winner, KFSiege.DEFENDERS, "time running out means the defenders win")


func test_class_change_only_inside_the_base() -> void:
	var s: KFSession = _match()
	var p: KFPlayerSim = _add(s, 0, KFClasses.KNIGHT)
	var change: KFIntent = KFIntent.new()
	change.choose_class = KFClasses.ARCHER
	var list: Array[KFIntent] = [change]
	s.step(DT, list)
	eq(p.cls, KFClasses.ARCHER, "class changes at the base")
	_put_on(p, Vector2(s.mode.mid_x, p.pos.y))
	change.choose_class = KFClasses.BUILDER
	s.step(DT, list)
	eq(p.cls, KFClasses.ARCHER, "not in the field")
	eq(p.next_cls, KFClasses.BUILDER, "but it is remembered for the next spawn")
