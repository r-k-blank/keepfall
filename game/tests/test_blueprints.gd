extends KFTestCase
## Blueprints: costs, mirroring and raising block by block.

const DT: float = 1.0 / 60.0
const GROUND: int = 30


func _builder_session() -> KFSession:
	var s: KFSession = KFSession.new()
	s.setup_world(flat_world(80, 40, GROUND), Vector2(20 * 8 + 4, GROUND * 8))
	var p: KFPlayerSim = s.add_player(0, KFClasses.BUILDER, "B", false)
	p.spawn_as(KFClasses.BUILDER, s.spawn)
	return s


func _tick(s: KFSession, ticks: int) -> void:
	for i: int in ticks:
		var list: Array[KFIntent] = []
		s.step(DT, list)


func test_blueprints_cost_exactly_their_blocks() -> void:
	for index: int in KFBlueprints.COUNT:
		var total: Dictionary = {}
		for e: Vector3i in KFBlueprints.cells(index, Vector2i.ZERO, 0, false):
			for key: String in KFBlocks.cost(e.z):
				total[key] = int(total.get(key, 0)) + int(KFBlocks.cost(e.z)[key])
		eq(KFBlueprints.cost(index, 0), total, "%s cost" % KFBlueprints.NAMES[index])


func test_cells_are_ordered_bottom_up_and_mirror() -> void:
	for index: int in KFBlueprints.COUNT:
		var origin: Vector2i = Vector2i(10, 20)
		var dims: Vector2i = KFBlueprints.size(index)
		var cells: Array[Vector3i] = KFBlueprints.cells(index, origin, 0, false)
		for i: int in range(1, cells.size()):
			check(cells[i].y <= cells[i - 1].y, "bottom rows come first")
		var plain: Dictionary = {}
		for e: Vector3i in cells:
			plain[Vector2i(e.x, e.y)] = e.z
		var mirrored: Dictionary = {}
		for e: Vector3i in KFBlueprints.cells(index, origin, 0, true):
			mirrored[Vector2i(origin.x + dims.x - 1 - (e.x - origin.x), e.y)] = e.z
		eq(mirrored, plain, "%s mirrors exactly" % KFBlueprints.NAMES[index])
	for e: Vector3i in KFBlueprints.cells(1, Vector2i.ZERO, 1, false):
		check(e.z != KFBlocks.DOOR_RED, "a blue gate gets blue doors")


func test_blueprint_rises_block_by_block_and_stands() -> void:
	var s: KFSession = _builder_session()
	var p: KFPlayerSim = s.players[0]
	var origin: Vector2i = Vector2i(21, GROUND - 1)
	var wood_before: int = p.inventory["wood"]
	check(s.start_blueprint(p, 0, origin), "the tower starts")
	var total: int = KFBlueprints.cells(0, origin, 0, false).size()
	_tick(s, 2)
	check(p.blueprint_job.size() >= total - 2, "blocks appear one at a time")
	_tick(s, int(total * KFSession.BLUEPRINT_INTERVAL * 60.0) + 30)
	eq(p.blueprint_job.size(), 0, "the job finishes")
	for e: Vector3i in KFBlueprints.cells(0, origin, 0, false):
		eq(s.world.get_block(e.x, e.y), e.z, "cell %s built" % str(Vector2i(e.x, e.y)))
	eq(s.chunks.size(), 0, "nothing collapsed")
	eq(wood_before - int(p.inventory["wood"]), int(KFBlueprints.cost(0, 0)["wood"]), "paid exactly the cost")


func test_blueprint_needs_free_ground() -> void:
	var s: KFSession = _builder_session()
	var p: KFPlayerSim = s.players[0]
	s.world.set_block(22, GROUND - 3, KFBlocks.STONE)
	check(not s.start_blueprint(p, 0, Vector2i(21, GROUND - 1)), "an occupied cell blocks the blueprint")
	check(not s.start_blueprint(p, 2, Vector2i(30, GROUND - 6)), "floating blueprints are refused")
	eq(s.blueprint_origin(2, Vector2i(30, GROUND - 6)), Vector2i(29, GROUND - 1), "the ghost drops onto the ground")


func test_gate_door_lets_the_own_team_through() -> void:
	var s: KFSession = _builder_session()
	var p: KFPlayerSim = s.players[0]
	var origin: Vector2i = Vector2i(21, GROUND - 1)
	check(s.start_blueprint(p, 1, origin), "the gate starts")
	_tick(s, 200)
	eq(p.blueprint_job.size(), 0, "the gate is built")
	var runner: KFPlayerSim = s.add_player(0, KFClasses.KNIGHT, "R", false)
	runner.spawn_as(KFClasses.KNIGHT, Vector2(18 * 8 + 4, GROUND * 8))
	var right: KFIntent = KFIntent.new()
	right.move = Vector2(1, 0)
	var list: Array[KFIntent] = [KFIntent.new(), right]
	for i: int in 60:
		s.step(DT, list)
	check(runner.pos.x > 24 * 8, "a teammate walks through the gate")
