extends Node
## Boot and screen flow. The menu runs an all-bot match in the background;
## PLAY starts an offline Conquest match against bots; SANDBOX opens the
## Phase 0 building playground. The simulation steps at the physics rate.
##
## User args (after `--`):
##   --match                start a Conquest match at once (--class=knight|archer|builder,
##                          --difficulty=0..2, --build-time=S, --war-time=S)
##   --spectate             watch an all-bot match (--follow=PLAYER_ID)
##   --sandbox              open the sandbox
##   --seed=TEXT            map seed
##   --touch-ui             force the touch controls on desktop
##   --capture=PATH         save a screenshot after --frames=N simulation ticks, then quit
##   --demo=collapse|dig|build   scripted sandbox inputs for captures
##   --teleport=X,Y         sandbox: start at cell X,Y
##   --crew=catapult|ballista|ram   seat the player on that engine (captures)
##   --screen=pause|help|report    open a screen at once (for captures; pause needs --match)

enum State { MENU, MATCH, SANDBOX, CLIENT }

const DEFAULT_SEED: String = "KEEPFALL"
const VERSION: String = "0.7.0"
const TERRAIN_PATH: String = "res://game/assets/generated/terrain.png"

var state: int = State.MENU
var game: KFMatch
var session: KFSession
var pixel_view: KFPixelViewport
var world_view: KFWorldView
var ui: KFUIRoot
var input: KFInputRouter
var audio: KFAudio
var host: KFNetHost
var client: KFNetClient
var profile: KFProfile
var _recorded: bool = false
var _takes: int = 0
var _tip_cooldown: float = 0.0
var _bench: Dictionary = {}
var _quality_time: float = 0.0
var _quality_frames: int = 0
var low_quality: bool = false
var _rec_index: int = 0
var _mode_name: String = "conquest"
var paused: bool = false
var focus_id: int = 0
var pending_class: int = -1
var pending_respawn: bool = false
var _args: Dictionary = {}
var _capturing: bool = false
var _end_timer: float = 0.0
var _attract_count: int = 0
## Frame-rate figures of the match in progress (TEST REPORT).
var _fps: Dictionary = {}


func _ready() -> void:
	_args = _parse_args()
	pixel_view = KFPixelViewport.new()
	if _args.has("view-height"):
		pixel_view.target_height = float(_args["view-height"])
	add_child(pixel_view)
	var touch_enabled: bool = DisplayServer.is_touchscreen_available() or _args.has("touch-ui")
	ui = KFUIRoot.new()
	add_child(ui)
	ui.setup(pixel_view, load(TERRAIN_PATH), touch_enabled)
	ui.hud.show_fps = OS.is_debug_build()
	ui.hud.touch_ui = touch_enabled
	ui.overlay.version = "V" + VERSION
	ui.overlay.pressed.connect(_on_overlay)
	input = KFInputRouter.new()
	add_child(input)
	input.setup(pixel_view, ui)
	audio = KFAudio.new()
	add_child(audio)
	ui.overlay.sound_on = audio.sound_on
	_load_quality()
	profile = KFProfile.load_or_new()
	profile.refresh_quests(KFProfile.today())
	ui.overlay.profile = profile
	ui.overlay.suggest_training = not _trained()
	if _args.has("class"):
		ui.overlay.chosen_class = maxi(0, KFClasses.NAMES.find(String(_args["class"])))
	if _args.has("difficulty"):
		ui.overlay.difficulty = clampi(int(_args["difficulty"]), 0, KFBot.LEVELS.size() - 1)
	if _args.has("bench"):
		_args["seed"] = "BENCH"
		_args["follow"] = 0
		_start_attract()
		_bench = {"frames": 0, "process": 0.0, "physics": 0.0, "ticks": 0, "start": Time.get_ticks_msec(), "worst": 0.0}
	elif _args.has("server"):
		_start_server()
	elif _args.has("demo") or _args.has("sandbox"):
		_start_sandbox()
	elif _args.has("match"):
		var mode_arg: String = "duel" if _args.has("duel") else ("siege" if _args.has("siege") else ("training" if _args.has("training") else "conquest"))
		_start_match(ui.overlay.chosen_class, _args.has("host"), mode_arg)
	elif _args.has("join"):
		_start_attract()
		_join_lan(String(_args["join"]) if _args["join"] is String else "")
	else:
		_start_attract()
		if _args.has("help") or String(_args.get("screen", "")) == "help":
			ui.overlay.show_screen(KFOverlay.Screen.HELP)
		elif String(_args.get("screen", "")) == "report":
			ui.overlay.report = _report_lines()
			ui.overlay.show_screen(KFOverlay.Screen.REPORT)
		elif not _args.has("spectate"):
			ui.overlay.show_screen(KFOverlay.Screen.MENU)


