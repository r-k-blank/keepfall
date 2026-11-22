class_name KFNetCodec
extends RefCounted
## Binary messages between a LAN host and its clients. Pure functions, so the
## round trips are unit-tested without sockets.
##
## Host -> client: WELCOME (reliable: your id, map seed, roster, compressed
## world), SNAPSHOT (unreliable, 30 Hz: players, projectiles, mode state, the
## last input the host applied for you), DELTA (reliable: block changes and
## presentation events). Client -> host: HELLO, INTENTS (unreliable, the last
## three intents each time so a lost packet never loses a jump).

enum Msg { HELLO = 1, WELCOME, INTENTS, SNAPSHOT, DELTA }

const PROTOCOL: int = 2
const PORT: int = 24750
const DISCOVERY_PORT: int = 24751
const DISCOVERY_TAG: String = "KEEPFALL-LAN"

const STASH_KEYS: PackedStringArray = ["wood", "stone", "gold", "coal", "iron"]

const F_JUMP_PRESSED: int = 1
const F_JUMP_HELD: int = 2
const F_USE: int = 4
const F_SECONDARY: int = 8
const F_SPECIAL: int = 16
const F_TARGET: int = 32
const F_BLUEPRINT: int = 64
const F_RESPAWN: int = 128
const F_INTERACT: int = 256

## Events that are replayed on clients for effects and the HUD.
const EVENT_TYPES: PackedStringArray = ["dig_hit", "broken", "placed", "hurt", "blocked", "killed", "respawned",
	"attack", "projectile", "arrow_stuck", "explosion", "rush", "rope", "scaffold", "flag_taken", "flag_dropped",
	"flag_returned", "flag_captured", "phase", "match_end", "chunk_spawned", "chunk_shattered",
	"tree_felled", "tree_landed", "keg_lit", "machine_built", "machine_fired", "machine_hit", "machine_broken", "crewed", "gathered"]


static func _buf(msg: int) -> StreamPeerBuffer:
	var b: StreamPeerBuffer = StreamPeerBuffer.new()
	b.big_endian = false
	b.put_u8(msg)
	return b


static func reader(bytes: PackedByteArray) -> StreamPeerBuffer:
	var b: StreamPeerBuffer = StreamPeerBuffer.new()
	b.big_endian = false
	b.data_array = bytes
	return b


static func msg_type(bytes: PackedByteArray) -> int:
	return bytes[0] if bytes.size() > 0 else 0


# ------------------------------------------------------------------ hello / welcome
static func encode_hello(player_name: String) -> PackedByteArray:
	var b: StreamPeerBuffer = _buf(Msg.HELLO)
	b.put_u16(PROTOCOL)
	b.put_utf8_string(player_name.substr(0, 12))
	return b.data_array


static func decode_hello(bytes: PackedByteArray) -> Dictionary:
	var b: StreamPeerBuffer = reader(bytes)
	b.get_u8()
	return {"protocol": b.get_u16(), "name": b.get_utf8_string()}


static func encode_welcome(s: KFSession, your_id: int, settings: Dictionary) -> PackedByteArray:
	var b: StreamPeerBuffer = _buf(Msg.WELCOME)
	b.put_u16(PROTOCOL)
	b.put_u8(your_id)
	b.put_utf8_string(s.seed_text)
	b.put_float(float(settings.get("build_time", KFConquest.BUILD_TIME)))
	b.put_float(float(settings.get("war_time", KFConquest.WAR_TIME)))
	b.put_u8(s.players.size())
	for p: KFPlayerSim in s.players:
		b.put_u8(p.team)
		b.put_u8(p.cls)
		b.put_u8(1 if p.is_bot else 0)
		b.put_utf8_string(p.name)
	var w: KFWorldGrid = s.world
	b.put_u16(w.width)
	b.put_u16(w.height)
	var raw: PackedByteArray = PackedByteArray()
	raw.append_array(w.cells)
	raw.append_array(w.walls)
	raw.append_array(w.damage)
	var packed: PackedByteArray = raw.compress(FileAccess.COMPRESSION_ZSTD)
	b.put_u32(raw.size())
	b.put_u32(packed.size())
	b.put_data(packed)
	return b.data_array


