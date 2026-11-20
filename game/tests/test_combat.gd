extends KFTestCase
## Class actions and damage rules: sword, shield, bow, bombs, specials, deaths.

const DT: float = 1.0 / 60.0
const GROUND: int = 30


func _arena() -> KFSession:
	var s: KFSession = KFSession.new()
	s.setup_world(flat_world(90, 40, GROUND), Vector2(40 * 8 + 4, GROUND * 8))
	return s


func _put(s: KFSession, team: int, cls: int, x: int) -> KFPlayerSim:
	var p: KFPlayerSim = s.add_player(team, cls, "P%d" % s.players.size(), false)
	p.spawn_as(cls, Vector2(x * 8 + 4, GROUND * 8))
	p.invuln = 0.0
	p.facing = 1 if team == 0 else -1
	p.grounded = true
	return p


## Steps the session; `plan` maps player id -> KFIntent used for every tick.
func _run(s: KFSession, ticks: int, plan: Dictionary = {}) -> void:
	for i: int in ticks:
		var list: Array[KFIntent] = []
		for p: KFPlayerSim in s.players:
			list.append(plan.get(p.id, KFIntent.new()))
		s.step(DT, list)


func _hold(use: bool = false, secondary: bool = false) -> KFIntent:
	var it: KFIntent = KFIntent.new()
	it.use_held = use
	it.secondary_held = secondary
	return it


func _slash(s: KFSession, knight: KFPlayerSim, hold_ticks: int) -> void:
	_run(s, hold_ticks, {knight.id: _hold(true)})
	_run(s, 20)


func test_quick_slash_hits_the_enemy_in_front() -> void:
	var s: KFSession = _arena()
	var knight: KFPlayerSim = _put(s, 0, KFClasses.KNIGHT, 20)
	var enemy: KFPlayerSim = _put(s, 1, KFClasses.ARCHER, 22)
	_slash(s, knight, 2)
	eq(enemy.health, 4, "a quick slash takes one heart")
	check(enemy.pos.x > 22 * 8 + 4, "the hit knocks the enemy back")


func test_friendly_fire_is_off() -> void:
	var s: KFSession = _arena()
	var knight: KFPlayerSim = _put(s, 0, KFClasses.KNIGHT, 20)
	var mate: KFPlayerSim = _put(s, 0, KFClasses.ARCHER, 22)
	_slash(s, knight, 2)
	eq(mate.health, 6, "teammates are never hurt")


func test_shield_blocks_only_from_the_front() -> void:
	var s: KFSession = _arena()
	var knight: KFPlayerSim = _put(s, 0, KFClasses.KNIGHT, 20)
	var guard: KFPlayerSim = _put(s, 1, KFClasses.KNIGHT, 22)
	guard.facing = -1
	var shield: KFIntent = _hold(false, true)
	_run(s, 2, {knight.id: _hold(true), guard.id: shield})
	_run(s, 20, {guard.id: shield})
	eq(guard.health, 10, "a raised shield facing the attacker blocks")
	var s2: KFSession = _arena()
	var k2: KFPlayerSim = _put(s2, 0, KFClasses.KNIGHT, 20)
	var g2: KFPlayerSim = _put(s2, 1, KFClasses.KNIGHT, 22)
	g2.facing = 1
	_run(s2, 2, {k2.id: _hold(true), g2.id: shield})
	_run(s2, 20, {g2.id: shield})
	eq(g2.health, 8, "a shield facing away does not block")