# ------------------------------------------------------------------ flow
func _start_attract() -> void:
	_stop_network()
	ui.hud.net_status = ""
	_attract_count += 1
	game = KFMatch.new()
	game.setup({"seed": String(_args.get("seed", "ARENA-%d" % _attract_count)), "team_size": 3, "human_class": -1,
		"difficulty": ui.overlay.difficulty, "build_time": 25.0, "war_time": 300.0})
	session = game.session
	focus_id = int(_args.get("follow", 0))
	state = State.MENU
	ui.overlay.in_match = false
	_build_view()


func _start_match(cls: int, lan_host: bool = false, mode_name: String = "conquest") -> void:
	_stop_network()
	_mode_name = mode_name
	game = KFMatch.new()
	game.setup({"mode": mode_name, "seed": String(_args.get("seed", "MATCH-%d" % (Time.get_ticks_msec() % 100000))), "team_size": 3,
		"human_class": cls, "difficulty": ui.overlay.difficulty,
		"build_time": float(_args.get("build-time", KFConquest.BUILD_TIME)),
		"war_time": float(_args.get("war-time", KFConquest.WAR_TIME))})
	session = game.session
	focus_id = game.human_id
	state = State.MATCH
	_new_match_bookkeeping()
	if lan_host:
		host = KFNetHost.new()
		add_child(host)
		var settings: Dictionary = {"build_time": game.session.mode.build_time, "war_time": game.session.mode.war_time}
		if host.start(game, settings) == OK:
			game.external_intents = host.intent_for
			var addresses: PackedStringArray = KFNetHost.local_addresses()
			ui.hud.net_status = "LAN HOST " + (addresses[0] if not addresses.is_empty() else "")
		else:
			host.queue_free()
			host = null
			ui.hud.net_status = "LAN HOST FAILED"
	else:
		ui.hud.net_status = ""
	paused = false
	pending_class = -1
	_end_timer = 0.0
	ui.overlay.in_match = true
	ui.overlay.show_screen(KFOverlay.Screen.NONE)
	input.reset()
	_build_view()


func _start_sandbox() -> void:
	_stop_network()
	game = null
	session = KFSession.new()
	session.setup(String(_args.get("seed", DEFAULT_SEED)))
	if _args.has("teleport"):
		var parts: PackedStringArray = String(_args["teleport"]).split(",")
		if parts.size() == 2:
			session.players[0].pos = Vector2(int(parts[0]) * KFBlocks.TILE + 4, int(parts[1]) * KFBlocks.TILE)
	focus_id = 0
	state = State.SANDBOX
	paused = false
	ui.overlay.in_match = true
	ui.overlay.show_screen(KFOverlay.Screen.NONE)
	input.reset()
	_build_view()


## Dedicated server (run with --headless -- --server): endless all-bot
## matches that friends join; a new match starts 10 s after each ends.
func _start_server() -> void:
	state = State.MENU
	_server_match(true)