## Decodes a WELCOME into a ready-to-render replica session.
static func decode_welcome(bytes: PackedByteArray) -> Dictionary:
	var b: StreamPeerBuffer = reader(bytes)
	b.get_u8()
	var protocol: int = b.get_u16()
	var your_id: int = b.get_u8()
	var seed_text: String = b.get_utf8_string()
	var build_time: float = b.get_float()
	var war_time: float = b.get_float()
	var roster: Array[Dictionary] = []
	for i: int in b.get_u8():
		roster.append({"team": b.get_u8(), "cls": b.get_u8(), "bot": b.get_u8() == 1, "name": b.get_utf8_string()})
	var width: int = b.get_u16()
	var height: int = b.get_u16()
	var raw_size: int = b.get_u32()
	var packed_size: int = b.get_u32()
	var packed: PackedByteArray = b.get_data(packed_size)[1]
	var raw: PackedByteArray = packed.decompress(raw_size, FileAccess.COMPRESSION_ZSTD)
	# The map is rebuilt from the seed (identical by construction), then the
	# live cells overwrite it, so surface data and stands come for free.
	var s: KFSession = KFSession.new()
	s.setup_conquest(seed_text, {"build_time": build_time, "war_time": war_time})
	var n: int = width * height
	if s.world.width == width and s.world.height == height and raw.size() == n * 3:
		s.world.cells = raw.slice(0, n)
		s.world.walls = raw.slice(n, n * 2)
		s.world.damage = raw.slice(n * 2, n * 3)
		s.structure.recompute_all()
		s.world.take_dirty()
	for entry: Dictionary in roster:
		var p: KFPlayerSim = s.add_player(int(entry["team"]), int(entry["cls"]), String(entry["name"]), bool(entry["bot"]))
		p.spawn_as(int(entry["cls"]), s.respawn_point(p))
	return {"protocol": protocol, "id": your_id, "session": s}


# ------------------------------------------------------------------ intents
static func encode_intents(intents: Array[KFIntent], seqs: Array[int]) -> PackedByteArray:
	var b: StreamPeerBuffer = _buf(Msg.INTENTS)
	b.put_u8(intents.size())
	for i: int in intents.size():
		b.put_u32(seqs[i])
		_put_intent(b, intents[i])
	return b.data_array


static func decode_intents(bytes: PackedByteArray) -> Array[Dictionary]:
	var b: StreamPeerBuffer = reader(bytes)
	b.get_u8()
	var out: Array[Dictionary] = []
	for i: int in b.get_u8():
		var seq: int = b.get_u32()
		out.append({"seq": seq, "intent": _get_intent(b)})
	return out


static func _put_intent(b: StreamPeerBuffer, it: KFIntent) -> void:
	var flags: int = 0
	if it.jump_pressed: flags |= F_JUMP_PRESSED
	if it.jump_held: flags |= F_JUMP_HELD
	if it.use_held: flags |= F_USE
	if it.secondary_held: flags |= F_SECONDARY
	if it.special_pressed: flags |= F_SPECIAL
	if it.has_target: flags |= F_TARGET
	if it.place_blueprint: flags |= F_BLUEPRINT
	if it.respawn_request: flags |= F_RESPAWN
	if it.interact: flags |= F_INTERACT
	b.put_u16(flags)
	b.put_8(clampi(roundi(it.move.x * 100.0), -100, 100))
	b.put_8(clampi(roundi(it.move.y * 100.0), -100, 100))
	b.put_8(clampi(roundi(it.aim.x * 100.0), -100, 100))
	b.put_8(clampi(roundi(it.aim.y * 100.0), -100, 100))
	b.put_16(it.target_cell.x)
	b.put_16(it.target_cell.y)
	b.put_16(it.blueprint_cell.x)
	b.put_16(it.blueprint_cell.y)
	b.put_8(it.select_slot)
	b.put_8(it.choose_class)
	b.put_u8(mini(it.line_cells.size(), 40))
	for i: int in mini(it.line_cells.size(), 40):
		b.put_16(it.line_cells[i].x)
		b.put_16(it.line_cells[i].y)


