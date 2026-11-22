extends KFTestCase
## Trees (climbing, chopping, felling, hiding), spikes, powder kegs and the
## team stash.

const DT: float = 1.0 / 30.0
const GROUND: int = 24


func _world_with_tree(tree_x: int, height: int = 8) -> KFSession:
	var w: KFWorldGrid = flat_world(60, 40, GROUND)
	for y: int in range(GROUND - height, GROUND):
		w.set_block(tree_x, y, KFBlocks.TRUNK)
	for y: int in range(GROUND - height - 2, GROUND - height + 1):
		for x: int in range(tree_x - 2, tree_x + 3):
			if w.get_block(x, y) == KFBlocks.AIR:
				w.set_block(x, y, KFBlocks.LEAVES)
	w.take_dirty()
	var s: KFSession = KFSession.new()
	s.setup_world(w, Vector2(80, GROUND * 8))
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


func test_archers_climb_trunks_and_stand_on_leaves() -> void:
	var s: KFSession = _world_with_tree(20)
	var archer: KFPlayerSim = _player(s, KFClasses.ARCHER, 0, 20 * 8 + 4)
	var knight: KFPlayerSim = _player(s, KFClasses.KNIGHT, 0, 20 * 8 + 4)
	var up: KFIntent = KFIntent.new()
	up.move = Vector2(0, -1)
	_run(s, 90, [up, up])
	check(archer.pos.y < (GROUND - 7) * 8, "the archer climbed into the crown (feet at %.0f)" % archer.pos.y)
	eq(knight.pos.y, float(GROUND * 8), "a knight cannot climb a trunk")
	var idle: KFIntent = KFIntent.new()
	archer.pos = Vector2(22 * 8 + 4, (GROUND - 12) * 8)
	archer.climbing = false
	knight.pos = Vector2(22 * 8 + 4, (GROUND - 12) * 8)
	_run(s, 60, [idle, idle])
	check(archer.grounded and archer.pos.y <= (GROUND - 8) * 8, "the archer stands on the leaves (feet at %.0f)" % archer.pos.y)
	eq(knight.pos.y, float(GROUND * 8), "the knight falls through them")


func test_every_class_chops_and_wood_reaches_the_builder() -> void:
	for cls: int in [KFClasses.KNIGHT, KFClasses.ARCHER]:
		var s: KFSession = _world_with_tree(20)
		var chopper: KFPlayerSim = _player(s, cls, 0, 20 * 8 - 4)
		chopper.facing = 1
		var builder: KFPlayerSim = _player(s, KFClasses.BUILDER, 0, 100)
		builder.inventory["wood"] = 0
		var swing: KFIntent = KFIntent.new()
		var rest: KFIntent = KFIntent.new()
		var ticks: int = 0
		while s.falling_trees.is_empty() and ticks < 400:
			var on: bool = ticks % 14 < 3
			swing.use_held = on and cls == KFClasses.KNIGHT
			swing.secondary_held = on and cls == KFClasses.ARCHER
			_run(s, 1, [swing, rest])
			ticks += 1
		check(not s.falling_trees.is_empty(), "%s fells the tree" % KFClasses.LABELS[cls])
		eq(int(s.team_stash[0].get("wood", 0)), 8 * 3, "every trunk block goes to the team stash")
		check(builder.can_afford({"wood": 20}), "a builder can spend the stash")
		builder.pay({"wood": 20})
		eq(int(s.team_stash[0].get("wood", 0)), 4, "spending takes it out of the stash")
		for x: int in range(17, 24):
			for y: int in range(GROUND - 12, GROUND):
				check(s.world.get_block(x, y) == KFBlocks.AIR, "nothing of the tree is left standing")


func test_a_falling_tree_strikes_enemies_in_its_lane() -> void:
	var s: KFSession = _world_with_tree(20)
	var chopper: KFPlayerSim = _player(s, KFClasses.BUILDER, 0, 20 * 8 - 6)
	var victim: KFPlayerSim = _player(s, KFClasses.KNIGHT, 1, 24 * 8)
	var behind: KFPlayerSim = _player(s, KFClasses.KNIGHT, 1, 15 * 8)
	s.remove_block(Vector2i(20, GROUND - 1), chopper)
	var idle: KFIntent = KFIntent.new()
	_run(s, 10, [idle, idle, idle])
	eq(victim.health, victim.max_health, "the blow lands only when the tree does")
	_run(s, 25, [idle, idle, idle])
	check(victim.health < victim.max_health, "the tree hits the enemy it falls on")
	eq(behind.health, behind.max_health, "the tree falls away from the chopper")
	eq(chopper.health, chopper.max_health, "and never hits the one who cut it")


func test_neighbouring_tree_keeps_its_leaves() -> void:
	var s: KFSession = _world_with_tree(20)
	for y: int in range(GROUND - 8, GROUND):
		s.world.set_block(25, y, KFBlocks.TRUNK)
	for y: int in range(GROUND - 10, GROUND - 7):
		for x: int in range(23, 28):
			if s.world.get_block(x, y) == KFBlocks.AIR:
				s.world.set_block(x, y, KFBlocks.LEAVES)
	var by: KFPlayerSim = _player(s, KFClasses.BUILDER, 0, 100)
	s.remove_block(Vector2i(20, GROUND - 1), by)
	eq(s.world.get_block(26, GROUND - 9), KFBlocks.LEAVES, "leaves nearer to the other trunk stay")
	eq(s.world.get_block(19, GROUND - 9), KFBlocks.AIR, "its own leaves come down")