func _server_match(first: bool) -> void:
	game = KFMatch.new()
	game.setup({"seed": "SERVER-%d" % (Time.get_ticks_msec() % 100000), "team_size": 3, "human_class": -1,
		"difficulty": ui.overlay.difficulty, "build_time": KFConquest.BUILD_TIME, "war_time": KFConquest.WAR_TIME})
	session = game.session
	var settings: Dictionary = {"build_time": KFConquest.BUILD_TIME, "war_time": KFConquest.WAR_TIME}
	if first:
		host = KFNetHost.new()
		add_child(host)
		var err: Error = host.start(game, settings)
		print("Keepfall server on port %d: %s (addresses %s)" % [KFNetCodec.PORT, error_string(err), ", ".join(KFNetHost.local_addresses())])
	else:
		host.restart(game, settings)
	game.external_intents = host.intent_for
	_end_timer = 0.0
	focus_id = 0
	_build_view()


func _join_lan(address: String) -> void:
	_stop_network()
	client = KFNetClient.new()
	add_child(client)
	client.joined.connect(_on_joined)
	client.failed.connect(_on_net_failed)
	ui.overlay.status = "SEARCHING FOR A GAME ON THIS NETWORK..."
	if address == "":
		client.search("FRIEND")
	else:
		client.connect_to(address, "FRIEND")


func _on_joined(replica: KFSession, player_id: int) -> void:
	game = null
	session = replica
	focus_id = player_id
	state = State.CLIENT
	_new_match_bookkeeping()
	paused = false
	ui.overlay.status = ""
	ui.overlay.in_match = true
	ui.overlay.show_screen(KFOverlay.Screen.NONE)
	ui.hud.net_status = "LAN"
	input.reset()
	_build_view()


func _on_net_failed(reason: String) -> void:
	var was_playing: bool = state == State.CLIENT
	_stop_network()
	if was_playing:
		_start_attract()
		ui.overlay.show_screen(KFOverlay.Screen.MENU)
	ui.overlay.status = reason


func _stop_network() -> void:
	if host != null:
		host.stop()
		host.queue_free()
		host = null
	if client != null:
		client.stop()
		client.queue_free()
		client = null


func _build_view() -> void:
	if world_view != null:
		world_view.queue_free()
	world_view = KFWorldView.new()
	pixel_view.viewport.add_child(world_view)
	world_view.setup(session, focus_id)
	if _args.has("watch"):
		var ground: int = session.mode.ground if session.mode != null else 30
		world_view.fixed_focus = Vector2(int(_args["watch"]) * KFBlocks.TILE, ground * KFBlocks.TILE - 8.0)
		world_view.camera.snap_to(world_view.fixed_focus)
	world_view.effects.max_particles = 140 if low_quality else KFEffects.MAX_PARTICLES
	world_view.ambient.density = 0.4 if low_quality else 1.0
	ui.touch.cancel_all()
	if not _args.has("record"):
		ui.overlay.fade_in()


func _on_overlay(id: String) -> void:
	audio.play("click")
	match id:
		"sound":
			audio.set_sound(not audio.sound_on)
			ui.overlay.sound_on = audio.sound_on
		"hand":
			_set_left_handed(not ui.overlay.left_handed)
		"help":
			ui.overlay.show_screen(KFOverlay.Screen.HELP)
		"help_back", "report_back":
			ui.overlay.show_screen(KFOverlay.Screen.MENU)
		"report":
			ui.overlay.report = _report_lines()
			ui.overlay.show_screen(KFOverlay.Screen.REPORT)
		"quality":
			_set_low_quality(not low_quality)
			var cfg: ConfigFile = ConfigFile.new()
			cfg.load(KFAudio.SETTINGS_PATH)
			cfg.set_value("video", "low", low_quality)
			cfg.save(KFAudio.SETTINGS_PATH)
		"play":
			var mode_name: String = ui.overlay.chosen_mode
			_start_match(KFClasses.KNIGHT if mode_name == "duel" else ui.overlay.chosen_class, false, mode_name)
		"difficulty":
			_save_menu_choices()
		"again":
			if ui.overlay.screen == KFOverlay.Screen.RESULTS and not _args.has("capture"):
				profile.note_again()
				profile.save()
			if state == State.CLIENT:
				_on_overlay("menu")
			else:
				_start_match(ui.overlay.chosen_class, host != null, _mode_name)
		"host":
			_start_match(ui.overlay.chosen_class, true)
		"join":
			_join_lan(String(_args.get("join", "")) if _args.get("join", true) is String else "")
		"join_ip":
			ui.overlay.show_address_entry(audio.last_address())
		"connect_ip":
			var address: String = ui.overlay.address_text()
			audio.remember_address(address)
			ui.overlay.hide_address_entry()
			_join_lan(address)
		"training":
			_start_match(ui.overlay.chosen_class, false, "training")
		"sandbox":
			_start_sandbox()
		"pause":
			paused = true
			ui.overlay.show_screen(KFOverlay.Screen.PAUSE)
		"resume":
			paused = false
			ui.overlay.show_screen(KFOverlay.Screen.NONE)
		"respawn":
			pending_respawn = true
			paused = false
			ui.overlay.show_screen(KFOverlay.Screen.NONE)
		"menu":
			paused = false
			profile.refresh_quests(KFProfile.today())
			_start_attract()
			ui.overlay.show_screen(KFOverlay.Screen.MENU)
		_:
			if id.begins_with("class_") and (state == State.MATCH or state == State.CLIENT):
				pending_class = int(id.trim_prefix("class_"))
			elif (id.begins_with("class_") or id.begins_with("mode_")) and state == State.MENU:
				_save_menu_choices()


