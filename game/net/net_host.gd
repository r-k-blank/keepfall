class_name KFNetHost
extends Node
## LAN host: runs the authoritative match, lets up to 5 friends join (each
## takes over a bot), feeds their intents into the simulation and streams
## snapshots and world deltas back. Advertises itself on the LAN by UDP
## broadcast so phones find it without typing an address.

signal roster_changed

const MAX_CLIENTS: int = 5
const SNAPSHOT_RATE: int = 30          ## snapshots per second
const MAX_QUEUE: int = 6

var game: KFMatch
var settings: Dictionary = {}
var peer: ENetMultiplayerPeer
var clients: Dictionary = {}           ## peer id -> {"player": id, "queue": Array, "last_seq": int, "last": KFIntent}
var _bots_backup: Dictionary = {}      ## player id -> KFBot taken over by a client
var _discovery: PacketPeerUDP
var _discovery_timer: float = 0.0


func start(match_game: KFMatch, match_settings: Dictionary) -> Error:
	game = match_game
	settings = match_settings
	peer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(KFNetCodec.PORT, MAX_CLIENTS, 2)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_connected)
	multiplayer.peer_disconnected.connect(_on_disconnected)
	(multiplayer as SceneMultiplayer).peer_packet.connect(_on_packet)
	_discovery = PacketPeerUDP.new()
	_discovery.set_broadcast_enabled(true)
	_discovery.set_dest_address("255.255.255.255", KFNetCodec.DISCOVERY_PORT)
	return OK


func stop() -> void:
	if peer != null:
		peer.close()
		multiplayer.multiplayer_peer = null
	if _discovery != null:
		_discovery.close()
	for id: int in _bots_backup:
		game.bots[id] = _bots_backup[id]
	_bots_backup.clear()
	clients.clear()


static func local_addresses() -> PackedStringArray:
	var out: PackedStringArray = []
	for a: String in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out


## Moves every connected friend into a fresh match (dedicated server rotation).
func restart(new_game: KFMatch, new_settings: Dictionary) -> void:
	game = new_game
	settings = new_settings
	_bots_backup.clear()
	var names: Dictionary = {}
	for peer_id: int in clients:
		var old: Dictionary = clients[peer_id]
		names[peer_id] = String(old.get("name", "FRIEND"))
	clients.clear()
	for peer_id: int in names:
		_welcome(peer_id, {"protocol": KFNetCodec.PROTOCOL, "name": names[peer_id]})


## Intent for a remote player this tick: the next queued one, or the last one
## repeated without its one-shot presses.
func intent_for(player_id: int) -> KFIntent:
	for peer_id: int in clients:
		var c: Dictionary = clients[peer_id]
		if int(c["player"]) != player_id:
			continue
		var queue: Array = c["queue"]
		if not queue.is_empty():
			var entry: Dictionary = queue.pop_front()
			c["last_seq"] = int(entry["seq"])
			c["last"] = entry["intent"]
			return entry["intent"]
		var last: KFIntent = c["last"]
		var held: KFIntent = KFIntent.new()
		held.move = last.move
		held.aim = last.aim
		held.jump_held = last.jump_held
		held.use_held = last.use_held
		held.secondary_held = last.secondary_held
		held.has_target = last.has_target
		held.target_cell = last.target_cell
		return held
	return null


func is_remote(player_id: int) -> bool:
	for peer_id: int in clients:
		if int(clients[peer_id]["player"]) == player_id:
			return true
	return false


## Call after every simulation step, before presentation drains the world.
func after_step(events: Array[Dictionary]) -> void:
	_advertise()
	if clients.is_empty():
		return
	var s: KFSession = game.session
	var changes: Array[Vector4i] = []
	for cell: Vector2i in s.world._dirty:
		changes.append(Vector4i(cell.x, cell.y, s.world.get_block(cell.x, cell.y), s.world.get_damage(cell.x, cell.y)))
	if not changes.is_empty() or not events.is_empty():
		var delta: PackedByteArray = KFNetCodec.encode_delta(changes, events)
		_send_all(delta, MultiplayerPeer.TRANSFER_MODE_RELIABLE, 0)
	if s.tick % maxi(1, Engine.physics_ticks_per_second / SNAPSHOT_RATE) == 0:
		for peer_id: int in clients:
			var snap: PackedByteArray = KFNetCodec.encode_snapshot(s, int(clients[peer_id]["last_seq"]))
			(multiplayer as SceneMultiplayer).send_bytes(snap, peer_id, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED, 1)