func test_charged_slash_hits_harder_and_cuts_wood() -> void:
	var s: KFSession = _arena()
	var knight: KFPlayerSim = _put(s, 0, KFClasses.KNIGHT, 20)
	var enemy: KFPlayerSim = _put(s, 1, KFClasses.ARCHER, 22)
	_slash(s, knight, 30)
	eq(enemy.health, 2, "a charged slash takes two hearts")
	var s2: KFSession = _arena()
	var k2: KFPlayerSim = _put(s2, 0, KFClasses.KNIGHT, 20)
	# Two blocks high, so the lunge cannot step over it.
	s2.world.set_block(22, GROUND - 1, KFBlocks.WOOD_BLOCK)
	s2.world.set_block(22, GROUND - 2, KFBlocks.WOOD_BLOCK)
	_slash(s2, k2, 30)
	eq(s2.world.get_damage(22, GROUND - 2), 2, "the charged slash damages the wooden block in front")
	var s3: KFSession = _arena()
	var k3: KFPlayerSim = _put(s3, 0, KFClasses.KNIGHT, 20)
	s3.world.set_block(22, GROUND - 1, KFBlocks.STONE_BLOCK)
	s3.world.set_block(22, GROUND - 2, KFBlocks.STONE_BLOCK)
	_slash(s3, k3, 30)
	eq(s3.world.get_damage(22, GROUND - 2), 0, "swords do not hurt stone")


func test_bow_draw_stages_set_damage() -> void:
	eq(KFCombat.bow_stage(0.05), 0, "a tap is the weakest shot")
	eq(KFCombat.bow_stage(0.3), 1, "half draw")
	eq(KFCombat.bow_stage(0.9), 2, "full draw")
	var s: KFSession = _arena()
	var archer: KFPlayerSim = _put(s, 0, KFClasses.ARCHER, 10)
	var enemy: KFPlayerSim = _put(s, 1, KFClasses.KNIGHT, 20)
	var aim: KFIntent = _hold(true)
	aim.aim = KFCombat.ballistic_dir(archer.chest(), enemy.chest(), KFCombat.ARROW_SPEED[2], KFProjectile.ARROW_GRAVITY)
	_run(s, 40, {archer.id: aim})
	_run(s, 40)
	eq(enemy.health, 8, "a fully drawn arrow takes one heart")


func test_quick_shot_auto_aims_at_the_nearest_visible_enemy() -> void:
	var s: KFSession = _arena()
	var archer: KFPlayerSim = _put(s, 0, KFClasses.ARCHER, 15)
	var enemy: KFPlayerSim = _put(s, 1, KFClasses.KNIGHT, 20)
	archer.facing = -1
	_run(s, 2, {archer.id: _hold(true)})
	_run(s, 40)
	eq(enemy.health, 9, "a tap with no aim still finds the enemy")
	eq(archer.facing, 1, "the archer turns toward the shot")


func test_arrows_stick_in_walls_and_fade() -> void:
	var s: KFSession = _arena()
	var archer: KFPlayerSim = _put(s, 0, KFClasses.ARCHER, 15)
	fill(s.world, Rect2i(20, 20, 2, GROUND - 20), KFBlocks.STONE)
	var aim: KFIntent = _hold(true)
	aim.aim = Vector2(1.0, -0.05)
	_run(s, 30, {archer.id: aim})
	_run(s, 20)
	eq(s.projectiles.size(), 1, "one arrow in flight or stuck")
	check(s.projectiles[0].stuck, "the arrow is stuck in the wall")
	_run(s, int(KFProjectile.STUCK_LIFE * 60.0) + 5)
	eq(s.projectiles.size(), 0, "stuck arrows disappear")


func test_bombs_break_blocks_and_hurt_enemies_only() -> void:
	var s: KFSession = _arena()
	var knight: KFPlayerSim = _put(s, 0, KFClasses.KNIGHT, 10)
	var enemy: KFPlayerSim = _put(s, 1, KFClasses.ARCHER, 32)
	var mate: KFPlayerSim = _put(s, 0, KFClasses.ARCHER, 28)
	fill(s.world, Rect2i(24, GROUND, 14, 2), KFBlocks.BEDROCK)
	s.world.set_block(31, GROUND - 1, KFBlocks.STONE_BLOCK)
	s.world.set_block(29, GROUND - 1, KFBlocks.DIRT)
	s.structure.recompute_all()
	var bomb: KFProjectile = s.spawn_projectile(KFProjectile.Kind.BOMB, knight, KFWorldGrid.cell_center(Vector2i(30, GROUND - 1)), Vector2.ZERO, 0)
	KFCombat.explode(s, bomb)
	eq(s.world.get_damage(29, GROUND - 1), 0, "natural ground is untouched")
	eq(s.world.get_block(29, GROUND - 1), KFBlocks.DIRT, "so bombs never dig craters")
	eq(s.world.get_block(31, GROUND - 1), KFBlocks.STONE_BLOCK, "a stone block survives one bomb")
	eq(s.world.get_damage(31, GROUND - 1), KFCombat.BOMB_BLOCK_DAMAGE, "but it is badly cracked")
	check(enemy.health < 6, "the enemy in the blast is hurt")
	eq(mate.health, 6, "teammates are safe")