## The menu remembers the last class, mode and bot level between launches.
func _save_menu_choices() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(KFAudio.SETTINGS_PATH)
	cfg.set_value("menu", "class", ui.overlay.chosen_class)
	cfg.set_value("menu", "mode", ui.overlay.chosen_mode)
	cfg.set_value("menu", "difficulty", ui.overlay.difficulty)
	cfg.save(KFAudio.SETTINGS_PATH)


# ------------------------------------------------------------------ loop
func _physics_process(delta: float) -> void:
	if paused:
		return
	match state:
		State.SANDBOX:
			var intent: KFIntent = input.build_intent(session.players[0])
			intent.respawn_request = pending_respawn
			pending_respawn = false
			_run_demo(intent)
			var intents: Array[KFIntent] = [intent]
			session.step(delta, intents)
		State.MATCH:
			var human: KFPlayerSim = game.human()
			var intent_m: KFIntent = input.build_intent(human)
			if pending_class >= 0:
				intent_m.choose_class = pending_class
				pending_class = -1
			intent_m.respawn_request = pending_respawn
			pending_respawn = false
			if _args.has("crew"):
				_crew_demo(human, intent_m)
			game.step(delta, intent_m)
		State.MENU:
			game.step(delta)
		State.CLIENT:
			var me: KFPlayerSim = session.player_by_id(focus_id)
			var intent_c: KFIntent = input.build_intent(me)
			if pending_class >= 0:
				intent_c.choose_class = pending_class
				pending_class = -1
			intent_c.respawn_request = pending_respawn
			pending_respawn = false
			client.step(delta, intent_c)
	var events: Array[Dictionary] = session.take_events()
	if state == State.CLIENT and client != null:
		events.append_array(client.take_events())
	if host != null:
		host.after_step(events)
	if state == State.MATCH or state == State.CLIENT:
		_track_match(events)
	world_view.consume(events)
	ui.hud.consume(events)
	var focus: KFPlayerSim = session.player_by_id(focus_id)
	audio.consume(events, session, focus.team if focus != null else 0)


