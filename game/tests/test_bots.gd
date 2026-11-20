extends KFTestCase
## Bot navigation (path search and closed-loop following with real physics)
## and a short all-bot Conquest match as a smoke test.

const DT: float = 1.0 / 60.0
const GROUND: int = 30


func _world() -> KFWorldGrid:
	return flat_world(80, 40, GROUND)


func _nav(w: KFWorldGrid, team: int = 0, breaks: String = "") -> KFNav:
	var n: KFNav = KFNav.new()
	n.setup(w, team, breaks)
	return n


func _moves(path: Array[Vector3i]) -> Array[int]:
	var out: Array[int] = []
	for node: Vector3i in path:
		out.append(node.z)
	return out


func _ends_at(path: Array[Vector3i], cell: Vector2i) -> bool:
	return not path.is_empty() and Vector2i(path[-1].x, path[-1].y) == cell


## Runs one bot in a session on `w` until it reaches `goal` or time runs out.
## Returns the seconds it took, or -1.
func _drive(w: KFWorldGrid, start_x: int, goal: Vector2i, cls: int, team: int = 0, seconds: float = 8.0) -> float:
	var s: KFSession = KFSession.new()
	s.setup_world(w, Vector2(start_x * 8 + 4, GROUND * 8))
	var p: KFPlayerSim = s.add_player(team, cls, "BOT", true)
	p.spawn_as(cls, s.spawn)
	var bot: KFBot = KFBot.new()
	bot.setup(s, p, 1, KFBot.Role.ATTACK)
	bot.go_to(goal)
	for i: int in int(seconds * 60.0):
		var list: Array[KFIntent] = [bot.think(DT)]
		s.step(DT, list)
		if KFNav.feet_cell(p) == goal and p.grounded:
			return i / 60.0
	return -1.0


func test_flat_ground_is_a_straight_walk() -> void:
	var path: Array[Vector3i] = _nav(_world()).find_path(Vector2i(10, GROUND - 1), Vector2i(30, GROUND - 1))
	eq(path.size(), 20, "one node per column")
	check(not _moves(path).has(KFNav.Move.JUMP), "no jumps on flat ground")


func test_walls_up_to_three_high_are_climbed_four_are_not() -> void:
	var w: KFWorldGrid = _world()
	fill(w, Rect2i(20, GROUND - 2, 1, 2), KFBlocks.STONE)
	var path: Array[Vector3i] = _nav(w).find_path(Vector2i(10, GROUND - 1), Vector2i(30, GROUND - 1))
	check(_ends_at(path, Vector2i(30, GROUND - 1)), "the goal behind a two-high wall is reachable")
	check(_moves(path).has(KFNav.Move.JUMP), "by jumping")
	var w3: KFWorldGrid = _world()
	fill(w3, Rect2i(20, GROUND - 3, 1, 3), KFBlocks.STONE)
	check(_ends_at(_nav(w3).find_path(Vector2i(10, GROUND - 1), Vector2i(30, GROUND - 1)), Vector2i(30, GROUND - 1)),
		"a three-high wall is climbed with a wall hop")
	var w4: KFWorldGrid = _world()
	fill(w4, Rect2i(20, GROUND - 4, 1, 4), KFBlocks.STONE)
	var blocked: Array[Vector3i] = _nav(w4).find_path(Vector2i(10, GROUND - 1), Vector2i(30, GROUND - 1))
	check(not _ends_at(blocked, Vector2i(30, GROUND - 1)), "a four-high wall blocks")
	check(_ends_at(blocked, Vector2i(19, GROUND - 1)), "the partial path stops at the wall")


func test_ladders_gaps_and_platform_drops() -> void:
	var w: KFWorldGrid = _world()
	for y: int in range(GROUND - 8, GROUND):
		w.set_block(20, y, KFBlocks.LADDER)
	fill(w, Rect2i(21, GROUND - 8, 6, 1), KFBlocks.WOOD_BLOCK)
	var up: Array[Vector3i] = _nav(w).find_path(Vector2i(14, GROUND - 1), Vector2i(24, GROUND - 9))
	check(_ends_at(up, Vector2i(24, GROUND - 9)), "the ledge is reached")
	check(_moves(up).has(KFNav.Move.CLIMB), "by climbing")
	var gap: KFWorldGrid = _world()
	fill(gap, Rect2i(20, GROUND, 2, 8), KFBlocks.AIR)
	var across: Array[Vector3i] = _nav(gap).find_path(Vector2i(14, GROUND - 1), Vector2i(26, GROUND - 1))
	check(_ends_at(across, Vector2i(26, GROUND - 1)), "a two-wide pit is crossed")
	var plat: KFWorldGrid = _world()
	fill(plat, Rect2i(18, GROUND - 4, 6, 1), KFBlocks.PLATFORM)
	var down: Array[Vector3i] = _nav(plat).find_path(Vector2i(20, GROUND - 5), Vector2i(20, GROUND - 1))
	check(_ends_at(down, Vector2i(20, GROUND - 1)), "a platform can be dropped through")