func test_thrown_bomb_explodes_after_its_fuse() -> void:
	var s: KFSession = _arena()
	var knight: KFPlayerSim = _put(s, 0, KFClasses.KNIGHT, 20)
	var throw: KFIntent = _hold(true)
	throw.select_slot = 1
	_run(s, 1, {knight.id: throw})
	eq(knight.bombs, 0, "the bomb is used")
	eq(s.projectiles.size(), 1, "a bomb is in the air")
	var exploded: bool = false
	for i: int in int(KFProjectile.BOMB_FUSE * 60.0) + 5:
		_run(s, 1)
		for e: Dictionary in s.take_events():
			exploded = exploded or e["type"] == "explosion"
	check(exploded, "the fuse burns out and the bomb explodes")


func test_death_respawn_and_kill_credit() -> void:
	var s: KFSession = _arena()
	var knight: KFPlayerSim = _put(s, 0, KFClasses.KNIGHT, 20)
	var victim: KFPlayerSim = _put(s, 1, KFClasses.ARCHER, 22)
	s.hit_player(victim, 6, knight, Vector2(1, 0), 50.0)
	check(not victim.alive, "no health left means death")
	eq(knight.kills, 1, "the killer gets the credit")
	eq(victim.deaths, 1, "the death is counted")
	_run(s, int(KFSession.SANDBOX_RESPAWN * 60.0) + 2)
	check(victim.alive, "players respawn after the timer")
	eq(victim.health, victim.max_health, "with full health")
	check(victim.invuln > 0.0, "and a moment of protection")


func test_long_falls_hurt_short_ones_do_not() -> void:
	var s: KFSession = _arena()
	var p: KFPlayerSim = _put(s, 0, KFClasses.KNIGHT, 40)
	p.pos.y = (GROUND - 3) * 8
	p.grounded = false
	_run(s, 40)
	eq(p.health, 10, "a three-tile drop is safe")
	p.pos.y = (GROUND - 14) * 8
	p.grounded = false
	_run(s, 90)
	check(p.health < 10, "a fourteen-tile drop hurts")


func test_shield_rush_knocks_and_breaks_enemy_doors() -> void:
	var s: KFSession = _arena()
	var knight: KFPlayerSim = _put(s, 0, KFClasses.KNIGHT, 20)
	var enemy: KFPlayerSim = _put(s, 1, KFClasses.ARCHER, 24)
	var rush: KFIntent = KFIntent.new()
	rush.special_pressed = true
	_run(s, 1, {knight.id: rush})
	_run(s, 20)
	eq(enemy.health, 5, "the rush deals a half heart")
	check(enemy.stun > 0.2, "and stuns")
	check(knight.special_cd > 10.0, "the special goes on cooldown")
	var s2: KFSession = _arena()
	var k2: KFPlayerSim = _put(s2, 0, KFClasses.KNIGHT, 20)
	for y: int in range(GROUND - 3, GROUND):
		s2.world.set_block(23, y, KFBlocks.DOOR_BLUE)
	_run(s2, 1, {k2.id: rush})
	_run(s2, 20)
	eq(s2.world.get_block(23, GROUND - 1), KFBlocks.AIR, "an enemy wooden door is smashed")