func _process(delta: float) -> void:
	if not _bench.is_empty():
		_bench_frame(delta)
	var focus: KFPlayerSim = session.player_by_id(focus_id)
	if state == State.MENU:
		focus = _attract_focus()
	ui.sync(focus, session, state != State.MENU)
	if world_view != null:
		ui.hud.view_rect = world_view.camera.view_rect()
	audio.update(focus)
	audio.play_music(_music_for_state())
	if state == State.MATCH or state == State.CLIENT:
		var ended: bool = session.mode.phase == KFConquest.Phase.ENDED
		if ended and not _recorded:
			_record_result()
		if not ended:
			_tips(delta, focus)
			_check_quality(delta)
			_measure_fps(delta)
		if ended:
			_end_timer += delta
			if _end_timer > 2.0 and ui.overlay.screen != KFOverlay.Screen.RESULTS:
				ui.overlay.show_screen(KFOverlay.Screen.RESULTS)
				_note_result()
		elif not focus.alive and ui.overlay.screen == KFOverlay.Screen.NONE and session.mode.has_flags:
			ui.overlay.show_screen(KFOverlay.Screen.DEAD)
	elif state == State.MENU and game.finished():
		if _args.has("server"):
			_end_timer += delta
			if _end_timer > 10.0:
				_server_match(false)
		else:
			_start_attract()
	if _args.has("record"):
		_record_frame()
	if String(_args.get("screen", "")) == "pause" and state == State.MATCH and not paused and session.tick >= int(_args.get("frames", 30)) - 1:
		_on_overlay("pause")
	if _args.has("capture") and not _capturing and (session.tick >= int(_args.get("frames", 30)) or paused):
		_capturing = true
		_capture(String(_args["capture"]))


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE and state != State.MENU:
		_on_overlay("resume" if paused else "pause")


## Weak phones: if a match runs under 45 FPS for its first seconds, cap the
## frame rate at a steady 30 (the simulation runs at 30 Hz anyway) and draw
## less. Remembered for the next launch.
func _check_quality(delta: float) -> void:
	if low_quality or _bench.size() > 0 or _args.has("capture") or _args.has("record"):
		return
	_quality_time += delta
	_quality_frames += 1
	if _quality_time < 6.0:
		return
	var fps: float = _quality_frames / _quality_time
	_quality_time = 0.0
	_quality_frames = 0
	if fps < 45.0:
		_set_low_quality(true)
		var cfg: ConfigFile = ConfigFile.new()
		cfg.load(KFAudio.SETTINGS_PATH)
		cfg.set_value("video", "low", true)
		cfg.save(KFAudio.SETTINGS_PATH)


func _load_quality() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(KFAudio.SETTINGS_PATH) != OK:
		return
	if bool(cfg.get_value("video", "low", false)):
		_set_low_quality(true)
	if bool(cfg.get_value("controls", "left_handed", false)):
		_set_left_handed(true, false)
	ui.overlay.chosen_class = clampi(int(cfg.get_value("menu", "class", ui.overlay.chosen_class)), 0, KFClasses.COUNT - 1)
	var saved_mode: String = String(cfg.get_value("menu", "mode", ui.overlay.chosen_mode))
	for spec: Array in KFOverlay.MODES:
		if String(spec[0]) == saved_mode:
			ui.overlay.chosen_mode = saved_mode
	ui.overlay.difficulty = clampi(int(cfg.get_value("menu", "difficulty", ui.overlay.difficulty)), 0, KFBot.LEVELS.size() - 1)


## Average frame rate and the worst one-second stretch, after the first seconds
## of loading have passed.
func _measure_fps(delta: float) -> void:
	if _fps.is_empty() or session.tick < 90:
		return
	_fps["frames"] = int(_fps["frames"]) + 1
	_fps["time"] = float(_fps["time"]) + delta
	_fps["bucket_frames"] = int(_fps["bucket_frames"]) + 1
	_fps["bucket_time"] = float(_fps["bucket_time"]) + delta
	if float(_fps["bucket_time"]) >= 1.0:
		_fps["low"] = minf(float(_fps["low"]), int(_fps["bucket_frames"]) / float(_fps["bucket_time"]))
		_fps["bucket_frames"] = 0
		_fps["bucket_time"] = 0.0


func _note_result() -> void:
	if _args.has("capture") or _args.has("record") or _fps.is_empty():
		return
	var seconds: float = float(_fps["time"])
	var avg: float = int(_fps["frames"]) / maxf(0.001, seconds)
	var low: float = float(_fps["low"]) if float(_fps["low"]) < 999.0 else avg
	profile.note_result(_mode_name, seconds, avg, low)
	profile.save()