static func _get_intent(b: StreamPeerBuffer) -> KFIntent:
	var it: KFIntent = KFIntent.new()
	var flags: int = b.get_u16()
	it.jump_pressed = flags & F_JUMP_PRESSED != 0
	it.jump_held = flags & F_JUMP_HELD != 0
	it.use_held = flags & F_USE != 0
	it.secondary_held = flags & F_SECONDARY != 0
	it.special_pressed = flags & F_SPECIAL != 0
	it.has_target = flags & F_TARGET != 0
	it.place_blueprint = flags & F_BLUEPRINT != 0
	it.respawn_request = flags & F_RESPAWN != 0
	it.interact = flags & F_INTERACT != 0
	it.move = Vector2(b.get_8(), b.get_8()) / 100.0
	it.aim = Vector2(b.get_8(), b.get_8()) / 100.0
	it.target_cell = Vector2i(b.get_16(), b.get_16())
	it.blueprint_cell = Vector2i(b.get_16(), b.get_16())
	it.select_slot = b.get_8()
	it.choose_class = b.get_8()
	for i: int in b.get_u8():
		it.line_cells.append(Vector2i(b.get_16(), b.get_16()))
	return it


# ------------------------------------------------------------------ snapshots
static func encode_snapshot(s: KFSession, last_seq: int) -> PackedByteArray:
	var b: StreamPeerBuffer = _buf(Msg.SNAPSHOT)
	b.put_u32(s.tick)
	b.put_u32(last_seq)
	b.put_u8(s.players.size())
	for p: KFPlayerSim in s.players:
		_put_player(b, p)
	b.put_u8(mini(s.projectiles.size(), 255))
	for i: int in mini(s.projectiles.size(), 255):
		var proj: KFProjectile = s.projectiles[i]
		b.put_u32(proj.id)
		b.put_u8(proj.kind | (128 if proj.stuck else 0))
		b.put_u8(proj.team)
		b.put_float(proj.pos.x)
		b.put_float(proj.pos.y)
		b.put_half(proj.angle)
		b.put_half(proj.fuse)
	b.put_u8(mini(s.machines.size(), 255))
	for i: int in mini(s.machines.size(), 255):
		_put_machine(b, s.machines[i])
	for team: int in 2:
		for key: String in STASH_KEYS:
			b.put_u16(clampi(int(s.team_stash[team].get(key, 0)), 0, 65535))
	var m: KFConquest = s.mode
	b.put_u8(m.phase)
	b.put_float(m.time_left)
	b.put_8(m.winner)
	for t: int in 2:
		b.put_u8(m.score[t])
		b.put_u8(m.flag_state[t])
		b.put_8(m.flag_carrier[t])
		b.put_float(m.flag_pos[t].x)
		b.put_float(m.flag_pos[t].y)
		b.put_half(m.flag_timer[t])
	return b.data_array


## Applies a snapshot to a replica session. Returns {"tick", "last_seq"}.
static func apply_snapshot(s: KFSession, bytes: PackedByteArray) -> Dictionary:
	var b: StreamPeerBuffer = reader(bytes)
	b.get_u8()
	var tick: int = b.get_u32()
	var last_seq: int = b.get_u32()
	var count: int = b.get_u8()
	for i: int in count:
		_get_player(b, s.players[i] if i < s.players.size() else KFPlayerSim.new())
	var alive: Dictionary = {}
	var existing: Dictionary = {}
	for proj: KFProjectile in s.projectiles:
		existing[proj.id] = proj
	var list: Array[KFProjectile] = []
	for i: int in b.get_u8():
		var id: int = b.get_u32()
		var proj: KFProjectile = existing.get(id, null)
		if proj == null:
			proj = KFProjectile.new()
			proj.id = id
		var kind_bits: int = b.get_u8()
		proj.kind = kind_bits & 127
		proj.stuck = kind_bits & 128 != 0
		proj.team = b.get_u8()
		proj.pos = Vector2(b.get_float(), b.get_float())
		proj.angle = b.get_half()
		proj.fuse = b.get_half()
		alive[id] = true
		list.append(proj)
	s.projectiles = list
	var engines: Array[KFMachine] = []
	for i: int in b.get_u8():
		engines.append(_get_machine(b, s))
	s.machines = engines
	for team: int in 2:
		for key: String in STASH_KEYS:
			s.team_stash[team][key] = b.get_u16()
	var m: KFConquest = s.mode
	m.phase = b.get_u8()
	m.time_left = b.get_float()
	m.winner = b.get_8()
	for t: int in 2:
		m.score[t] = b.get_u8()
		m.flag_state[t] = b.get_u8()
		m.flag_carrier[t] = b.get_8()
		m.flag_pos[t] = Vector2(b.get_float(), b.get_float())
		m.flag_timer[t] = b.get_half()
	s.tick = tick
	return {"tick": tick, "last_seq": last_seq}


