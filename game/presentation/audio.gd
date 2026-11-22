class_name KFAudio
extends Node
## Plays the Sound Forge effects for session events and the music loops.
## Effects fade with distance from the camera focus; nothing here touches the
## simulation. A small pool of players keeps the cost fixed on phones.

const DIR: String = "res://game/assets/generated/audio/"
## Studio tracks; the code-composed ones in DIR are the fallback.
const MUSIC_DIR: String = "res://game/assets/music/"
## Track to use when a mood has none of its own.
const MUSIC_FALLBACK: Dictionary = {"music_siege": "music_battle", "music_build": "music_menu"}
const MUSIC_VOLUME: float = -5.0
const MUSIC_FADE: float = 0.9
const POOL: int = 14
const HEAR_RANGE: float = 380.0
const SETTINGS_PATH: String = "user://settings.cfg"
const STINGERS: PackedStringArray = ["music_victory", "music_defeat"]
const STONY: Array[int] = [KFBlocks.STONE, KFBlocks.STONE_BLOCK, KFBlocks.GOLD_ORE, KFBlocks.BEDROCK, KFBlocks.KEYSTONE,
	KFBlocks.COAL_ORE, KFBlocks.IRON_ORE, KFBlocks.CRYSTAL, KFBlocks.IRON_BLOCK]

var sound_on: bool = true
var music_on: bool = true
var listener: Vector2 = Vector2.ZERO
var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next: int = 0
var _music: AudioStreamPlayer
var _music_name: String = ""
var _last_played: Dictionary = {}
var _was_charging: bool = false
var _was_grounded: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in POOL:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(player)
		_pool.append(player)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_VOLUME
	add_child(_music)
	_load_settings()


## Where a track lives: the studio version first, then the composed one, then
## the closest other mood.
static func music_path(track: String) -> String:
	var studio: String = MUSIC_DIR + track + ".ogg"
	if ResourceLoader.exists(studio):
		return studio
	var composed: String = DIR + track + ".ogg"
	if ResourceLoader.exists(composed) or not MUSIC_FALLBACK.has(track):
		return composed
	return music_path(String(MUSIC_FALLBACK[track]))


func _stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var path: String = DIR + sound + (".ogg" if sound.begins_with("music_") else ".wav")
		if sound.begins_with("music_"):
			path = music_path(sound)
		var stream: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = not STINGERS.has(sound)
		_streams[sound] = stream
	return _streams[sound]


## Plays an effect. `at` = INF means "not in the world" (UI, stingers).
func play(sound: String, at: Vector2 = Vector2.INF, volume_db: float = 0.0, min_gap: float = 0.03) -> void:
	if not sound_on:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(sound, -10.0)) < min_gap:
		return
	var vol: float = volume_db
	if at != Vector2.INF:
		var d: float = at.distance_to(listener)
		if d > HEAR_RANGE:
			return
		vol -= d / HEAR_RANGE * 20.0
	var stream: AudioStream = _stream(sound)
	if stream == null:
		return
	_last_played[sound] = now
	var player: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % POOL
	player.stream = stream
	player.volume_db = vol
	player.pitch_scale = 1.0 if STINGERS.has(sound) else randf_range(0.94, 1.06)
	player.play()


## Cross-fades to `track` ("" = silence). Safe to call every frame.
func play_music(track: String) -> void:
	var stream: AudioStream = _stream(track) if music_on and track != "" else null
	if track == _music_name and _music.playing == (stream != null):
		return
	_music_name = track
	_retire(_music)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	if stream == null:
		return
	_music.stream = stream
	_music.volume_db = -36.0
	_music.play()
	create_tween().tween_property(_music, "volume_db", MUSIC_VOLUME, MUSIC_FADE).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


## Lets a track die away, then removes its player.
func _retire(player: AudioStreamPlayer) -> void:
	if not player.playing:
		player.queue_free()
		return
	var tween: Tween = create_tween()
	tween.tween_property(player, "volume_db", -50.0, MUSIC_FADE)
	tween.tween_callback(player.queue_free)