func _report_lines() -> Array:
	var t: Dictionary = profile.test
	var last: Dictionary = t.get("last", {})
	var screen: Vector2i = DisplayServer.window_get_size()
	var results: int = int(t.get("results", 0))
	var again: int = int(t.get("again", 0))
	var trained: PackedStringArray = []
	for cls: String in KFClasses.NAMES:
		if profile.tips_seen.has("training_" + cls):
			trained.append(cls.to_upper())
	return [
		["VERSION", VERSION + (" DEBUG" if OS.is_debug_build() else "")],
		["DEVICE", OS.get_model_name().to_upper().left(30)],
		["SYSTEM", "%s, %d CORES" % [OS.get_name().to_upper(), OS.get_processor_count()]],
		["GRAPHICS CHIP", RenderingServer.get_video_adapter_name().to_upper().left(30)],
		["SCREEN", "%d X %d, SCALE %d" % [screen.x, screen.y, pixel_view.pixel_scale]],
		["QUALITY", "LOW (30 FPS CAP)" if low_quality else "HIGH"],
		["", ""],
		["LAST MATCH", String(last.get("mode", "NONE")).to_upper()],
		["  LENGTH", "%d:%02d" % [int(last.get("seconds", 0)) / 60, int(last.get("seconds", 0)) % 60]],
		["  AVERAGE FPS", str(last.get("avg_fps", "-"))],
		["  WORST SECOND", str(last.get("low_fps", "-"))],
		["", ""],
		["MATCHES / WINS", "%d / %d" % [profile.matches, profile.wins]],
		["PLAY AGAIN AFTER RESULTS", "%d OF %d" % [again, results]],
		["TRAINING DONE", ", ".join(trained) if not trained.is_empty() else "NO"],
	]


func _set_left_handed(on: bool, save: bool = true) -> void:
	ui.overlay.left_handed = on
	ui.touch.router.mirrored = on
	ui.touch.cancel_all()
	if save:
		var cfg: ConfigFile = ConfigFile.new()
		cfg.load(KFAudio.SETTINGS_PATH)
		cfg.set_value("controls", "left_handed", on)
		cfg.save(KFAudio.SETTINGS_PATH)


func _set_low_quality(on: bool) -> void:
	low_quality = on
	ui.overlay.low_quality = on
	Engine.max_fps = 30 if on else 0
	ui.hud.redraw_rate = 10.0 if on else 20.0
	if world_view != null:
		world_view.effects.max_particles = 140 if on else KFEffects.MAX_PARTICLES
		world_view.ambient.density = 0.4 if on else 1.0


func _new_match_bookkeeping() -> void:
	_fps = {"frames": 0, "time": 0.0, "bucket_frames": 0, "bucket_time": 0.0, "low": 999.0}
	_recorded = false
	_takes = 0
	_tip_cooldown = 3.0
	ui.overlay.rewards = {}


func _track_match(events: Array[Dictionary]) -> void:
	for e: Dictionary in events:
		if e["type"] == "flag_taken" and int(e["by"]) == focus_id:
			_takes += 1


## Banks XP and quest progress for the player once per finished match.
func _record_result() -> void:
	if _args.has("capture") or _args.has("record") or _args.has("bench"):
		_recorded = true
		return
	_recorded = true
	var me: KFPlayerSim = session.player_by_id(focus_id)
	var m: KFConquest = session.mode
	if m is KFTraining:
		profile.tips_seen["training_%s" % KFClasses.NAMES[me.cls]] = true
		profile.save()
		ui.overlay.suggest_training = false
		return
	var best: KFPlayerSim = null
	var best_score: int = -1
	for p: KFPlayerSim in session.players:
		var score: int = p.captures * 5 + p.kills * 2 - p.deaths + p.blocks_placed / 10
		if score > best_score:
			best = p
			best_score = score
	var result: Dictionary = {"won": m.winner == me.team, "draw": m.winner < 0, "cls": me.cls, "kills": me.kills,
		"deaths": me.deaths, "captures": me.captures, "takes": _takes, "blocks": me.blocks_placed, "mvp": best == me}
	profile.refresh_quests(KFProfile.today())
	ui.overlay.rewards = profile.record_match(result)
	profile.save()