static func _put_machine(b: StreamPeerBuffer, m: KFMachine) -> void:
	b.put_u16(m.id)
	b.put_u8(m.kind | (m.team << 4))
	b.put_float(m.pos.x)
	b.put_float(m.pos.y)
	b.put_8(m.facing)
	b.put_8(clampi(m.hp, -1, 127))
	b.put_8(m.crew)
	b.put_half(m.charge)
	b.put_half(m.reload)
	b.put_half(m.swing)
	b.put_half(m.hit_flash)
	b.put_half(m.roll)
	b.put_8(roundi(m.aim.x * 100.0))
	b.put_8(roundi(m.aim.y * 100.0))


static func _get_machine(b: StreamPeerBuffer, s: KFSession) -> KFMachine:
	var id: int = b.get_u16()
	var m: KFMachine = s.machine_by_id(id)
	if m == null:
		m = KFMachine.new()
		m.id = id
	var info: int = b.get_u8()
	m.kind = info & 15
	m.team = info >> 4
	m.prev_pos = m.pos
	m.pos = Vector2(b.get_float(), b.get_float())
	if m.prev_pos == Vector2.ZERO:
		m.prev_pos = m.pos
	m.facing = b.get_8()
	m.hp = b.get_8()
	m.crew = b.get_8()
	m.charge = b.get_half()
	m.reload = b.get_half()
	m.swing = b.get_half()
	m.hit_flash = b.get_half()
	m.roll = b.get_half()
	m.aim = Vector2(b.get_8(), b.get_8()) / 100.0
	return m


static func _put_player(b: StreamPeerBuffer, p: KFPlayerSim) -> void:
	var bits: int = 0
	if p.alive: bits |= 1
	if p.grounded: bits |= 2
	if p.climbing: bits |= 4
	if p.charging: bits |= 8
	if p.shielding: bits |= 16
	if p.aim_manual: bits |= 32
	if p.aim_active: bits |= 64
	if p.aim_valid: bits |= 128
	b.put_u8(bits)
	b.put_u8(p.cls | (p.team << 4) | (128 if p.is_bot else 0))
	b.put_float(p.pos.x)
	b.put_float(p.pos.y)
	b.put_half(p.vel.x)
	b.put_half(p.vel.y)
	b.put_8(p.facing)
	b.put_8(p.health)
	b.put_u8(p.attack)
	b.put_half(p.attack_t)
	b.put_half(p.charge)
	b.put_8(p.carrying)
	b.put_u16(p.action_serial & 0xFFFF)
	b.put_half(p.swing_timer)
	b.put_half(p.hurt_flash)
	b.put_half(p.invuln)
	b.put_half(p.stun)
	b.put_half(p.respawn_timer)
	b.put_half(p.special_cd)
	b.put_u8(p.bombs)
	b.put_u8(p.selected)
	b.put_8(roundi(p.aim_dir.x * 100.0))
	b.put_8(roundi(p.aim_dir.y * 100.0))
	b.put_16(p.aim_cell.x)
	b.put_16(p.aim_cell.y)
	b.put_u16(int(p.inventory.get("wood", 0)))
	b.put_u16(int(p.inventory.get("stone", 0)))
	b.put_u16(int(p.inventory.get("gold", 0)))
	b.put_u16(int(p.inventory.get("coal", 0)))
	b.put_u16(int(p.inventory.get("iron", 0)))
	b.put_u8(mini(p.kills, 255))
	b.put_u8(mini(p.deaths, 255))
	b.put_u8(mini(p.captures, 255))
	b.put_u16(mini(p.blocks_placed, 65535))
	b.put_u8(p.wall_hops)
	b.put_half(p.coyote)
	b.put_half(p.jump_buffer)
	b.put_16(p.machine)
	b.put_half(p.reveal_timer)