func test_doors_open_for_the_own_team_and_break_for_knights() -> void:
	var w: KFWorldGrid = _world()
	# Four high, so nobody can wall-hop over it.
	for y: int in range(GROUND - 4, GROUND):
		w.set_block(20, y, KFBlocks.DOOR_RED)
	var goal: Vector2i = Vector2i(28, GROUND - 1)
	check(_ends_at(_nav(w, 0).find_path(Vector2i(12, GROUND - 1), goal), goal), "red walks through red doors")
	check(not _ends_at(_nav(w, 1).find_path(Vector2i(12, GROUND - 1), goal), goal), "an archer of blue cannot")
	var knight_path: Array[Vector3i] = _nav(w, 1, "wood").find_path(Vector2i(12, GROUND - 1), goal)
	check(_ends_at(knight_path, goal), "a blue knight plans to break through")
	check(_moves(knight_path).has(KFNav.Move.BREAK), "with a break step")


func test_bots_follow_paths_with_real_physics() -> void:
	var w: KFWorldGrid = _world()
	fill(w, Rect2i(20, GROUND - 2, 1, 2), KFBlocks.STONE)
	check(_drive(w, 10, Vector2i(30, GROUND - 1), KFClasses.KNIGHT) > 0.0, "walks and jumps a two-high wall")
	var w3: KFWorldGrid = _world()
	fill(w3, Rect2i(20, GROUND - 3, 1, 3), KFBlocks.STONE)
	check(_drive(w3, 10, Vector2i(30, GROUND - 1), KFClasses.KNIGHT) > 0.0, "wall-hops over a three-high wall")
	var ladder: KFWorldGrid = _world()
	for y: int in range(GROUND - 8, GROUND):
		ladder.set_block(20, y, KFBlocks.LADDER)
	# Ladders support only ladders, so the ledge rests on its own pillar.
	fill(ladder, Rect2i(21, GROUND - 8, 6, 1), KFBlocks.WOOD_BLOCK)
	fill(ladder, Rect2i(26, GROUND - 7, 1, 7), KFBlocks.WOOD_BLOCK)
	check(_drive(ladder, 14, Vector2i(24, GROUND - 9), KFClasses.ARCHER) > 0.0, "climbs a ladder onto a ledge")
	var gap: KFWorldGrid = _world()
	fill(gap, Rect2i(20, GROUND, 2, 8), KFBlocks.AIR)
	check(_drive(gap, 12, Vector2i(28, GROUND - 1), KFClasses.BUILDER) > 0.0, "jumps a pit")


func test_builders_dig_through_enemy_walls() -> void:
	var w: KFWorldGrid = _world()
	fill(w, Rect2i(20, GROUND - 3, 2, 3), KFBlocks.WOOD_BLOCK)
	var t: float = _drive(w, 12, Vector2i(28, GROUND - 1), KFClasses.BUILDER, 1, 20.0)
	check(t > 0.0, "a builder bot digs through a wooden wall (%.1f s)" % t)


func test_all_bot_match_runs_and_builds_castles() -> void:
	var m: KFMatch = KFMatch.new()
	m.setup({"seed": "SMOKE", "team_size": 3, "human_class": -1, "difficulty": 1, "build_time": 40.0, "war_time": 40.0})
	eq(m.session.players.size(), 6, "six bots")
	var started: int = Time.get_ticks_msec()
	for i: int in 40 * 60:
		m.step(DT)
	for team: int in 2:
		var builder: KFBot = null
		for id: int in m.bots:
			var bot: KFBot = m.bots[id]
			if bot.p.team == team and bot.p.cls == KFClasses.BUILDER:
				builder = bot
		var built: int = 0
		var total: int = 0
		for e: Vector3i in KFBlueprints.cells(0, builder._site_origin(0), team, team == 1):
			total += 1
			if m.session.world.get_block(e.x, e.y) == e.z:
				built += 1
		eq(built, total, "team %d raised its tower during the build phase" % team)
	for i: int in 40 * 60 + 10:
		m.step(DT)
	eq(m.session.mode.phase, KFConquest.Phase.ENDED, "the match reaches its end")
	var moved: int = 0
	for p: KFPlayerSim in m.session.players:
		if p.kills + p.deaths > 0:
			moved += 1
	check(moved > 0, "bots met and fought (%d took part in kills)" % moved)
	print("    smoke match: %d ms for 80 s of play" % (Time.get_ticks_msec() - started))