func _trained() -> bool:
	for key: String in profile.tips_seen:
		if String(key).begins_with("training_"):
			return true
	return false


## First-match tips, each shown once ever.
func _tips(delta: float, focus: KFPlayerSim) -> void:
	_tip_cooldown -= delta
	if _tip_cooldown > 0.0 or focus == null or not focus.alive or _args.has("capture") or _args.has("record"):
		return
	if session.mode is KFTraining:
		return
	var m: KFConquest = session.mode
	var wanted: Array = []
	if m.phase == KFConquest.Phase.BUILD:
		wanted.append(["build", "BUILD PHASE: GET READY BEHIND THE BARRIER"])
	match focus.cls:
		KFClasses.KNIGHT:
			wanted.append(["charge", "HOLD ATTACK TO CHARGE A HEAVY SLASH"])
			wanted.append(["shield", "HOLD THE SHIELD BUTTON TO BLOCK BLOWS AND ARROWS"])
			wanted.append(["bomb", "BOMBS WRECK ENEMY DOORS AND WALLS"])
		KFClasses.ARCHER:
			wanted.append(["draw", "HOLD TO DRAW, DRAG TO AIM, RELEASE TO SHOOT"])
			wanted.append(["rope", "SPECIAL: A ROPE ARROW YOU CAN CLIMB"])
			wanted.append(["treetop", "CLIMB A TREE AND HIDE IN THE LEAVES"])
		KFClasses.BUILDER:
			wanted.append(["blueprint", "PICK A BLUEPRINT, TAP THE GROUND TO RAISE IT"])
			wanted.append(["door", "TEAM DOORS LET ONLY YOUR TEAM THROUGH"])
			wanted.append(["page", "THE SECOND ITEM PAGE HOLDS SIEGE ENGINES"])
			wanted.append(["mine", "MINES HIDE IRON AND COAL"])
	if m is KFSiege:
		wanted.push_front(["siege", "SIEGE: BREAK IN AND DESTROY THE THRONE"])
	elif m.phase == KFConquest.Phase.WAR and not m.has_flags:
		wanted.push_front(["duel", "DUEL: WIN 2 ROUNDS. BLOCK, THEN STRIKE"])
	if m.phase == KFConquest.Phase.WAR and m.has_flags:
		wanted.append(["flag", "BRING THEIR FLAG TO YOURS TO SCORE"])
		wanted.append(["chop", "ANYONE CAN CHOP TREES: THE WOOD GOES TO BUILDERS"])
		wanted.append(["walljump", "JUMP AGAIN AGAINST A WALL TO CLIMB HIGHER"])
	for tip: Array in wanted:
		if not profile.tips_seen.has(tip[0]):
			profile.tips_seen[tip[0]] = true
			profile.save()
			ui.hud.show_tip(String(tip[1]))
			_tip_cooldown = 9.0
			return


## --bench=SECONDS: watch a fixed bot match and report where frame time goes.
func _bench_frame(delta: float) -> void:
	_bench["frames"] = int(_bench["frames"]) + 1
	_bench["process"] = float(_bench["process"]) + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_bench["physics"] = float(_bench["physics"]) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_bench["worst"] = maxf(float(_bench["worst"]), delta * 1000.0)
	var seconds: float = (Time.get_ticks_msec() - int(_bench["start"])) / 1000.0
	if seconds < float(_args["bench"]):
		return
	var frames: int = int(_bench["frames"])
	var ticks: int = maxi(1, session.tick)
	print("BENCH %d frames in %.1f s (%.1f FPS), sim ticks %d" % [frames, seconds, frames / seconds, ticks])
	print("  _process  %.3f ms/frame   _physics_process %.3f ms/frame   worst frame %.1f ms" % [
		float(_bench["process"]) / frames, float(_bench["physics"]) / frames, float(_bench["worst"])])
	print("  bots %.3f ms/tick   session.step %.3f ms/tick" % [game.bot_usec / 1000.0 / ticks, game.sim_usec / 1000.0 / ticks])
	print("  particles %d  projectiles %d" % [world_view.effects.count(), session.projectiles.size()])
	get_tree().quit()


