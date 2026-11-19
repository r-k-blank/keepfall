extends KFTestCase
## Building, digging, trees and collapses through the session rules.

const DT: float = 1.0 / 60.0


func _session() -> KFSession:
	var s: KFSession = KFSession.new()
	s.setup("RULES-TEST")
	return s


func _ground(s: KFSession) -> int:
	return floori(s.spawn.y / KFBlocks.TILE)


func _tick(s: KFSession, ticks: int, intent: KFIntent = null) -> void:
	for i: int in ticks:
		var list: Array[KFIntent] = [intent if intent != null else KFIntent.new()]
		s.step(DT, list)


func test_place_validation_reasons() -> void:
	var s: KFSession = _session()
	var p: KFPlayerSim = s.players[0]
	var g: int = _ground(s)
	var wood_before: int = p.inventory["wood"]
	eq(s.can_place(p, Vector2i(41, g - 1), KFBlocks.WOOD_BLOCK), KFSession.Place.OK, "block beside the feet")
	check(s.place_block(p, Vector2i(41, g - 1), KFBlocks.WOOD_BLOCK), "placement succeeds")
	eq(p.inventory["wood"], wood_before - 2, "cost is paid exactly once")
	eq(s.can_place(p, Vector2i(41, g - 1), KFBlocks.WOOD_BLOCK), KFSession.Place.OCCUPIED, "occupied cell")
	eq(s.can_place(p, Vector2i(40, g - 1), KFBlocks.WOOD_BLOCK), KFSession.Place.BODY, "cannot build inside the player")
	eq(s.can_place(p, Vector2i(40, g - 1), KFBlocks.LADDER), KFSession.Place.OK, "ladders may overlap the player")
	# Trees are kept at least 4 columns from the spawn column (40), so x = 40 is open sky.
	eq(s.can_place(p, Vector2i(40, g - 5), KFBlocks.WOOD_BLOCK), KFSession.Place.NO_SUPPORT, "floating block")
	eq(s.can_place(p, Vector2i(48, g - 1), KFBlocks.WOOD_BLOCK), KFSession.Place.OUT_OF_REACH, "too far")
	p.inventory["wood"] = 1
	eq(s.can_place(p, Vector2i(39, g - 1), KFBlocks.WOOD_BLOCK), KFSession.Place.NO_RESOURCES, "not enough wood")


func test_dig_validation_and_refund() -> void:
	var s: KFSession = _session()
	var p: KFPlayerSim = s.players[0]
	var g: int = _ground(s)
	eq(s.can_dig(p, Vector2i(41, g)), KFSession.Dig.OK, "exposed ground in front")
	eq(s.can_dig(p, Vector2i(40, g + 2)), KFSession.Dig.NOT_EXPOSED, "buried block")
	eq(s.can_dig(p, Vector2i(40, s.world.height - 1)), KFSession.Dig.UNBREAKABLE, "bedrock")
	eq(s.can_dig(p, Vector2i(41, g - 3)), KFSession.Dig.EMPTY, "air")
	s.place_block(p, Vector2i(41, g - 1), KFBlocks.WOOD_BLOCK)
	var wood: int = p.inventory["wood"]
	p.selected = 0
	var it: KFIntent = KFIntent.new()
	it.use_held = true
	it.has_target = true
	it.target_cell = Vector2i(41, g - 1)
	_tick(s, 60, it)
	eq(s.world.get_block(41, g - 1), KFBlocks.AIR, "held pickaxe breaks the block")
	eq(p.inventory["wood"], wood + 2, "placed wood is refunded once")


func test_drag_line_places_each_cell_once() -> void:
	var s: KFSession = _session()
	var p: KFPlayerSim = s.players[0]
	var g: int = _ground(s)
	p.selected = 1
	var wood: int = p.inventory["wood"]
	var it: KFIntent = KFIntent.new()
	# Columns 37..39 are within the tree-free zone around the spawn.
	it.line_cells = [Vector2i(37, g - 1), Vector2i(38, g - 1), Vector2i(37, g - 1), Vector2i(39, g - 1)]
	_tick(s, 1, it)
	_tick(s, 20)
	for x: int in [37, 38, 39]:
		eq(s.world.get_block(x, g - 1), KFBlocks.WOOD_BLOCK, "line cell %d placed" % x)
	eq(p.inventory["wood"], wood - 6, "three blocks paid once each")