func test_archers_hide_in_the_leaves_until_they_act() -> void:
	var s: KFSession = _world_with_tree(20)
	var archer: KFPlayerSim = _player(s, KFClasses.ARCHER, 0, 0)
	var enemy: KFPlayerSim = _player(s, KFClasses.ARCHER, 1, 32 * 8)
	archer.pos = Vector2(19 * 8 + 4, (GROUND - 8) * 8)
	check(s.hidden_from(enemy, archer), "an archer in the crown is hidden from afar")
	check(KFCombat.nearest_visible_enemy(s, enemy, 400.0) == null, "auto-aim cannot see them")
	archer.reveal_timer = 1.0
	check(not s.hidden_from(enemy, archer), "shooting or being hit gives them away")
	archer.reveal_timer = 0.0
	enemy.pos = archer.pos + Vector2(20, 0)
	check(not s.hidden_from(enemy, archer), "so does coming close")
	archer.pos = Vector2(10 * 8, GROUND * 8)
	enemy.pos = Vector2(30 * 8, GROUND * 8)
	check(not s.hidden_from(enemy, archer), "on the ground nobody hides")


func test_bot_archers_climb_to_a_perch() -> void:
	var m: KFMatch = KFMatch.new()
	m.setup({"seed": "PERCH", "human_class": -1, "build_time": 0.0, "war_time": 300.0})
	var bot: KFBot = null
	for id: int in m.bots:
		if (m.bots[id] as KFBot).p.cls == KFClasses.ARCHER:
			bot = m.bots[id]
			break
	bot.nav.refresh()
	var perch: Vector2i = bot._find_perch(m.session.mode, 1 if bot.p.team == 0 else -1)
	check(perch.x >= 0, "there is a treetop to snipe from")
	if perch.x < 0:
		return
	bot.p.pos = Vector2((perch.x - 3) * 8 + 4, bot._ground_cell(perch.x - 3).y * 8 + 8)
	bot.go_to(perch)
	for o: KFPlayerSim in m.session.players:
		if o != bot.p:
			o.pos = Vector2(o.pos.x, o.pos.y)
	var best: float = INF
	for i: int in 420:
		m.session.nav_tokens = 1
		var intents: Array[KFIntent] = []
		for o: KFPlayerSim in m.session.players:
			intents.append(bot.think(DT) if o == bot.p else KFIntent.new())
		m.session.step(DT, intents)
		best = minf(best, bot.p.pos.distance_to(Vector2(perch.x * 8 + 4, perch.y * 8 + 8)))
	check(best < 20.0, "the bot climbs there (closest %.0f px)" % best)


func test_spikes_hurt_only_the_other_team_and_wear_out() -> void:
	var s: KFSession = _world_with_tree(50)
	for x: int in range(29, 33):
		s.world.set_block(x, GROUND - 1, KFBlocks.SPIKES_RED)
	var red: KFPlayerSim = _player(s, KFClasses.KNIGHT, 0, 30 * 8 + 4)
	var blue: KFPlayerSim = _player(s, KFClasses.KNIGHT, 1, 30 * 8 + 4)
	var idle: KFIntent = KFIntent.new()
	_run(s, 10, [idle, idle])
	eq(red.health, red.max_health, "own spikes are safe")
	check(blue.health < blue.max_health, "enemy spikes hurt")
	check(blue.in_spikes and blue.speed_factor() < red.speed_factor(), "and slow")
	_run(s, 120, [idle, idle])
	eq(s.world.get_block(30, GROUND - 1), KFBlocks.AIR, "spikes wear out")


func test_kegs_explode_and_chain() -> void:
	var s: KFSession = _world_with_tree(50)
	var red: KFPlayerSim = _player(s, KFClasses.BUILDER, 0, 200)
	var blue: KFPlayerSim = _player(s, KFClasses.KNIGHT, 1, 32 * 8)
	s.world.set_block(30, GROUND - 1, KFBlocks.KEG)
	s.world.set_block(33, GROUND - 1, KFBlocks.KEG)
	s.world.set_block(34, GROUND - 1, KFBlocks.STONE_BLOCK)
	s.damage_block(Vector2i(30, GROUND - 1), 1, red)
	eq(s.lit_kegs.size(), 1, "a blow lights the fuse")
	var idle: KFIntent = KFIntent.new()
	_run(s, 20, [idle, idle])
	eq(s.world.get_block(30, GROUND - 1), KFBlocks.KEG, "it burns for a moment")
	_run(s, 60, [idle, idle])
	eq(s.world.get_block(30, GROUND - 1), KFBlocks.AIR, "then it goes off")
	eq(s.world.get_block(33, GROUND - 1), KFBlocks.AIR, "and sets off the next keg")
	eq(s.world.get_block(34, GROUND - 1), KFBlocks.AIR, "walls beside it are wrecked")
	check(blue.health < blue.max_health, "enemies near it are hurt")
	eq(s.world.get_block(30, GROUND), KFBlocks.DIRT, "the earth stays whole")


func test_torches_light_caves() -> void:
	var w: KFWorldGrid = flat_world(40, 40, 10)
	for x: int in range(15, 25):
		w.set_block(x, 30, KFBlocks.AIR)
	var dark: KFLightMap = KFLightMap.new()
	dark.setup(w)
	eq(dark.glow_at(20, 30), 0, "a cave is dark")
	w.set_block(20, 30, KFBlocks.TORCH)
	dark.recompute(Rect2i(20, 30, 1, 1))
	eq(dark.glow_at(20, 30), KFBlocks.LIGHT[KFBlocks.TORCH], "a torch glows")
	eq(dark.glow_at(17, 30), KFBlocks.LIGHT[KFBlocks.TORCH] - 3, "its light spreads along the cave")
	w.set_block(20, 30, KFBlocks.AIR)
	dark.recompute(Rect2i(20, 30, 1, 1))
	eq(dark.glow_at(17, 30), 0, "and goes out with it")
