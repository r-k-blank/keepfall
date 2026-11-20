extends KFTestCase
## LAN protocol: every message survives a round trip and a replica built from
## the host's messages matches the host's state.

const DT: float = 1.0 / 60.0


func _host_match() -> KFMatch:
	var m: KFMatch = KFMatch.new()
	m.setup({"seed": "NET-TEST", "team_size": 3, "human_class": -1, "build_time": 2.0, "war_time": 120.0})
	return m


func _replica(m: KFMatch) -> KFSession:
	var info: Dictionary = KFNetCodec.decode_welcome(KFNetCodec.encode_welcome(m.session, 1, {"build_time": 2.0, "war_time": 120.0}))
	eq(int(info["id"]), 1, "the player id arrives")
	return info["session"]


func test_intents_round_trip() -> void:
	var it: KFIntent = KFIntent.new()
	it.move = Vector2(-1.0, 0.5)
	it.aim = Vector2(0.6, -0.8)
	it.jump_pressed = true
	it.use_held = true
	it.special_pressed = true
	it.has_target = true
	it.target_cell = Vector2i(120, 33)
	it.select_slot = 4
	it.choose_class = KFClasses.ARCHER
	it.line_cells = [Vector2i(1, 2), Vector2i(2, 2)]
	var seqs: Array[int] = [77]
	var list: Array[KFIntent] = [it]
	var back: Array[Dictionary] = KFNetCodec.decode_intents(KFNetCodec.encode_intents(list, seqs))
	eq(back.size(), 1, "one intent")
	var got: KFIntent = back[0]["intent"]
	eq(int(back[0]["seq"]), 77, "sequence number")
	eq(got.move, Vector2(-1.0, 0.5), "move")
	check(got.aim.distance_to(Vector2(0.6, -0.8)) < 0.02, "aim")
	check(got.jump_pressed and got.use_held and got.special_pressed and got.has_target, "flags")
	check(not got.secondary_held and not got.respawn_request, "unset flags stay unset")
	eq(got.target_cell, Vector2i(120, 33), "target cell")
	eq(got.select_slot, 4, "slot")
	eq(got.choose_class, KFClasses.ARCHER, "class choice")
	eq(got.line_cells.size(), 2, "line cells")


func test_welcome_rebuilds_the_same_world_and_roster() -> void:
	var m: KFMatch = _host_match()
	m.session.world.set_block(40, 20, KFBlocks.STONE_BLOCK)
	var replica: KFSession = _replica(m)
	eq(replica.world.checksum(), m.session.world.checksum(), "identical cells")
	eq(replica.players.size(), m.session.players.size(), "same roster")
	for i: int in replica.players.size():
		eq(replica.players[i].team, m.session.players[i].team, "team of %d" % i)
		eq(replica.players[i].cls, m.session.players[i].cls, "class of %d" % i)
		eq(replica.players[i].name, m.session.players[i].name, "name of %d" % i)


func test_snapshots_carry_players_projectiles_and_flags() -> void:
	var m: KFMatch = _host_match()
	var replica: KFSession = _replica(m)
	for i: int in 60 * 30:
		m.step(DT)
	m.session.mode.score[1] = 2
	var info: Dictionary = KFNetCodec.apply_snapshot(replica, KFNetCodec.encode_snapshot(m.session, 1234))
	eq(int(info["last_seq"]), 1234, "acknowledged input")
	for i: int in m.session.players.size():
		var a: KFPlayerSim = m.session.players[i]
		var b: KFPlayerSim = replica.players[i]
		check(a.pos.distance_to(b.pos) < 0.01, "position of %d" % i)
		eq(b.alive, a.alive, "alive %d" % i)
		eq(b.health, a.health, "health %d" % i)
		eq(b.facing, a.facing, "facing %d" % i)
		eq(b.kills, a.kills, "kills %d" % i)
	eq(replica.projectiles.size(), m.session.projectiles.size(), "projectiles")
	eq(replica.mode.phase, m.session.mode.phase, "phase")
	eq(replica.mode.score[1], 2, "score")
	check(absf(replica.mode.time_left - m.session.mode.time_left) < 0.01, "clock")


func test_deltas_change_blocks_and_replay_events() -> void:
	var m: KFMatch = _host_match()
	var replica: KFSession = _replica(m)
	var host: KFSession = m.session
	host.world.take_dirty()
	host.world.set_block(50, 20, KFBlocks.WOOD_BLOCK)
	host.world.add_damage(50, 20, 2)
	var ground: int = host.world.surface[70]
	for y: int in range(ground - 7, ground):
		host.world.set_block(70, y, KFBlocks.WOOD_BLOCK)
	host.structure.recompute_all()
	host.remove_block(Vector2i(70, ground - 1), null)
	var changes: Array[Vector4i] = []
	for cell: Vector2i in host.world._dirty:
		changes.append(Vector4i(cell.x, cell.y, host.world.get_block(cell.x, cell.y), host.world.get_damage(cell.x, cell.y)))
	var events: Array[Dictionary] = host.take_events()
	var chunks: Dictionary = {}
	var replayed: Array[Dictionary] = KFNetCodec.apply_delta(replica, KFNetCodec.encode_delta(changes, events), chunks)
	eq(replica.world.get_block(50, 20), KFBlocks.WOOD_BLOCK, "placed block arrives")
	eq(replica.world.get_damage(50, 20), 2, "with its cracks")
	eq(replica.world.get_block(70, ground - 4), KFBlocks.AIR, "the falling pillar left the grid")
	var types: Array[String] = []
	for e: Dictionary in replayed:
		types.append(String(e["type"]))
	check(types.has("broken"), "break event replayed")
	check(types.has("chunk_spawned"), "chunk event replayed")
	eq(replica.chunks.size(), 1, "the replica has the falling chunk")
	eq(replica.chunks[0].cells.size(), host.chunks[0].cells.size(), "with the same blocks")