func set_sound(on: bool) -> void:
	sound_on = on
	music_on = on
	_save_settings()
	var track: String = _music_name
	_music_name = ""
	play_music(track)


## Per-frame state sounds for the focused player (bow creak, landing).
func update(focus: KFPlayerSim) -> void:
	if focus == null:
		return
	listener = focus.pos
	var charging: bool = focus.alive and focus.charging and focus.cls == KFClasses.ARCHER
	if charging and not _was_charging:
		play("bow_draw", focus.pos, -4.0)
	_was_charging = charging
	if focus.alive and focus.grounded and not _was_grounded:
		play("land", focus.pos, -6.0, 0.15)
	_was_grounded = focus.grounded or not focus.alive


func consume(events: Array[Dictionary], session: KFSession, focus_team: int) -> void:
	for e: Dictionary in events:
		var at: Vector2 = Vector2.INF
		if e.has("pos"):
			at = e["pos"]
		elif e.has("cell"):
			at = KFWorldGrid.cell_center(e["cell"])
		elif e.has("id") and session.player_by_id(int(e["id"])) != null:
			at = session.player_by_id(int(e["id"])).pos
		match String(e["type"]):
			"attack":
				var kind: int = int(e["kind"])
				play("swing_heavy" if kind == KFCombat.Attack.POWER or kind == KFCombat.Attack.SPIN else "swing", at)
			"hurt":
				play("hit", at)
			"blocked":
				play("block", at)
			"killed":
				play("death", at)
			"projectile":
				var shooter: KFPlayerSim = session.player_by_id(int(e["owner"]))
				var where: Vector2 = shooter.pos if shooter != null else Vector2.INF
				play("fuse" if int(e["kind"]) == KFProjectile.Kind.BOMB else "bow_shoot", where)
			"arrow_stuck":
				play("arrow_hit", at, -3.0)
			"explosion":
				play("explosion", at, 2.0)
			"dig_hit":
				var block: int = int(e["block"])
				var sound: String = "dig_dirt"
				if STONY.has(block):
					sound = "dig_stone"
				elif block == KFBlocks.TRUNK:
					sound = "chop"
				elif KFBlocks.spike_team(block) >= 0:
					sound = "spike_hit"
				elif KFBlocks.is_wooden(block):
					sound = "dig_wood"
				play(sound, at, -2.0)
			"placed":
				play("place", at, -3.0, 0.04)
			"broken":
				play("crumble", at, -4.0, 0.06)
			"machine_fired":
				play(["catapult", "ballista", "ram"][int(e["kind"])], at, 2.0)
			"machine_built":
				play("place", at, 2.0)
			"machine_hit":
				play("dig_wood", at)
			"machine_broken":
				play("machine_break", at, 2.0)
			"gathered":
				play("gather", at, -8.0, 0.08)
			"tree_felled":
				play("tree_creak", at)
			"tree_landed":
				play("collapse", at, 1.0)
			"keg_lit":
				play("fuse", at, 2.0)
			"chunk_shattered":
				var chunk: KFFallingChunk = e["chunk"]
				play("collapse", chunk.world_rect().get_center(), 2.0, 0.2)
			"flag_taken":
				play("flag_taken")
			"flag_returned":
				play("flag_returned")
			"flag_captured":
				play("flag_captured")
			"phase", "round_start":
				play("horn")
			"round_won":
				play("flag_captured" if int(e["team"]) == focus_team else "flag_returned")
			"rush":
				play("rush", at)
			"respawned":
				play("respawn", at, -6.0)
			"rope", "scaffold":
				play("place", at)
			"match_end":
				var winner: int = int(e["winner"])
				play("music_victory" if winner == focus_team else "music_defeat", Vector2.INF, -2.0)


func last_address() -> String:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	return String(cfg.get_value("net", "address", ""))


func remember_address(address: String) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("net", "address", address)
	cfg.save(SETTINGS_PATH)


func _load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		sound_on = bool(cfg.get_value("audio", "sound", true))
		music_on = bool(cfg.get_value("audio", "music", true))


func _save_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "sound", sound_on)
	cfg.set_value("audio", "music", music_on)
	cfg.save(SETTINGS_PATH)
