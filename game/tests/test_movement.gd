extends KFTestCase
## Player movement against the grid: landing, walls, step-up, jump height,
## one-way platforms and ladders.

const DT: float = 1.0 / 60.0
const GROUND: int = 15


func _player(x: float, y: float) -> KFPlayerSim:
	var p: KFPlayerSim = KFPlayerSim.new()
	p.pos = Vector2(x, y)
	return p


func _run(p: KFPlayerSim, world: KFWorldGrid, ticks: int, move: Vector2, jump: bool = false) -> void:
	for i: int in ticks:
		var it: KFIntent = KFIntent.new()
		it.move = move
		it.jump_pressed = jump and i == 0
		it.jump_held = jump
		p.step_motion(it, DT, world)


func test_falls_and_lands_on_tile_top() -> void:
	var world: KFWorldGrid = flat_world(30, 20, GROUND)
	var p: KFPlayerSim = _player(60.0, 40.0)
	_run(p, world, 120, Vector2.ZERO)
	eq(p.pos.y, float(GROUND * 8), "feet rest exactly on the ground")
	check(p.grounded, "grounded after landing")


func test_three_high_wall_stops_runner() -> void:
	var world: KFWorldGrid = flat_world(30, 20, GROUND)
	fill(world, Rect2i(12, GROUND - 3, 1, 3), KFBlocks.STONE)
	var p: KFPlayerSim = _player(40.0, GROUND * 8.0)
	_run(p, world, 120, Vector2(1, 0))
	check(p.pos.x + KFPlayerSim.SIZE.x * 0.5 <= 96.0 + 0.001, "box stops at the wall face")


func test_steps_up_a_single_block() -> void:
	var world: KFWorldGrid = flat_world(30, 20, GROUND)
	fill(world, Rect2i(12, GROUND - 1, 6, 1), KFBlocks.DIRT)
	var p: KFPlayerSim = _player(40.0, GROUND * 8.0)
	_run(p, world, 90, Vector2(1, 0))
	eq(p.pos.y, float((GROUND - 1) * 8), "walked onto the one-block ledge")
	check(p.pos.x > 100.0, "kept running on the ledge")


func test_does_not_step_two_blocks() -> void:
	var world: KFWorldGrid = flat_world(30, 20, GROUND)
	fill(world, Rect2i(12, GROUND - 2, 6, 2), KFBlocks.DIRT)
	var p: KFPlayerSim = _player(40.0, GROUND * 8.0)
	_run(p, world, 90, Vector2(1, 0))
	eq(p.pos.y, float(GROUND * 8), "a two-block wall needs a jump")


## Plain jumps only (presses while grounded); the wall hop is tested below.
func test_jump_clears_two_blocks_not_three() -> void:
	for height: int in [2, 3]:
		var world: KFWorldGrid = flat_world(30, 20, GROUND)
		fill(world, Rect2i(12, GROUND - height, 1, height), KFBlocks.STONE)
		var p: KFPlayerSim = _player(80.0, GROUND * 8.0)
		var crossed: bool = false
		for i: int in 120:
			var it: KFIntent = KFIntent.new()
			it.move = Vector2(1, 0)
			it.jump_pressed = i % 20 == 0 and p.grounded
			it.jump_held = true
			p.step_motion(it, DT, world)
			crossed = crossed or p.pos.x > 104.0
		eq(crossed, height == 2, "jumping over a %d-high wall" % height)


func test_jump_apex_is_about_two_and_a_half_blocks() -> void:
	var world: KFWorldGrid = flat_world(30, 30, 25)
	var p: KFPlayerSim = _player(60.0, 200.0)
	var top: float = p.pos.y
	for i: int in 60:
		var it: KFIntent = KFIntent.new()
		it.jump_pressed = i == 0
		it.jump_held = true
		p.step_motion(it, DT, world)
		top = minf(top, p.pos.y)
	var height: float = 200.0 - top
	check(height > 17.0 and height < 24.0, "full jump height %.1f px is between 2 and 3 blocks" % height)


func test_platform_is_one_way_and_droppable() -> void:
	var world: KFWorldGrid = flat_world(30, 20, GROUND)
	fill(world, Rect2i(5, GROUND - 2, 6, 1), KFBlocks.PLATFORM)
	var p: KFPlayerSim = _player(60.0, GROUND * 8.0)
	_run(p, world, 70, Vector2.ZERO, true)
	eq(p.pos.y, float((GROUND - 2) * 8), "jumped up through the platform and stands on it")
	_run(p, world, 40, Vector2(0, 1))
	eq(p.pos.y, float(GROUND * 8), "holding down drops through to the ground")


func test_climbs_ladder_and_stands_on_top() -> void:
	var world: KFWorldGrid = flat_world(30, 20, GROUND)
	fill(world, Rect2i(7, GROUND - 6, 1, 6), KFBlocks.LADDER)
	var p: KFPlayerSim = _player(60.0, GROUND * 8.0)
	_run(p, world, 150, Vector2(0, -1))
	eq(p.pos.y, float((GROUND - 6) * 8), "climbed to the ladder top and stands on it")
	_run(p, world, 150, Vector2(0, 1))
	eq(p.pos.y, float(GROUND * 8), "climbed back down to the ground")


func test_wall_hop_climbs_three_tiles_but_not_four() -> void:
	for height: int in [3, 4]:
		var w: KFWorldGrid = flat_world(40, 30, 20)
		fill(w, Rect2i(12, 20 - height, 20, height), KFBlocks.STONE)
		var p: KFPlayerSim = KFPlayerSim.new()
		p.pos = Vector2(11 * 8 + 4, 160)
		p.grounded = true
		var it: KFIntent = KFIntent.new()
		it.move = Vector2(1, 0)
		for i: int in 120:
			it.jump_held = true
			# Press jump on the ground, then again near the top of the jump.
			it.jump_pressed = i == 2 or (i > 2 and p.vel.y > -50.0 and not p.grounded and i < 60)
			p.step_motion(it, 1.0 / 60.0, w)
		var on_top: bool = p.pos.x > 12 * 8 and p.pos.y <= (20 - height) * 8 + 0.1
		eq(on_top, height == 3, "a %d-high wall %s" % [height, "is climbed" if height == 3 else "stops the climb"])