func test_rope_arrow_hangs_a_temporary_rope() -> void:
	var s: KFSession = _arena()
	var archer: KFPlayerSim = _put(s, 0, KFClasses.ARCHER, 20)
	fill(s.world, Rect2i(26, 10, 3, GROUND - 10), KFBlocks.STONE)
	var rope: KFIntent = KFIntent.new()
	rope.special_pressed = true
	rope.aim = Vector2(1.0, -0.4)
	_run(s, 1, {archer.id: rope})
	_run(s, 30)
	var count: int = 0
	for y: int in GROUND:
		if s.world.get_block(25, y) == KFBlocks.ROPE:
			count += 1
	check(count >= 4, "a rope hangs from where the arrow struck (%d cells)" % count)
	_run(s, int(KFCombat.ROPE_LIFE * 60.0) + 5)
	var left: int = 0
	for y: int in GROUND:
		if s.world.get_block(25, y) == KFBlocks.ROPE:
			left += 1
	eq(left, 0, "the rope disappears")


func test_scaffold_bridges_a_gap_for_a_while() -> void:
	var s: KFSession = _arena()
	var builder: KFPlayerSim = _put(s, 0, KFClasses.BUILDER, 20)
	fill(s.world, Rect2i(21, GROUND, 6, 4), KFBlocks.AIR)
	var scaffold: KFIntent = KFIntent.new()
	scaffold.special_pressed = true
	_run(s, 1, {builder.id: scaffold})
	for x: int in range(21, 26):
		eq(s.world.get_block(x, GROUND), KFBlocks.SCAFFOLD, "bridge cell %d" % x)
	_run(s, int(KFCombat.SCAFFOLD_LIFE * 60.0) + 5)
	eq(s.world.get_block(23, GROUND), KFBlocks.AIR, "the scaffold is gone after its time")


func test_hammer_repairs_damaged_blocks() -> void:
	var s: KFSession = _arena()
	var builder: KFPlayerSim = _put(s, 0, KFClasses.BUILDER, 20)
	check(s.place_block(builder, Vector2i(22, GROUND - 1), KFBlocks.WOOD_BLOCK), "block placed")
	s.world.add_damage(22, GROUND - 1, 2)
	_run(s, 25, {builder.id: _hold(false, true)})
	eq(s.world.get_damage(22, GROUND - 1), 0, "holding the hammer repairs the nearby block")


func test_team_doors_let_only_their_team_through() -> void:
	var s: KFSession = _arena()
	for y: int in range(GROUND - 3, GROUND):
		s.world.set_block(30, y, KFBlocks.DOOR_RED)
	var red: KFPlayerSim = _put(s, 0, KFClasses.KNIGHT, 27)
	var blue: KFPlayerSim = _put(s, 1, KFClasses.KNIGHT, 33)
	var right: KFIntent = KFIntent.new()
	right.move = Vector2(1, 0)
	var left: KFIntent = KFIntent.new()
	left.move = Vector2(-1, 0)
	_run(s, 50, {red.id: right, blue.id: left})
	check(red.pos.x > 31 * 8, "red walks through the red door")
	check(blue.pos.x > 31 * 8 - 0.5, "blue is stopped by it")


func test_falling_chunks_hurt_whoever_is_below() -> void:
	var s: KFSession = _arena()
	var knight: KFPlayerSim = _put(s, 0, KFClasses.KNIGHT, 20)
	var enemy: KFPlayerSim = _put(s, 1, KFClasses.ARCHER, 33)
	for y: int in range(GROUND - 8, GROUND):
		s.world.set_block(30, y, KFBlocks.WOOD_BLOCK)
	for x: int in range(31, 35):
		s.world.set_block(x, GROUND - 8, KFBlocks.WOOD_BLOCK)
	s.structure.recompute_all()
	s.remove_block(Vector2i(30, GROUND - 1), knight)
	eq(s.chunks.size(), 1, "the beam and pillar fall as one chunk")
	_run(s, 30)
	check(enemy.health < 6, "the falling wood hurts the enemy below")


func test_pickaxe_strikes_an_adjacent_enemy() -> void:
	var s: KFSession = _arena()
	var builder: KFPlayerSim = _put(s, 0, KFClasses.BUILDER, 20)
	var enemy: KFPlayerSim = _put(s, 1, KFClasses.ARCHER, 21)
	_run(s, 20, {builder.id: _hold(true)})
	eq(enemy.health, 5, "the pickaxe hurts an enemy in front")
