class_name KFNetClient
extends Node
## LAN client: finds a host by UDP broadcast (or connects to an address),
## receives the world, then keeps a replica session in sync from snapshots and
## deltas. Its own movement is predicted locally and reconciled with the
## host's state; everything else is the host's word.

signal joined(session: KFSession, player_id: int)
signal failed(reason: String)

const INTENT_HISTORY: int = 3
const SEARCH_TIMEOUT: float = 8.0

var session: KFSession
var player_id: int = -1
var peer: ENetMultiplayerPeer
var connected: bool = false
var _discovery: PacketPeerUDP
var _searching: bool = false
var _search_time: float = 0.0
var _seq: int = 0
var _pending: Array[Dictionary] = []       ## inputs not yet confirmed by the host
var _chunks: Dictionary = {}
var _events: Array[Dictionary] = []
var _name: String = "PLAYER"


func search(player_name: String) -> void:
	_name = player_name
	_discovery = PacketPeerUDP.new()
	var err: Error = _discovery.bind(KFNetCodec.DISCOVERY_PORT)
	if err != OK:
		failed.emit("NO NETWORK")
		return
	_searching = true
	_search_time = 0.0


func connect_to(address: String, player_name: String) -> void:
	_name = player_name
	_searching = false
	if _discovery != null:
		_discovery.close()
	peer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(address, KFNetCodec.PORT, 2)
	if err != OK:
		failed.emit("CANNOT CONNECT")
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: failed.emit("CONNECTION FAILED"))
	multiplayer.server_disconnected.connect(func() -> void: failed.emit("HOST LEFT"))
	(multiplayer as SceneMultiplayer).peer_packet.connect(_on_packet)


func stop() -> void:
	_searching = false
	if _discovery != null:
		_discovery.close()
	if peer != null:
		peer.close()
		multiplayer.multiplayer_peer = null
	connected = false


func _process(delta: float) -> void:
	if not _searching:
		return
	_search_time += delta
	while _discovery.get_available_packet_count() > 0:
		var text: String = _discovery.get_packet().get_string_from_utf8()
		var address: String = _discovery.get_packet_ip()
		if text.begins_with(KFNetCodec.DISCOVERY_TAG):
			connect_to(address, _name)
			return
	if _search_time > SEARCH_TIMEOUT:
		_searching = false
		_discovery.close()
		failed.emit("NO GAME FOUND ON THIS NETWORK")


func _on_connected() -> void:
	(multiplayer as SceneMultiplayer).send_bytes(KFNetCodec.encode_hello(_name), 1, MultiplayerPeer.TRANSFER_MODE_RELIABLE, 0)


## One client tick: send the intent (with recent history) and predict own motion.
func step(dt: float, intent: KFIntent) -> void:
	if session == null:
		return
	_seq += 1
	_pending.append({"seq": _seq, "intent": intent})
	if _pending.size() > 120:
		_pending.pop_front()
	var recent: Array[KFIntent] = []
	var seqs: Array[int] = []
	for i: int in range(maxi(0, _pending.size() - INTENT_HISTORY), _pending.size()):
		recent.append(_pending[i]["intent"])
		seqs.append(int(_pending[i]["seq"]))
	(multiplayer as SceneMultiplayer).send_bytes(KFNetCodec.encode_intents(recent, seqs), 1,
		MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED, 1)
	var me: KFPlayerSim = session.player_by_id(player_id)
	if me != null and me.alive and me.machine < 0:
		me.step_motion(intent, dt, session.world)
		session.mode.constrain(me)
	for chunk: KFFallingChunk in session.chunks:
		chunk.step(dt, session.world)
	session.tick += 1


func take_events() -> Array[Dictionary]:
	var out: Array[Dictionary] = _events
	_events = []
	return out


func _on_packet(_from: int, bytes: PackedByteArray) -> void:
	match KFNetCodec.msg_type(bytes):
		KFNetCodec.Msg.WELCOME:
			var info: Dictionary = KFNetCodec.decode_welcome(bytes)
			if int(info["protocol"]) != KFNetCodec.PROTOCOL:
				failed.emit("VERSION MISMATCH")
				return
			session = info["session"]
			player_id = int(info["id"])
			_pending.clear()
			_chunks.clear()
			_events.clear()
			connected = true
			joined.emit(session, player_id)
		KFNetCodec.Msg.SNAPSHOT:
			if session != null:
				_apply_snapshot(bytes)
		KFNetCodec.Msg.DELTA:
			if session != null:
				_events.append_array(KFNetCodec.apply_delta(session, bytes, _chunks))


## Server state wins; then the inputs the host has not seen yet are replayed
## so the own character does not snap back on every packet.
func _apply_snapshot(bytes: PackedByteArray) -> void:
	var me: KFPlayerSim = session.player_by_id(player_id)
	var predicted: Vector2 = me.pos if me != null else Vector2.ZERO
	var info: Dictionary = KFNetCodec.apply_snapshot(session, bytes)
	var acked: int = int(info["last_seq"])
	while not _pending.is_empty() and int(_pending[0]["seq"]) <= acked:
		_pending.pop_front()
	if me == null or not me.alive or me.machine >= 0:
		return
	for entry: Dictionary in _pending:
		me.step_motion(entry["intent"], 1.0 / Engine.physics_ticks_per_second, session.world)
	# Hide tiny corrections: blend toward the reconciled position.
	if predicted.distance_to(me.pos) < 6.0:
		me.pos = predicted.lerp(me.pos, 0.35)