static func _get_player(b: StreamPeerBuffer, p: KFPlayerSim) -> void:
	var bits: int = b.get_u8()
	var info: int = b.get_u8()
	var cls: int = info & 15
	var team: int = (info >> 4) & 7
	if cls != p.cls or team != p.team:
		p.team = team
		p.cls = cls
		p.max_health = KFClasses.MAX_HEALTH[cls]
		p.hotbar = KFClasses.hotbar(cls, team)
	p.is_bot = info & 128 != 0
	p.alive = bits & 1 != 0
	p.grounded = bits & 2 != 0
	p.climbing = bits & 4 != 0
	p.charging = bits & 8 != 0
	p.shielding = bits & 16 != 0
	p.aim_manual = bits & 32 != 0
	p.aim_active = bits & 64 != 0
	p.aim_valid = bits & 128 != 0
	p.pos = Vector2(b.get_float(), b.get_float())
	p.vel = Vector2(b.get_half(), b.get_half())
	p.facing = b.get_8()
	p.health = b.get_8()
	p.attack = b.get_u8()
	p.attack_t = b.get_half()
	p.charge = b.get_half()
	p.carrying = b.get_8()
	p.action_serial = b.get_u16()
	p.swing_timer = b.get_half()
	p.hurt_flash = b.get_half()
	p.invuln = b.get_half()
	p.stun = b.get_half()
	p.respawn_timer = b.get_half()
	p.special_cd = b.get_half()
	p.bombs = b.get_u8()
	p.selected = b.get_u8()
	p.aim_dir = Vector2(b.get_8(), b.get_8()) / 100.0
	p.aim_cell = Vector2i(b.get_16(), b.get_16())
	p.inventory["wood"] = b.get_u16()
	p.inventory["stone"] = b.get_u16()
	p.inventory["gold"] = b.get_u16()
	p.inventory["coal"] = b.get_u16()
	p.inventory["iron"] = b.get_u16()
	p.kills = b.get_u8()
	p.deaths = b.get_u8()
	p.captures = b.get_u8()
	p.blocks_placed = b.get_u16()
	p.wall_hops = b.get_u8()
	p.coyote = b.get_half()
	p.jump_buffer = b.get_half()
	p.machine = b.get_16()
	p.reveal_timer = b.get_half()


# ------------------------------------------------------------------ deltas
## Block changes (x, y, block, damage) plus the presentation events of a tick.
static func encode_delta(changes: Array[Vector4i], events: Array[Dictionary]) -> PackedByteArray:
	var b: StreamPeerBuffer = _buf(Msg.DELTA)
	b.put_u16(changes.size())
	for c: Vector4i in changes:
		b.put_u16(c.x)
		b.put_u16(c.y)
		b.put_u8(c.z)
		b.put_u8(c.w)
	var kept: Array[Dictionary] = []
	for e: Dictionary in events:
		if EVENT_TYPES.has(String(e["type"])):
			kept.append(e)
	b.put_u16(kept.size())
	for e: Dictionary in kept:
		b.put_u8(EVENT_TYPES.find(String(e["type"])))
		b.put_var(_event_payload(e))
	return b.data_array


## Applies block changes to the replica world and returns the events
## (chunk events carry replica chunks the caller keeps stepping).
static func apply_delta(s: KFSession, bytes: PackedByteArray, chunks: Dictionary) -> Array[Dictionary]:
	var b: StreamPeerBuffer = reader(bytes)
	b.get_u8()
	for i: int in b.get_u16():
		var x: int = b.get_u16()
		var y: int = b.get_u16()
		var block: int = b.get_u8()
		var dmg: int = b.get_u8()
		s.world.set_block(x, y, block)
		if s.world.in_bounds(x, y):
			s.world.damage[y * s.world.width + x] = dmg
			s.world._dirty[Vector2i(x, y)] = true
	var out: Array[Dictionary] = []
	for i: int in b.get_u16():
		var type: String = EVENT_TYPES[b.get_u8()]
		var e: Dictionary = b.get_var()
		e["type"] = type
		if type == "chunk_spawned":
			var chunk: KFFallingChunk = KFFallingChunk.new()
			chunk.id = int(e["id"])
			var cells: Array[Vector3i] = []
			for c: Vector3i in e["cells"]:
				cells.append(c)
			chunk.setup(e["origin"], cells)
			chunks[chunk.id] = chunk
			s.chunks.append(chunk)
			e = {"type": type, "chunk": chunk}
		elif type == "chunk_shattered":
			var gone: KFFallingChunk = chunks.get(int(e["id"]), null)
			if gone == null:
				continue
			chunks.erase(gone.id)
			s.chunks.erase(gone)
			e = {"type": type, "chunk": gone}
		out.append(e)
	return out


static func _event_payload(e: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in e:
		if key == "type":
			continue
		var v: Variant = e[key]
		if v is KFFallingChunk:
			var chunk: KFFallingChunk = v
			out["id"] = chunk.id
			out["origin"] = KFWorldGrid.cell_at(chunk.pos + Vector2(0.5, 0.5))
			out["cells"] = chunk.cells.duplicate()
			continue
		out[key] = v
	return out