func _music_for_state() -> String:
	if (state == State.MATCH or state == State.CLIENT) and session.mode != null:
		match session.mode.phase:
			KFConquest.Phase.BUILD:
				return "music_build"
			KFConquest.Phase.WAR:
				if session.mode is KFTraining:
					return "music_build"
				return "music_siege" if session.mode is KFSiege else "music_battle"
			KFConquest.Phase.ENDED:
				return ""
	return "music_menu"


## Menu background: follow a living bot, switching when it dies.
func _attract_focus() -> KFPlayerSim:
	var focus: KFPlayerSim = session.player_by_id(focus_id)
	if focus == null or not focus.alive:
		for p: KFPlayerSim in session.players:
			if p.alive and p.cls != KFClasses.BUILDER:
				focus_id = p.id
				break
		focus = session.player_by_id(focus_id)
		world_view.focus_id = focus_id
	return focus


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if ui != null:
			ui.touch.cancel_all()
		if state == State.MATCH and not paused and OS.has_feature("mobile"):
			_on_overlay("pause")


## Scripted inputs for automated captures; never active in normal play.
## --crew=KIND: seat the human on the first own engine of that kind and wind it
## up (captures of siege engines at work).
func _crew_demo(human: KFPlayerSim, it: KFIntent) -> void:
	var kind: int = maxi(0, KFMachine.NAMES.find(String(_args["crew"])))
	for m: KFMachine in session.machines:
		if m.team != human.team or m.kind != kind:
			continue
		if session.tick == 10:
			human.pos = m.pos
		it.interact = session.tick == 12
		it.use_held = session.tick > 20 and fmod(session.tick, 160.0) < 150.0
		it.aim = Vector2(1.0, -0.85).normalized()
		it.move = Vector2.ZERO
		return


func _run_demo(intent: KFIntent) -> void:
	var demo: String = String(_args.get("demo", ""))
	var ground: int = floori(session.spawn.y / KFBlocks.TILE)
	match demo:
		"collapse":
			if session.tick == 30:
				session.remove_block(Vector2i(52, ground - 1))
				session.remove_block(Vector2i(53, ground - 1))
		"dig":
			intent.use_held = true
			intent.has_target = false
			intent.aim = Vector2(0.15, 1.0)
		"build":
			# Column 44 holds a tree on the default seed; the rest is in reach.
			if session.tick == 5:
				intent.select_slot = 1
			elif session.tick == 10:
				for y: int in range(ground - 1, ground - 5, -1):
					intent.line_cells.append(Vector2i(42, y))
				for x: int in range(43, 46):
					intent.line_cells.append(Vector2i(x, ground - 4))
			elif session.tick == 50:
				intent.select_slot = 4
			elif session.tick == 55:
				for y: int in range(ground - 1, ground - 5, -1):
					intent.line_cells.append(Vector2i(37, y))
			elif session.tick == 80:
				intent.select_slot = 3
			elif session.tick == 85:
				for x: int in range(38, 41):
					intent.line_cells.append(Vector2i(x, ground - 4))


## --record=DIR --seconds=N (use with Godot's --fixed-fps 30): saves every
## frame as a PNG for trailers; tools/make_clip.cmd turns them into an MP4.
func _record_frame() -> void:
	var dir: String = String(_args["record"])
	var index: int = _rec_index
	if index == 0:
		DirAccess.make_dir_recursive_absolute(dir)
	if index > int(float(_args.get("seconds", 20)) * 30.0):
		get_tree().quit()
		return
	_rec_index = index + 1
	if index < int(float(_args.get("skip", 0)) * 30.0):
		return
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png("%s/f_%05d.png" % [dir, index])


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var err: Error = image.save_png(path)
	print("capture %s -> %s" % [path, error_string(err)])
	get_tree().quit()


static func _parse_args() -> Dictionary:
	var out: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var body: String = arg.substr(2)
		var eq: int = body.find("=")
		if eq < 0:
			out[body] = true
		else:
			out[body.substr(0, eq)] = body.substr(eq + 1)
	return out