func _advertise() -> void:
	_discovery_timer -= 1.0 / Engine.physics_ticks_per_second
	if _discovery_timer > 0.0 or _discovery == null:
		return
	_discovery_timer = 1.0
	_discovery.put_packet(("%s|%d|%d" % [KFNetCodec.DISCOVERY_TAG, KFNetCodec.PORT, clients.size()]).to_utf8_buffer())


func _send_all(bytes: PackedByteArray, mode: int, channel: int) -> void:
	for peer_id: int in clients:
		(multiplayer as SceneMultiplayer).send_bytes(bytes, peer_id, mode, channel)


func _on_connected(_peer_id: int) -> void:
	pass


func _on_disconnected(peer_id: int) -> void:
	if not clients.has(peer_id):
		return
	var player_id: int = int(clients[peer_id]["player"])
	clients.erase(peer_id)
	var p: KFPlayerSim = game.session.player_by_id(player_id)
	if _bots_backup.has(player_id):
		game.bots[player_id] = _bots_backup[player_id]
		_bots_backup.erase(player_id)
		p.is_bot = true
		p.name = (game.bots[player_id] as KFBot).p.name
	roster_changed.emit()


func _on_packet(peer_id: int, bytes: PackedByteArray) -> void:
	match KFNetCodec.msg_type(bytes):
		KFNetCodec.Msg.HELLO:
			_welcome(peer_id, KFNetCodec.decode_hello(bytes))
		KFNetCodec.Msg.INTENTS:
			if not clients.has(peer_id):
				return
			var c: Dictionary = clients[peer_id]
			var queue: Array = c["queue"]
			var newest: int = int(c["last_seq"])
			for entry: Dictionary in queue:
				newest = maxi(newest, int(entry["seq"]))
			for entry: Dictionary in KFNetCodec.decode_intents(bytes):
				if int(entry["seq"]) > newest:
					queue.append(entry)
					newest = int(entry["seq"])
			while queue.size() > MAX_QUEUE:
				var dropped: Dictionary = queue.pop_front()
				c["last_seq"] = int(dropped["seq"])


func _welcome(peer_id: int, hello: Dictionary) -> void:
	if int(hello["protocol"]) != KFNetCodec.PROTOCOL or clients.has(peer_id):
		peer.disconnect_peer(peer_id)
		return
	var slot: int = _free_bot_slot()
	if slot < 0:
		peer.disconnect_peer(peer_id)
		return
	_bots_backup[slot] = game.bots[slot]
	game.bots.erase(slot)
	var p: KFPlayerSim = game.session.player_by_id(slot)
	p.is_bot = false
	p.name = String(hello["name"]).to_upper()
	clients[peer_id] = {"player": slot, "queue": [], "last_seq": 0, "last": KFIntent.new(), "name": p.name}
	var welcome: PackedByteArray = KFNetCodec.encode_welcome(game.session, slot, settings)
	(multiplayer as SceneMultiplayer).send_bytes(welcome, peer_id, MultiplayerPeer.TRANSFER_MODE_RELIABLE, 0)
	roster_changed.emit()


## A bot to replace, preferring the team with fewer humans.
func _free_bot_slot() -> int:
	var humans: Array[int] = [0, 0]
	for p: KFPlayerSim in game.session.players:
		if not p.is_bot:
			humans[p.team] += 1
	var team: int = 0 if humans[0] <= humans[1] else 1
	for pass_team: int in [team, 1 - team]:
		for id: int in game.bots:
			if game.session.player_by_id(id).team == pass_team:
				return id
	return -1