func test_smart_cursor_targets() -> void:
	var s: KFSession = _session()
	var p: KFPlayerSim = s.players[0]
	var g: int = _ground(s)
	eq(s.smart_dig_target(p, Vector2(0, 1)), Vector2i(40, g), "aiming down digs the block under the feet")
	s.place_block(p, Vector2i(41, g - 2), KFBlocks.LADDER)
	s.world.set_block(41, g - 2, KFBlocks.AIR)
	s.world.set_block(41, g - 1, KFBlocks.DIRT)
	eq(s.smart_dig_target(p, Vector2.ZERO), Vector2i(41, g - 1), "facing right digs the block in front")
	s.world.set_block(41, g - 1, KFBlocks.AIR)
	eq(s.smart_place_target(p, KFBlocks.WOOD_BLOCK, Vector2.ZERO), Vector2i(41, g - 1), "default placement builds a wall in front")
	s.world.set_block(41, g, KFBlocks.AIR)
	eq(s.smart_place_target(p, KFBlocks.WOOD_BLOCK, Vector2(0, 1)), Vector2i(41, g), "aiming down bridges the gap in front")


func test_held_action_digs_down_through_the_ground() -> void:
	var s: KFSession = _session()
	var p: KFPlayerSim = s.players[0]
	var g: int = _ground(s)
	var it: KFIntent = KFIntent.new()
	it.use_held = true
	it.aim = Vector2(0, 1)
	_tick(s, 180, it)
	check(p.pos.y > g * KFBlocks.TILE + 16.0, "player dug at least two blocks down (feet at %.0f)" % p.pos.y)


func test_felling_a_tree_removes_the_trunk_above() -> void:
	var s: KFSession = _session()
	var p: KFPlayerSim = s.players[0]
	var base: Vector2i = Vector2i(-1, -1)
	for x: int in s.world.width:
		var y: int = s.world.surface[x] - 1
		if s.world.get_block(x, y) == KFBlocks.TRUNK:
			base = Vector2i(x, y)
			break
	check(base.x >= 0, "the test map has trees")
	if base.x < 0:
		return
	var trunk: int = 0
	var y2: int = base.y
	while s.world.get_block(base.x, y2) == KFBlocks.TRUNK:
		trunk += 1
		y2 -= 1
	var wood: int = p.inventory["wood"]
	s.remove_block(base, p)
	for y: int in range(base.y - 8, base.y + 1):
		check(s.world.get_block(base.x, y) != KFBlocks.TRUNK, "trunk cell %d removed" % y)
	eq(p.inventory["wood"], wood + trunk * 3, "wood for every trunk block")


func test_demo_pillar_collapses_and_shatters() -> void:
	var s: KFSession = _session()
	var g: int = _ground(s)
	s.remove_block(Vector2i(52, g - 1))
	eq(s.chunks.size(), 0, "the other pillar column still holds the tower")
	s.remove_block(Vector2i(53, g - 1))
	eq(s.chunks.size(), 1, "tower, bridge and platforms fall as one chunk")
	if s.chunks.size() == 1:
		eq(s.chunks[0].cells.size(), 19, "chunk holds every unsupported block")
	eq(s.world.get_block(51, g - 3), KFBlocks.LADDER, "the ladder stands on its own")
	s.take_events()
	_tick(s, 120)
	eq(s.chunks.size(), 0, "chunk shattered on the ground")
	var shattered: bool = false
	for e: Dictionary in s.take_events():
		shattered = shattered or e["type"] == "chunk_shattered"
	check(shattered, "a shatter event was emitted")
	eq(s.world.get_block(52, g - 3), KFBlocks.AIR, "old tower cells are empty")
