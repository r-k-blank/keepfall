extends Node2D
## Playable Android-first foundation. Game rules live in the core data models;
## this controller supplies movement, presentation, commands and the first quest.

const WorldData = preload("res://game/core/world_state.gd")
const Generator = preload("res://game/core/world_generator.gd")
const Hydraulics = preload("res://game/core/hydraulics.gd")
const HUD = preload("res://game/ui/game_hud.gd")
const Backdrop = preload("res://game/render/pixel_background.gd")
const CharacterVisual = preload("res://game/render/character_visual.gd")
const CharacterAssets = preload("res://game/render/character_assets.gd")
const WorldArt = preload("res://game/render/world_art.gd")
const Roles = preload("res://game/core/character_roles.gd")
const EnemyDirector = preload("res://game/core/enemy_director.gd")
const CaveDetail = preload("res://game/render/cave_detail.gd")
const FortBackground = preload("res://game/render/fort_background.gd")
const SAVE_PATH: String = "user://world_v1.json"
const BODY: Vector2 = Vector2(18, 32)
const SPEED: float = 112.0
const GRAVITY: float = 650.0
const JUMP_SPEED: float = 220.0

var world: WorldData
var water: Hydraulics
var hud: HUD
var camera: Camera2D
var terrain: TileMapLayer
var cave_background: Polygon2D
var cave_detail: Node2D
var fort_background: Node2D
var backdrop: Node2D
var player: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var grounded: bool = false
var facing: float = 1.0
var health: int = 100
var target_cell: Vector2i = Vector2i.ZERO
var has_target: bool = false
var mode: String = "explore"
var selected_piece: int = 4
var save_path: String = SAVE_PATH
var quest: Dictionary = {"valve": false, "water": false, "build": false, "complete": false}
var collected: Array[int] = []
var explored_objectives: Array[String] = []
var enemies: Array[Dictionary] = []
var arrows: Array[Dictionary] = []
var _tileset: TileSet
var _water_clock: float = 0.0
var _hud_clock: float = 0.0
var _time: float = 0.0
var _action_clock: float = 0.0
var _hurt_clock: float = 0.0
var _jump_buffer: float = 0.0
var _coyote: float = 0.0
var _attack_clock: float = 0.0
var _platform_y: float = 464.0
var _capture_path: String = ""
var _capture_frames: int = 0
var _character_visual: CharacterVisual
var _world_art: WorldArt
var _jump_held: bool = false
var _jump_elapsed: float = 10.0
var _landing_clock: float = 0.0
var _work_clock: float = 0.0
var _run_phase: float = 0.0
var _movement_distance: float = 0.0
var _attack_pending: bool = false
var _attack_facing: float = 1.0
var _camera_look: float = 0.0
var _camera_position: Vector2 = Vector2.ZERO
var _effects: Array[Dictionary] = []
var role: String = "builder"
var stamina: float = 100.0
var arrow_count: int = 16
var _role_visuals: Dictionary = {}
var _bow_charging: bool = false
var _bow_charge: float = 0.0
var _bow_aim: Vector2 = Vector2.RIGHT
var _blocking: bool = false
var _repairing: bool = false
var _repair_clock: float = 0.0
var _attack_duration: float = 0.32
var _structure_hp: Dictionary = {}
var _previous_player: Vector2 = Vector2.ZERO
var _capture_timer: float = 0.0
var _climbing: bool = false
var _drop_held: bool = false
var _drop_support_y: float = INF
var _drop_clock: float = 0.0


func _ready() -> void:
	Engine.max_fps = 30 if OS.has_feature("mobile") else 60
	var cached_classes: int = 0
	for role_id: String in Roles.ORDER:
		var visual: CharacterVisual = CharacterVisual.new()
		var spec: Dictionary = CharacterAssets.sources(role_id)
		var base_atlas: Texture2D = load(spec["base"]) as Texture2D
		var motion_atlas: Texture2D = null
		var run_atlas: Texture2D = null
		if not str(spec["motion"]).is_empty():
			motion_atlas = load(spec["motion"]) as Texture2D
		if not str(spec["run"]).is_empty():
			run_atlas = load(spec["run"]) as Texture2D
		var cached: Resource = load(spec["cache"])
		var cache_ready: bool = visual.configure_cached(base_atlas, motion_atlas, cached, run_atlas)
		if cache_ready:
			cached_classes += 1
		else:
			visual.configure(base_atlas, 8, 3, role_id)
			if motion_atlas != null:
				visual.configure_motion(motion_atlas, 8, 3, spec["row_facing"])
			if run_atlas != null:
				visual.configure_run(run_atlas, 6, 2)
		_role_visuals[role_id] = visual
	_character_visual = _role_visuals["builder"]
	if OS.is_debug_build():
		print("Visual cache: %d/%d classes ready (%d ms)" % [cached_classes, Roles.ORDER.size(), Time.get_ticks_msec()])
	_world_art = WorldArt.new()
	_world_art.configure(load("res://game/assets/terrain-props-v2.png") as Texture2D)
	var background_layer: CanvasLayer = CanvasLayer.new()
	background_layer.layer = -10
	add_child(background_layer)
	backdrop = Backdrop.new()
	background_layer.add_child(backdrop)
	cave_background = Polygon2D.new()
	cave_background.color = Color("263b3b")
	cave_background.z_index = -2
	add_child(cave_background)
	cave_detail = CaveDetail.new()
	add_child(cave_detail)
	fort_background = FortBackground.new()
	add_child(fort_background)
	terrain = TileMapLayer.new()
	terrain.z_index = -1
	terrain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	terrain.show_behind_parent = true
	terrain.scale = Vector2.ONE * (16.0 / WorldArt.TILE_RESOLUTION)
	add_child(terrain)
	_tileset = _make_tileset()
	terrain.tile_set = _tileset
	terrain.scale = Vector2.ONE * (16.0 / float(_tileset.tile_size.x))
	camera = Camera2D.new()
	camera.zoom = Vector2(2, 2)
	camera.position = Vector2(320, 480)
	add_child(camera)
	var ui_layer: CanvasLayer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	hud = HUD.new()
	ui_layer.add_child(hud)
	hud.new_world.connect(start_world)
	hud.jump_requested.connect(_request_jump)
	hud.jump_released.connect(_release_jump)
	hud.drop_requested.connect(_request_drop)
	hud.drop_released.connect(_release_drop)
	hud.primary_requested.connect(primary_action)
	hud.primary_released.connect(_release_primary)
	hud.secondary_requested.connect(_secondary_pressed)
	hud.secondary_released.connect(_secondary_released)
	hud.class_changed.connect(_change_role)
	hud.aim_changed.connect(_aim_dragged)
	hud.interact_requested.connect(interact)
	hud.mode_changed.connect(_change_mode)
	hud.piece_changed.connect(_select_piece)
	hud.save_requested.connect(save_game)
	hud.load_requested.connect(load_game)
	hud.pause_requested.connect(toggle_pause)
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--play-test":
			start_world("MOARA-2026")
		elif argument.begins_with("--capture="):
			_capture_path = argument.trim_prefix("--capture=")
		elif argument == "--capture-puzzle" and world != null:
			player = Vector2(990, 464)
			water.set_valve(0, true)
			water.set_valve(1, true)
			for tick: int in range(24):
				water.tick()
			quest["valve"] = true
			_change_mode("build")
			target_cell = Vector2i(64, 29)
			_update_camera(true)
		elif argument == "--capture-mobile":
			hud.touch_profile = true
	if not _capture_path.is_empty() and world == null:
		start_world("MOARA-2026")
	queue_redraw()


func _notification(what: int) -> void:
	if not _capture_path.is_empty():
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(hud):
		toggle_pause()
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if world != null:
			save_game()
		get_tree().quit()
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if world != null and is_instance_valid(hud) and not hud.menu_visible:
			save_game()
			_cancel_drop_input()
			hud.show_menu()


func start_world(seed_text: String) -> void:
	world = Generator.generate(seed_text)
	water = Hydraulics.new()
	player = world.metadata["spawn"]
	_previous_player = player
	velocity = Vector2.ZERO
	health = 100
	stamina = 100.0
	arrow_count = 16
	_capture_timer = 0.0
	_structure_hp.clear()
	quest = {"valve": false, "water": false, "build": false, "complete": false}
	collected.clear()
	explored_objectives.clear()
	arrows.clear()
	has_target = false
	_water_clock = 0.0
	_hurt_clock = 0.0
	_jump_buffer = 0.0
	_coyote = 0.0
	_reset_motion()
	_platform_y = float(world.metadata["platform_rect"].position.y)
	_spawn_enemies()
	_refresh_terrain()
	_change_mode("explore")
	hud.hide_menu()
	_update_camera(true)
	_update_hud()
	_toast("Joystick: mers · Atinge lumea pentru țintă · Confirmă separat construirea" if OS.has_feature("mobile") else "A/D sau joystick: mers · Spațiu: salt · E: mecanism · B: construire")


func _physics_process(delta: float) -> void:
	if world == null or hud.menu_visible:
		return
	_previous_player = player
	_update_drop_passage(delta)
	_time += delta
	_action_clock = maxf(0.0, _action_clock - delta)
	_hurt_clock = maxf(0.0, _hurt_clock - delta)
	_attack_clock = maxf(0.0, _attack_clock - delta)
	_landing_clock = maxf(0.0, _landing_clock - delta)
	_work_clock = maxf(0.0, _work_clock - delta)
	_jump_elapsed += delta
	var impact_remaining: float = _attack_duration - float(Roles.stats(role)["impact"])
	if _attack_pending and _attack_clock <= impact_remaining:
		_attack_pending = false
		_apply_melee_hit()
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	_coyote = maxf(0.0, _coyote - delta)
	_water_clock += delta
	stamina = minf(100.0, stamina + (8.0 if _blocking else 23.0) * delta)
	if _bow_charging:
		_bow_charge = minf(0.85, _bow_charge + delta)
	_repair_clock = maxf(0.0, _repair_clock - delta)
	if _repairing and _repair_clock <= 0.0:
		_repair_selected()
		_repair_clock = 0.4
	while _water_clock >= 0.2:
		_water_clock -= 0.2
		water.tick()
	var old_platform_y: float = _platform_y
	var base_platform: Rect2 = world.metadata["platform_rect"]
	var target_platform_y: float = lerpf(base_platform.position.y, float(world.metadata["platform_top_y"]), water.platform_ratio)
	_platform_y = move_toward(_platform_y, target_platform_y, 28.0 * delta)
	if absf(player.y + BODY.y * 0.5 - old_platform_y) < 3.0 and player.x > base_platform.position.x - 8 and player.x < base_platform.end.x + 8:
		player.y += _platform_y - old_platform_y
	var movement: float = hud.touch_move
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		movement -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		movement += 1.0
	movement = clampf(movement, -1.0, 1.0)
	var acceleration: float = 900.0 if grounded else 550.0
	if absf(movement) < 0.1 and grounded:
		acceleration = 1100.0
	var role_speed: float = float(Roles.stats(role)["speed"])
	if _blocking:
		role_speed *= 0.48
	elif _bow_charging:
		role_speed *= 0.65
	velocity.x = move_toward(velocity.x, movement * role_speed, acceleration * delta)
	if absf(movement) > 0.1 and not _blocking and not _bow_charging:
		facing = signf(movement)
	var on_ladder: bool = _on_ladder()
	var climb_axis: float = 0.0
	if on_ladder:
		if _jump_held or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			climb_axis = -1.0
		elif _drop_held:
			climb_axis = 1.0
	if _drop_clock > 0.0:
		climb_axis = 0.0
	_climbing = not is_zero_approx(climb_axis)
	if grounded:
		_coyote = 0.1
	if _jump_buffer > 0.0 and _coyote > 0.0 and not _climbing:
		velocity.y = -JUMP_SPEED
		_jump_buffer = 0.0
		_coyote = 0.0
		grounded = false
		_jump_elapsed = 0.0
	if not _jump_held and _jump_elapsed >= 0.055 and velocity.y < -135.0:
		velocity.y = -135.0
	if _climbing:
		velocity.y = climb_axis * 72.0
	else:
		velocity.y = minf(velocity.y + GRAVITY * delta, 400.0)
	var was_grounded: bool = grounded
	var falling_speed: float = velocity.y
	var moved: Dictionary = _move_body(player, velocity, delta, _climbing, _drop_support_y)
	player = moved["position"]
	_update_drop_passage(0.0)
	if bool(moved["grounded"]):
		_movement_distance += absf(player.x - _previous_player.x)
	if grounded:
		var careful_step: bool = _blocking or _bow_charging or (role == "archer" and _attack_clock > 0)
		_run_phase += absf(player.x - _previous_player.x) * (0.125 if role == "builder" else (8.0 / 32.0 if careful_step else 8.0 / 48.0))
	velocity = moved["velocity"]
	grounded = bool(moved["grounded"])
	if grounded and not was_grounded and falling_speed > 100.0:
		_landing_clock = 0.14
		_spawn_dust(player + Vector2(0, 16), 5, Color("bfa576"))
	if player.y > world.height * WorldData.TILE - 24:
		_respawn()
	_update_enemies(delta)
	_update_quest(delta)
	_update_camera(false, delta)
	_update_effects(delta)
	_hud_clock += delta
	if _hud_clock >= 0.1:
		_hud_clock = 0.0
		_update_hud()
	queue_redraw()
	if not _capture_path.is_empty():
		_capture_frames += 1
		if _capture_frames == 12:
			_capture.call_deferred()


func _process(_delta: float) -> void:
	if world != null and hud != null and not hud.menu_visible:
		queue_redraw()


func _change_role(value: String) -> void:
	if not Roles.valid(value):
		return
	_bow_charging = false
	_blocking = false
	_repairing = false
	_climbing = false
	_cancel_drop_input()
	_attack_pending = false
	_attack_clock = 0.0
	role = value
	_movement_distance = 0.0
	_bow_aim = Vector2(facing, -0.04).normalized()
	if hud != null:
		hud.reset_touch()
		hud.set_role(role)
	_change_mode("explore")
	_toast(str(Roles.stats(role)["name"]) + " · " + _role_hint())


func _role_hint() -> String:
	var mobile: bool = OS.has_feature("mobile")
	if role == "sword":
		return "Atacă cu sabia · ține SCUT pentru apărare" if mobile else "Atacă cu sabia · ține SCUT / Shift pentru apărare"
	if role == "archer":
		return ("Ține ARC, glisează și eliberează · săgeți " if mobile else "Ține ARC / F, țintește și eliberează · săgeți ") + str(arrow_count)
	return "Construiește, sapă și repară · clasa se schimbă sus" if mobile else "Construiește, sapă și repară · Tab schimbă rolul"


func _request_jump() -> void:
	_jump_buffer = 0.14
	_jump_held = true


func _release_jump() -> void:
	_jump_held = false


func can_drop() -> bool:
	return is_finite(_droppable_support_y())


func _droppable_support_y() -> float:
	if world == null or not grounded or velocity.y < -0.1 or _drop_clock > 0.0:
		return INF
	var feet: float = player.y + BODY.y * 0.5
	var row: int = roundi(feet / WorldData.TILE)
	if absf(feet - row * WorldData.TILE) > 0.12:
		return INF
	var foot_probe: Rect2 = Rect2(player.x - BODY.x * 0.5, feet - 0.01, BODY.x, 0.12)
	if foot_probe.intersects(_platform_rect()) or (not water.gate_open and foot_probe.intersects(_gate_rect())):
		return INF
	var supported: bool = false
	for x: int in range(floori(foot_probe.position.x / 16), floori((foot_probe.end.x - 0.01) / 16) + 1):
		var kind: int = world.get_cell(Vector2i(x, row))
		if kind == WorldData.Cell.PLATFORM:
			supported = true
		elif kind not in [WorldData.Cell.AIR, WorldData.Cell.LADDER]:
			return INF
	return row * 16.0 if supported else INF


func _request_drop() -> bool:
	if world == null or hud.menu_visible:
		return false
	var support: float = _droppable_support_y()
	if not is_finite(support) and not _on_ladder():
		return false
	_drop_held = true
	_jump_held = false
	_jump_buffer = 0.0
	_coyote = 0.0
	if is_finite(support):
		_drop_support_y = support
		_drop_clock = 0.35
		_climbing = false
		grounded = false
		velocity.y = maxf(45.0, velocity.y)
	return true


func _release_drop() -> void:
	_drop_held = false
	if hud != null and hud.releasing_canceled:
		_cancel_drop_input()


func _cancel_drop_input() -> void:
	_drop_held = false
	_drop_support_y = INF
	_drop_clock = 0.0


func _update_drop_passage(delta: float) -> void:
	if _drop_clock <= 0.0:
		return
	_drop_clock = maxf(0.0, _drop_clock - delta)
	if player.y + BODY.y * 0.5 > _drop_support_y + 0.1 or _drop_clock <= 0.0:
		_drop_support_y = INF
		_drop_clock = 0.0


func _reset_motion() -> void:
	_action_clock = 0.0
	_jump_buffer = 0.0
	_coyote = 0.0
	_jump_held = false
	_jump_elapsed = 10.0
	_landing_clock = 0.0
	_work_clock = 0.0
	_run_phase = 0.0
	_movement_distance = 0.0
	_attack_clock = 0.0
	_attack_pending = false
	_effects.clear()
	_bow_charging = false
	_bow_charge = 0.0
	_blocking = false
	_repairing = false
	_climbing = false
	_drop_held = false
	_drop_support_y = INF
	_drop_clock = 0.0


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if not event.pressed:
		if event.physical_keycode in [KEY_SPACE, KEY_W, KEY_UP]:
			_release_jump()
		if event.physical_keycode == KEY_F:
			_release_primary()
		if event.physical_keycode == KEY_SHIFT:
			_secondary_released()
		if event.physical_keycode in [KEY_S, KEY_DOWN]:
			_release_drop()
		return
	if event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE:
		toggle_pause()
		return
	if world == null or hud.menu_visible:
		return
	match event.physical_keycode:
		KEY_TAB:
			_change_role(Roles.ORDER[(Roles.ORDER.find(role) + 1) % Roles.ORDER.size()])
		KEY_SHIFT:
			_secondary_pressed()
		KEY_SPACE, KEY_W, KEY_UP:
			_request_jump()
		KEY_S, KEY_DOWN:
			_request_drop()
		KEY_E:
			interact()
		KEY_Q:
			_interact_valve(1)
		KEY_B:
			_change_mode("build" if mode != "build" else "explore")
		KEY_X:
			_change_mode("dig" if mode != "dig" else "explore")
		KEY_F:
			primary_action()
		KEY_1, KEY_2, KEY_3, KEY_4:
			var pieces: Array[int] = [4, 5, 6, 7]
			_select_piece(pieces[int(event.physical_keycode - KEY_1)])
		KEY_F5:
			save_game()
		KEY_F9:
			load_game()


func _unhandled_input(event: InputEvent) -> void:
	if world == null or hud.menu_visible:
		return
	var screen_point: Vector2
	var should_target: bool = false
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if role == "sword" and mode == "explore":
				_secondary_pressed()
			else:
				primary_action()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			screen_point = event.position
			should_target = true
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_release_primary()
		_secondary_released()
		return
	elif event is InputEventMouseMotion and (role == "archer" or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		screen_point = event.position
		should_target = true
	elif event is InputEventScreenTouch and event.pressed:
		screen_point = event.position
		should_target = true
	elif event is InputEventScreenDrag:
		screen_point = event.position
		should_target = true
	if should_target:
		var world_point: Vector2 = get_canvas_transform().affine_inverse() * screen_point
		if role == "archer":
			if player.distance_to(world_point) > 8:
				_bow_aim = (world_point - player).normalized()
			return
		target_cell = Vector2i(floori(world_point.x / WorldData.TILE), floori(world_point.y / WorldData.TILE))
		has_target = true
		queue_redraw()
		_update_hud()


func _change_mode(value: String) -> void:
	if value not in ["explore", "build", "dig"]:
		return
	if role != "builder" and value != "explore":
		_toast("Construirea și săparea aparțin constructorului. Tab schimbă rolul.")
		return
	mode = value
	if hud != null:
		hud.set_mode(value)
	if world != null and not has_target:
		target_cell = Vector2i(floori(player.x / 16.0) + int(facing) * 2, floori((player.y + 12) / 16.0))
		has_target = true
	_update_hud()


func _select_piece(kind: int) -> void:
	if kind in [4, 5, 6, 7]:
		selected_piece = kind
		_change_mode("build")


func primary_action() -> void:
	if world == null or hud.menu_visible or _action_clock > 0.0:
		return
	if role == "archer" and _bow_charging:
		return
	_action_clock = 0.16
	if mode == "explore":
		if role == "archer":
			if arrow_count <= 0:
				_toast("Fără săgeți · caută provizii sau schimbă rolul")
				return
			_bow_charging = true
			_bow_charge = 0.0
			return
		_attack_duration = float(Roles.stats(role)["duration"])
		_action_clock = _attack_duration
		_attack_clock = _attack_duration
		_attack_facing = facing
		_attack_pending = true
		return
	if not has_target:
		_toast("Atinge o celulă din lume, apoi confirmă acțiunea.")
		return
	var result: Dictionary
	if mode == "build":
		result = _placement_result(true)
	else:
		result = world.remove_cell(target_cell, _body_rect(player))
	if bool(result.get("valid", false)):
		_work_clock = 0.32
		_spawn_dust(Vector2(target_cell * 16) + Vector2(8, 8), 4, Color("c7a476"))
		if mode == "build":
			quest["build"] = true
		if mode == "build":
			_structure_hp[target_cell] = _max_structure_hp(selected_piece)
		else:
			_structure_hp.erase(target_cell)
		_sync_cell(target_cell)
		_toast("Piesă construită" if mode == "build" else "Bloc îndepărtat")
	else:
		_toast(str(result.get("reason", "Acțiune imposibilă")))
	_update_hud()


func _apply_melee_hit() -> void:
	var reach: float = float(Roles.stats(role)["reach"])
	var hit: bool = false
	for enemy: Dictionary in enemies:
		var distance: Vector2 = enemy["position"] - player
		if int(enemy["health"]) > 0 and distance.length() < reach and distance.x * _attack_facing > -8.0 and _line_clear(player, enemy["position"]):
			enemy["health"] = int(enemy["health"]) - int(Roles.stats(role)["damage"])
			enemy["flash"] = 0.15
			hit = true
			_spawn_dust(enemy["position"], 6, Color("f0ce84"))
	if not hit:
		var cell: Vector2i = Vector2i(floori((player.x + _attack_facing * 23.0) / 16.0), floori(player.y / 16.0))
		_damage_structure(cell, int(Roles.stats(role)["damage"]))


func _release_primary() -> void:
	if role != "archer" or not _bow_charging:
		return
	_bow_charging = false
	if hud.menu_visible or hud.releasing_canceled:
		_bow_charge = 0.0
		return
	if world == null or arrow_count <= 0:
		return
	var power: float = clampf(_bow_charge / 0.85, 0.0, 1.0)
	_add_projectile(player + Vector2(_bow_aim.x * 12, -5), _bow_aim * lerpf(220.0, 360.0, power), "player", 2 if power >= 0.55 else 1)
	arrow_count -= 1
	_attack_duration = 0.20
	_attack_clock = 0.20
	_attack_pending = false
	_action_clock = 0.42
	_update_hud()


func _aim_dragged(screen_point: Vector2) -> void:
	if role == "archer":
		var direction: Vector2 = screen_point - hud._primary_center()
		if direction.length() > 12.0:
			_bow_aim = direction.normalized()
			if absf(_bow_aim.x) > 0.1:
				facing = signf(_bow_aim.x)


func _secondary_pressed() -> void:
	if world == null or hud.menu_visible:
		return
	if role == "sword" and stamina >= 15:
		_blocking = true
	elif role == "builder":
		_repairing = true
		_repair_clock = 0.0


func _secondary_released() -> void:
	_blocking = false
	_repairing = false


func _max_structure_hp(kind: int) -> int:
	return int({4: 4, 5: 2, 6: 2, 7: 6}.get(kind, 0))


func _damage_structure(cell: Vector2i, amount: int) -> bool:
	var kind: int = world.get_cell(cell)
	if kind not in [4, 5, 6, 7] or world.is_reserved(cell):
		return false
	var remaining: int = int(_structure_hp.get(cell, _max_structure_hp(kind))) - amount
	if remaining <= 0:
		world.set_cell(cell, 0)
		_structure_hp.erase(cell)
		_sync_cell(cell)
		_spawn_dust(Vector2(cell * 16) + Vector2(8, 8), 5, Color("bf9865"))
	else:
		_structure_hp[cell] = remaining
	return true


func _repair_selected() -> void:
	if role != "builder" or not has_target:
		return
	var center: Vector2 = Vector2(target_cell * 16) + Vector2(8, 8)
	var kind: int = world.get_cell(target_cell)
	var maximum: int = _max_structure_hp(kind)
	if maximum <= 0 or player.distance_to(center) > 96 or int(world.inventory["wood"]) <= 0:
		return
	var current: int = int(_structure_hp.get(target_cell, maximum))
	if current < maximum:
		_structure_hp[target_cell] = current + 1
		world.inventory["wood"] = int(world.inventory["wood"]) - 1
		_work_clock = 0.32
		_spawn_dust(center, 2, Color("d3c28b"))


func _enemy_strike_structure(enemy: Dictionary) -> void:
	var position: Vector2 = enemy["position"]
	var cell: Vector2i = Vector2i(floori((position.x + float(enemy.get("facing", -1)) * 19) / 16), floori(position.y / 16))
	_damage_structure(cell, 2 if str(enemy["kind"]) == "sword" else 1)


func _enemy_engineering(enemy: Dictionary) -> void:
	if int(enemy.get("wood", 0)) <= 0:
		return
	var position: Vector2 = enemy["position"]
	# Repair nearby timber before spending the remaining private supplies.
	for cell: Vector2i in _structure_hp:
		var kind: int = world.get_cell(cell)
		var maximum: int = _max_structure_hp(kind)
		if maximum > 0 and int(_structure_hp[cell]) < maximum and position.distance_to(Vector2(cell * 16) + Vector2(8, 8)) < 70:
			_structure_hp[cell] = int(_structure_hp[cell]) + 1
			enemy["wood"] = int(enemy["wood"]) - 1
			enemy["attack_clock"] = 0.32
			return
	if int(enemy.get("build_count", 0)) >= 2 or int(enemy["wood"]) < 6:
		return
	for distance: int in [2, 3, -2]:
		var cell: Vector2i = Vector2i(floori(position.x / 16) - distance, floori((position.y + 12) / 16))
		var rect: Rect2 = Rect2(Vector2(cell * 16), Vector2(16, 16))
		if not world.in_bounds(cell) or world.get_cell(cell) != 0 or not world.is_solid(cell + Vector2i.DOWN) or world.is_reserved(cell) or world.is_hydraulic(cell):
			continue
		var occupied: bool = rect.intersects(_body_rect(player))
		for actor: Dictionary in enemies:
			if int(actor["health"]) > 0 and rect.intersects(_body_rect(actor["position"])):
				occupied = true
		if occupied:
			continue
		world.set_cell(cell, 7)
		_structure_hp[cell] = _max_structure_hp(7)
		enemy["wood"] = int(enemy["wood"]) - 6
		enemy["build_count"] = int(enemy.get("build_count", 0)) + 1
		enemy["attack_clock"] = 0.32
		_sync_cell(cell)
		return


func _spawn_dust(point: Vector2, count: int, color: Color) -> void:
	for index: int in range(count):
		if _effects.size() >= 36:
			break
		var phase: float = float(index) * 2.4 + _time
		_effects.append({"position": point, "velocity": Vector2(sin(phase) * 24.0, -12.0 - index * 4.0), "life": 0.35, "color": color, "size": 1.0 + index % 2})


func _update_effects(delta: float) -> void:
	for index: int in range(_effects.size() - 1, -1, -1):
		var effect: Dictionary = _effects[index]
		effect["life"] = float(effect["life"]) - delta
		if float(effect["life"]) <= 0.0:
			_effects.remove_at(index)
			continue
		effect["position"] = Vector2(effect["position"]) + Vector2(effect["velocity"]) * delta
		effect["velocity"] = Vector2(effect["velocity"]) + Vector2(0, 65) * delta


func _placement_result(commit: bool = false) -> Dictionary:
	if role != "builder":
		return {"valid": false, "reason": "Alege constructorul pentru construire", "cost": {}}
	var result: Dictionary = world.placement(target_cell, selected_piece, _body_rect(player))
	if not bool(result["valid"]):
		return result
	var tile_rect: Rect2 = Rect2(Vector2(target_cell * WorldData.TILE), Vector2(16, 16))
	for enemy: Dictionary in enemies:
		if int(enemy["health"]) > 0 and tile_rect.intersects(_body_rect(enemy["position"])):
			result["valid"] = false
			result["reason"] = "Loc ocupat de un paznic"
			return result
	return world.placement(target_cell, selected_piece, _body_rect(player), true) if commit else result


func _valve_positions() -> Array[Vector2]:
	var origin: Vector2 = world.metadata["valve_position"]
	return [origin, origin + Vector2(48, 0)]


func interact() -> void:
	if world == null or hud.menu_visible:
		return
	var positions: Array[Vector2] = _valve_positions()
	var nearest: int = -1
	var distance: float = 48.0
	for index: int in range(positions.size()):
		var candidate: float = player.distance_to(positions[index])
		if candidate < distance:
			distance = candidate
			nearest = index
	if nearest >= 0:
		_interact_valve(nearest)
		return
	for index: int in range(3):
		if index not in collected and player.distance_to(_crate_position(index)) < 40.0:
			collected.append(index)
			world.inventory["wood"] = int(world.inventory["wood"]) + 16
			world.inventory["stone"] = int(world.inventory["stone"]) + 4
			arrow_count = mini(999, arrow_count + 8)
			_toast("Provizii: +16 lemn, +4 piatră, +8 săgeți")
			_update_hud()
			return
	_toast("Apropie-te de o vană sau de o ladă de provizii.")


func _interact_valve(index: int) -> void:
	if world == null or hud.menu_visible or index < 0 or index > 1:
		return
	if player.distance_to(_valve_positions()[index]) > 64.0:
		_toast("Vana este prea departe")
		return
	var opened: bool = water.toggle_valve(index)
	quest["valve"] = true
	_toast(("Roata morii" if index == 0 else "Platforma cu flotor") + (": alimentare pornită" if opened else ": alimentare oprită"))
	_update_hud()


func _body_rect(center: Vector2) -> Rect2:
	return Rect2(center - BODY * 0.5, BODY)


func _blocked(rect: Rect2, vertical_down: bool, previous_bottom: float, ignore_platforms: bool = false, ignored_support_y: float = INF) -> bool:
	var first: Vector2i = Vector2i(floori(rect.position.x / 16.0), floori(rect.position.y / 16.0))
	var last: Vector2i = Vector2i(floori((rect.end.x - 0.01) / 16.0), floori((rect.end.y - 0.01) / 16.0))
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var kind: int = world.get_cell(Vector2i(x, y))
			if kind == WorldData.Cell.PLATFORM:
				if not ignore_platforms and not is_equal_approx(y * 16.0, ignored_support_y) and vertical_down and previous_bottom <= y * 16.0 + 0.01:
					return true
			elif kind != WorldData.Cell.AIR and kind != WorldData.Cell.LADDER:
				return true
	if not water.gate_open and rect.intersects(_gate_rect()):
		return true
	var floating: Rect2 = _platform_rect()
	if vertical_down and previous_bottom <= floating.position.y + 2.0 and rect.intersects(floating):
		return true
	return false


func _move_body(position_in: Vector2, velocity_in: Vector2, delta: float, ignore_platforms: bool = false, ignored_support_y: float = INF) -> Dictionary:
	var position_out: Vector2 = position_in
	var velocity_out: Vector2 = velocity_in
	var on_ground: bool = false
	for axis: int in range(2):
		var amount: float = velocity_out[axis] * delta
		var steps: int = maxi(1, ceili(absf(amount)))
		var increment: float = amount / steps
		for step: int in range(steps):
			var candidate: Vector2 = position_out
			candidate[axis] += increment
			if _blocked(_body_rect(candidate), axis == 1 and increment >= 0.0, position_out.y + BODY.y * 0.5, ignore_platforms, ignored_support_y):
				velocity_out[axis] = 0.0
				if axis == 1 and increment >= 0.0:
					on_ground = true
					var contact: float = _floor_contact(_body_rect(candidate), position_out.y + BODY.y * 0.5, ignore_platforms, ignored_support_y)
					if is_finite(contact):
						position_out.y = contact - BODY.y * 0.5
				break
			position_out = candidate
	return {"position": position_out, "velocity": velocity_out, "grounded": on_ground}


func _floor_contact(rect: Rect2, previous_bottom: float, ignore_platforms: bool = false, ignored_support_y: float = INF) -> float:
	var contact: float = INF
	var row: int = floori((rect.end.y - 0.001) / 16.0)
	for x: int in range(floori(rect.position.x / 16.0), floori((rect.end.x - 0.001) / 16.0) + 1):
		var kind: int = world.get_cell(Vector2i(x, row))
		var ignored: bool = kind == WorldData.Cell.PLATFORM and (ignore_platforms or is_equal_approx(row * 16.0, ignored_support_y))
		if not ignored and world.is_solid(Vector2i(x, row)) and row * 16.0 >= previous_bottom - 0.1:
			contact = minf(contact, row * 16.0)
	var floating: Rect2 = _platform_rect()
	if previous_bottom <= floating.position.y + 2.0 and rect.intersects(floating):
		contact = minf(contact, floating.position.y)
	var gate: Rect2 = _gate_rect()
	if not water.gate_open and previous_bottom <= gate.position.y + 0.1 and rect.intersects(gate):
		contact = minf(contact, gate.position.y)
	return contact


func _on_ladder() -> bool:
	var center: Vector2i = Vector2i(floori(player.x / 16.0), floori(player.y / 16.0))
	return world.get_cell(center) == WorldData.Cell.LADDER or world.get_cell(center + Vector2i.DOWN) == WorldData.Cell.LADDER


func _gate_rect() -> Rect2:
	return Rect2(Vector2(world.metadata["gate_cell"] * 16), Vector2(16, 48))


func _platform_rect() -> Rect2:
	var rect: Rect2 = world.metadata["platform_rect"]
	rect.position.y = _platform_y
	return rect


func _crate_position(index: int) -> Vector2:
	var positions: Array = world.metadata.get("crate_positions", [])
	if index < positions.size() and positions[index] is Vector2:
		return positions[index]
	return Vector2([344.0, 976.0, 1560.0][index], 468.0)


func _spawn_enemies() -> void:
	enemies.clear()
	var spawns: Array = world.metadata.get("enemy_spawns", [
		{"position": Vector2(1384, 464), "kind": "sword"},
		{"position": Vector2(1608, 464), "kind": "archer"},
		{"position": Vector2(1680, 464), "kind": "builder"}])
	for spawn: Dictionary in spawns:
		var kind: String = Roles.canonical(str(spawn.get("kind", "sword")))
		var enemy: Dictionary = {"position": spawn["position"], "velocity": Vector2.ZERO,
			"health": Roles.stats(kind)["enemy_health"], "kind": kind, "cooldown": 0.5, "flash": 0.0}
		for key: String in ["patrol_left", "patrol_right"]:
			if spawn.has(key):
				enemy[key] = spawn[key]
		EnemyDirector._ensure(enemy)
		enemies.append(enemy)


func _update_enemies(delta: float) -> void:
	EnemyDirector.update(self, delta)
	_update_projectiles(delta)


func _add_projectile(position: Vector2, shot_velocity: Vector2, owner: String, damage: int) -> void:
	if arrows.size() < 24:
		arrows.append({"position": position, "velocity": shot_velocity, "life": 3.0, "owner": owner, "damage": damage})


func _line_clear(from: Vector2, to: Vector2) -> bool:
	if world == null:
		return false
	var steps: int = maxi(1, ceili(from.distance_to(to) / 4.0))
	for step: int in range(1, steps):
		var point: Vector2 = from.lerp(to, float(step) / steps)
		var cell: Vector2i = Vector2i(floori(point.x / 16.0), floori(point.y / 16.0))
		if world.is_solid(cell) or (not water.gate_open and _gate_rect().has_point(point)):
			return false
	return true


func _update_projectiles(delta: float) -> void:
	for index: int in range(arrows.size() - 1, -1, -1):
		var arrow: Dictionary = arrows[index]
		arrow["life"] = float(arrow["life"]) - delta
		arrow["velocity"] = Vector2(arrow["velocity"]) + Vector2(0, 150) * delta
		var start: Vector2 = arrow["position"]
		var finish: Vector2 = start + Vector2(arrow["velocity"]) * delta
		var steps: int = maxi(1, ceili(start.distance_to(finish) / 4.0))
		var hit: bool = false
		for step: int in range(1, steps + 1):
			var point: Vector2 = start.lerp(finish, float(step) / steps)
			var cell: Vector2i = Vector2i(floori(point.x / 16), floori(point.y / 16))
			if world.is_solid(cell) or (not water.gate_open and _gate_rect().has_point(point)):
				_damage_structure(cell, 1)
				hit = true
			elif str(arrow.get("owner", "enemy")) == "player":
				for enemy: Dictionary in enemies:
					if int(enemy["health"]) > 0 and _body_rect(enemy["position"]).has_point(point):
						enemy["health"] = int(enemy["health"]) - int(arrow.get("damage", 1))
						enemy["flash"] = 0.18
						_spawn_dust(point, 4, Color("eacb8a"))
						hit = true
						break
			elif _body_rect(player).has_point(point):
				_damage(int(arrow.get("damage", 8)), point - Vector2(arrow["velocity"]).normalized() * 25.0)
				hit = true
			if hit:
				break
		arrow["position"] = finish
		if hit or float(arrow["life"]) <= 0:
			arrows.remove_at(index)


func _damage(amount: int, source: Vector2 = Vector2(INF, INF)) -> void:
	if _hurt_clock > 0.0 or bool(quest["complete"]):
		return
	if role == "sword" and _blocking and _attack_clock <= 0.0 and stamina >= 15 and is_finite(source.x) and (source.x - player.x) * facing >= -3.0:
		amount = maxi(1, ceili(amount * 0.22))
		stamina = maxf(0.0, stamina - 18.0)
		_spawn_dust(player + Vector2(facing * 14, -5), 5, Color("b5d6df"))
		if stamina < 15:
			_blocking = false
	health -= amount
	_hurt_clock = 0.7
	if health <= 0:
		_respawn()


func _respawn() -> void:
	player = world.metadata["spawn"]
	_previous_player = player
	velocity = Vector2.ZERO
	health = 100
	arrows.clear()
	_reset_motion()
	_hurt_clock = 1.0
	_update_camera(true)
	_toast("Înapoi la tabără. Lumea și mecanismele au rămas în starea lor.")


func _update_quest(delta: float = 1.0 / 60.0) -> void:
	_update_expedition()
	if player.distance_to(_valve_positions()[0]) < 70.0:
		quest["valve"] = true
	if water.gate_open or water.platform_ratio >= 0.9:
		quest["water"] = true
	var goal: Vector2 = world.metadata["goal"]
	if not bool(quest["complete"]):
		var threatened: bool = false
		for enemy: Dictionary in enemies:
			if int(enemy["health"]) > 0 and Vector2(enemy["position"]).distance_to(goal) < 130.0:
				threatened = true
		_capture_timer = minf(2.0, _capture_timer + delta) if player.distance_to(goal) < 36.0 and not threatened else 0.0
		if _capture_timer >= 2.0:
			quest["complete"] = true
			_toast("Avanpost recuperat! Poți continua să construiești sau să încerci alt seed.")
			save_game()


func _objective() -> String:
	var objectives: Array = _expedition_objectives()
	if objectives.is_empty():
		return _primary_objective()
	var progress: String = "EXP %d/%d · " % [explored_objectives.size(), objectives.size()]
	return progress + ("AVANPOST RECUPERAT · " + _expedition_hint() if bool(quest["complete"]) else _primary_objective())


func _primary_objective() -> String:
	if bool(quest["complete"]):
		return "AVANPOST RECUPERAT · Explorează și încearcă o altă soluție."
	if not bool(quest["valve"]):
		return "Poarta Morii · Urmează drumul spre vanele de cupru →"
	if not bool(quest["water"]):
		return "Alimentează roata sau flotorul. E: vana apropiată · Q: flotor."
	var guards: int = 0
	for enemy: Dictionary in enemies:
		if int(enemy["health"]) > 0:
			guards += 1
	return "Recuperează avanpostul · paznici " + str(guards) + (" · ocupare " + str(roundi(_capture_timer * 50)) + "%" if _capture_timer > 0 else " →")


func _expedition_objectives(source: WorldData = null) -> Array:
	var data: WorldData = world if source == null else source
	if data == null:
		return []
	var expedition: Variant = data.metadata.get("expedition", {})
	if not expedition is Dictionary:
		return []
	var objectives: Variant = expedition.get("objectives", [])
	return objectives if objectives is Array else []


func _update_expedition() -> void:
	for objective: Dictionary in _expedition_objectives():
		var id: String = str(objective["id"])
		if id not in explored_objectives and player.distance_to(objective["position"]) <= 28.0:
			explored_objectives.append(id)
			_toast("Expediție: " + str(objective["title"]) + " · %d/%d" % [explored_objectives.size(), _expedition_objectives().size()])


func _expedition_hint() -> String:
	var nearest: Dictionary = {}
	var distance: float = INF
	for objective: Dictionary in _expedition_objectives():
		if str(objective["id"]) in explored_objectives:
			continue
		var candidate: float = player.distance_to(objective["position"])
		if candidate < distance:
			distance = candidate
			nearest = objective
	if nearest.is_empty():
		return "EXPEDIȚIE ÎNCHEIATĂ · Creasta și arhiva au fost cercetate."
	var offset: Vector2 = Vector2(nearest["position"]) - player
	var direction: String = "→" if offset.x >= 0.0 else "←"
	if absf(offset.y) > absf(offset.x) * 0.75:
		direction = "↓" if offset.y > 0.0 else "↑"
	return "Opțional: " + str(nearest["title"]) + " " + direction


func _can_interact() -> bool:
	for point: Vector2 in _valve_positions():
		if player.distance_to(point) < 48:
			return true
	for index: int in range(3):
		if index not in collected and player.distance_to(_crate_position(index)) < 40:
			return true
	return false


func _update_hud() -> void:
	if hud == null or world == null:
		return
	var reason: String = "Atinge lumea pentru țintă, apoi confirmă cu butonul mare / F."
	if mode == "build" and has_target:
		var preview: Dictionary = _placement_result()
		var cost: Dictionary = preview["cost"]
		reason = str(preview["reason"]) + " · " + str(cost.get("wood", 0)) + " lemn / " + str(cost.get("stone", 0)) + " piatră"
	elif mode == "dig":
		reason = str(world.removal_preview(target_cell, _body_rect(player))["reason"]) if has_target else "Alege un bloc la cel mult 2½ blocuri de personaj."
	hud.set_status({"wood": world.inventory["wood"], "stone": world.inventory["stone"], "health": health,
		"seed": world.metadata["seed"], "objective": _objective(), "mode": mode,
		"placement_reason": reason if mode != "explore" else "",
		"gate_progress": water.gate_progress, "selected_piece": selected_piece,
		"can_interact": _can_interact(), "interact_label": _interaction_label(),
		"role": role, "stamina": stamina, "arrow_charge": _bow_charge / 0.85 if _bow_charging else 0.0,
		"jump_label": "URCĂ" if _on_ladder() else "SARI",
		"can_drop": can_drop(), "can_descend": _on_ladder(),
		"class_hint": _expedition_hint() if mode == "explore" and not _expedition_objectives().is_empty() else _role_hint()})


func _interaction_label() -> String:
	for point: Vector2 in _valve_positions():
		if player.distance_to(point) < 48:
			return "VANĂ"
	return "PROVIZII"


func _toast(message: String) -> void:
	if hud != null:
		hud.set_status({"message": message})


func _update_camera(immediate: bool, delta: float = 1.0 / 60.0) -> void:
	var half_size: Vector2 = get_viewport_rect().size / camera.zoom * 0.5
	var look_target: float = clampf(velocity.x / SPEED, -1.0, 1.0) * 76.0
	_camera_look = look_target if immediate else lerpf(_camera_look, look_target, 1.0 - exp(-8.0 * delta))
	var destination: Vector2 = Vector2(player.x + _camera_look, _camera_position.y)
	# Keep the playable surface below the information strip, leaving room to
	# read roofs and ledges before entering a tower.
	var tracked_y: float = player.y - 32.0
	if immediate:
		destination.y = tracked_y
	elif tracked_y < _camera_position.y - 50.0:
		destination.y = tracked_y + 50.0
	elif tracked_y > _camera_position.y + 25.0:
		destination.y = tracked_y - 25.0
	elif grounded:
		destination.y = lerpf(_camera_position.y, tracked_y, 1.0 - exp(-3.0 * delta))
	destination.x = clampf(destination.x, half_size.x, world.width * 16 - half_size.x)
	destination.y = clampf(destination.y, half_size.y, world.height * 16 - half_size.y)
	_camera_position = destination if immediate else _camera_position.lerp(destination, 1.0 - exp(-7.0 * delta))
	camera.position = _camera_position.snapped(Vector2(0.5, 0.5))
	camera.force_update_scroll()
	backdrop.update_camera(camera.position.x)


func toggle_pause() -> void:
	if hud == null:
		return
	if hud.menu_visible and world != null:
		hud.hide_menu()
	elif world != null:
		save_game()
		_cancel_drop_input()
		hud.show_menu()


func save_game(path: String = "") -> bool:
	if world == null:
		return false
	if path.is_empty():
		path = save_path
	var saved_enemies: Array = []
	for enemy: Dictionary in enemies:
		EnemyDirector._ensure(enemy)
		var home: Vector2 = enemy["home"]
		saved_enemies.append({"x": enemy["position"].x, "y": enemy["position"].y, "health": enemy["health"], "kind": enemy["kind"],
			"wood": int(enemy.get("wood", 18)), "build_count": int(enemy.get("build_count", 0)),
			"patrol_left": enemy["patrol_left"], "patrol_right": enemy["patrol_right"], "home": [home.x, home.y]})
	var saved_structures: Array = []
	for cell: Vector2i in _structure_hp:
		if world.get_cell(cell) in [4, 5, 6, 7]:
			saved_structures.append([cell.x, cell.y, _structure_hp[cell]])
	var snapshot: Dictionary = {"format": 1, "world": world.serialize(), "water": water.serialize(),
		"player": [player.x, player.y], "health": health, "quest": quest.duplicate(true),
		"collected": collected.duplicate(), "explored_objectives": explored_objectives.duplicate(), "enemies": saved_enemies, "platform_y": _platform_y,
		"role": role, "arrows": arrow_count, "stamina": stamina, "structures": saved_structures}
	var temporary: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		_toast("Salvarea nu a putut fi scrisă.")
		return false
	file.store_string(JSON.stringify(snapshot))
	file.close()
	var error: Error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path))
	if error != OK:
		_toast("Salvarea nu a putut fi finalizată.")
		return false
	_toast("Lume salvată local · seed " + str(world.metadata["seed"]))
	return true


func load_game(path: String = "") -> bool:
	if path.is_empty():
		path = save_path
	if not FileAccess.file_exists(path):
		_toast("Nu există încă o salvare. Generează o lume nouă.")
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or int(parsed.get("format", 0)) != 1:
		_toast("Salvare incompatibilă sau deteriorată.")
		return false
	var candidate_world: WorldData = WorldData.new()
	var candidate_water: Hydraulics = Hydraulics.new()
	if not parsed.get("world") is Dictionary or not parsed.get("water") is Dictionary:
		return false
	if not candidate_world.restore(parsed["world"]) or not candidate_water.restore(parsed["water"]):
		_toast("Salvarea nu a trecut verificarea datelor.")
		return false
	var coordinates: Variant = parsed.get("player")
	var candidate_quest: Variant = parsed.get("quest")
	if not coordinates is Array or coordinates.size() != 2 or not candidate_quest is Dictionary:
		return false
	if not (coordinates[0] is float or coordinates[0] is int) or not (coordinates[1] is float or coordinates[1] is int):
		return false
	var candidate_position: Vector2 = Vector2(float(coordinates[0]), float(coordinates[1]))
	if not is_finite(candidate_position.x) or not is_finite(candidate_position.y) or not Rect2(0, 0, candidate_world.width * 16, candidate_world.height * 16).has_point(candidate_position):
		return false
	for key: String in ["valve", "water", "build", "complete"]:
		if not candidate_quest.get(key) is bool:
			return false
	var candidate_explored: Array[String] = []
	var raw_explored: Variant = parsed.get("explored_objectives", [])
	var allowed_objectives: Dictionary = {}
	for objective: Dictionary in _expedition_objectives(candidate_world):
		allowed_objectives[str(objective["id"])] = true
	if not raw_explored is Array or raw_explored.size() > allowed_objectives.size():
		return false
	for raw_id: Variant in raw_explored:
		if not raw_id is String or not allowed_objectives.has(raw_id) or raw_id in candidate_explored:
			return false
		candidate_explored.append(raw_id)
	var candidate_collected: Array[int] = []
	if not parsed.get("collected") is Array or not parsed.get("enemies") is Array:
		return false
	if parsed["enemies"].size() > 6:
		return false
	for raw_index: Variant in parsed["collected"]:
		if not (raw_index is int or raw_index is float) or int(raw_index) < 0 or int(raw_index) > 2 or int(raw_index) in candidate_collected:
			return false
		candidate_collected.append(int(raw_index))
	var candidate_enemies: Array[Dictionary] = []
	for saved: Variant in parsed["enemies"]:
		if not saved is Dictionary or str(saved.get("kind", "")) not in ["guard", "sword", "archer", "builder"]:
			return false
		for key: String in ["x", "y", "health"]:
			if not (saved.get(key) is int or saved.get(key) is float):
				return false
		var enemy_position: Vector2 = Vector2(float(saved["x"]), float(saved["y"]))
		if not is_finite(enemy_position.x) or not is_finite(enemy_position.y):
			return false
		var enemy_role: String = Roles.canonical(str(saved["kind"]))
		var enemy: Dictionary = {"position": enemy_position, "velocity": Vector2.ZERO,
			"health": clampi(int(saved["health"]), 0, int(Roles.stats(enemy_role)["enemy_health"])), "kind": enemy_role, "cooldown": 1.0, "flash": 0.0}
		for key: String in ["wood", "build_count"]:
			if saved.has(key):
				if not (saved[key] is float or saved[key] is int) or float(saved[key]) != floorf(float(saved[key])) or int(saved[key]) < 0 or int(saved[key]) > (18 if key == "wood" else 2):
					return false
				enemy[key] = int(saved[key])
		EnemyDirector._ensure(enemy)
		for key: String in ["patrol_left", "patrol_right"]:
			if saved.has(key):
				if not (saved[key] is float or saved[key] is int) or not is_finite(float(saved[key])) or float(saved[key]) < 0 or float(saved[key]) > candidate_world.width * 16:
					return false
				enemy[key] = float(saved[key])
		if float(enemy["patrol_left"]) > float(enemy["patrol_right"]):
			return false
		if saved.has("home"):
			if not saved["home"] is Array or saved["home"].size() != 2:
				return false
			for coordinate: Variant in saved["home"]:
				if not (coordinate is int or coordinate is float) or not is_finite(float(coordinate)):
					return false
			var home: Vector2 = Vector2(float(saved["home"][0]), float(saved["home"][1]))
			if not Rect2(0, 0, candidate_world.width * 16, candidate_world.height * 16).has_point(home):
				return false
			enemy["home"] = home
		candidate_enemies.append(enemy)
	if not (parsed.get("health") is int or parsed.get("health") is float):
		return false
	var restored_platform_y: float = lerpf(float(candidate_world.metadata["platform_rect"].position.y), float(candidate_world.metadata["platform_top_y"]), candidate_water.platform_ratio)
	if parsed.has("platform_y"):
		if not (parsed["platform_y"] is int or parsed["platform_y"] is float):
			return false
		restored_platform_y = float(parsed["platform_y"])
		if not is_finite(restored_platform_y) or restored_platform_y < float(candidate_world.metadata["platform_top_y"]) or restored_platform_y > float(candidate_world.metadata["platform_rect"].position.y):
			return false
	var candidate_role: String = str(parsed.get("role", "builder"))
	if not Roles.valid(candidate_role):
		return false
	var candidate_arrows: Variant = parsed.get("arrows", 16)
	var candidate_stamina: Variant = parsed.get("stamina", 100.0)
	if not (candidate_arrows is float or candidate_arrows is int) or float(candidate_arrows) != floorf(float(candidate_arrows)) or int(candidate_arrows) < 0 or int(candidate_arrows) > 999:
		return false
	if not (candidate_stamina is float or candidate_stamina is int) or not is_finite(float(candidate_stamina)) or float(candidate_stamina) < 0 or float(candidate_stamina) > 100:
		return false
	var candidate_structures: Dictionary = {}
	var raw_structures: Variant = parsed.get("structures", [])
	if not raw_structures is Array or raw_structures.size() > 8192:
		return false
	for raw: Variant in raw_structures:
		if not raw is Array or raw.size() != 3:
			return false
		for number: Variant in raw:
			if not (number is int or number is float) or float(number) != floorf(float(number)):
				return false
		var cell: Vector2i = Vector2i(int(raw[0]), int(raw[1]))
		if not candidate_world.in_bounds(cell) or int(raw[2]) < 1 or int(raw[2]) > _max_structure_hp(candidate_world.get_cell(cell)):
			return false
		candidate_structures[cell] = int(raw[2])
	# No live state changes happen before every section has been checked.
	world = candidate_world
	water = candidate_water
	player = candidate_position
	_previous_player = player
	velocity = Vector2.ZERO
	health = clampi(int(parsed["health"]), 1, 100)
	quest = candidate_quest.duplicate(true)
	collected = candidate_collected
	explored_objectives = candidate_explored
	enemies = candidate_enemies
	role = candidate_role
	arrow_count = int(candidate_arrows)
	stamina = float(candidate_stamina)
	_structure_hp = candidate_structures
	arrows.clear()
	_reset_motion()
	_water_clock = 0.0
	_platform_y = restored_platform_y
	_refresh_terrain()
	hud.hide_menu()
	hud.set_role(role)
	_change_mode("explore")
	_update_camera(true)
	_update_hud()
	_toast("Salvare încărcată · seed " + str(world.metadata["seed"]))
	return true


func _make_tileset() -> TileSet:
	if _world_art != null and _world_art.texture != null:
		return _world_art.create_tileset()
	var image: Image = Image.create(128, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var bases: Array[Color] = [Color.TRANSPARENT, Color("82654a"), Color("9b987c"), Color("676c60"), Color("77513a"), Color("98704a"), Color("ae8653"), Color("624732")]
	for kind: int in range(1, 8):
		for y: int in range(16):
			for x: int in range(16):
				var color: Color = bases[kind]
				var pattern: int = (x * 31 + y * 17 + kind * 13) % 23
				if pattern < 3:
					color = color.lightened(0.12)
				if kind in [2, 3] and (y % 8 == 0 or (x + (8 if y > 7 else 0)) % 16 == 0):
					color = color.darkened(0.23)
				if kind in [4, 5, 7] and y % 5 == 0:
					color = color.darkened(0.3)
				if kind == 5 and y > 5:
					color = Color.TRANSPARENT
				if kind == 6 and not (x in [3, 4, 11, 12] or (y % 5 == 0 and x >= 3 and x <= 12)):
					color = Color.TRANSPARENT
				image.set_pixel(kind * 16 + x, y, color)
	for y: int in range(16):
		for x: int in range(16):
			image.set_pixel(16 + x, 16 + y, Color("708450") if y < 3 else image.get_pixel(16 + x, y))
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = ImageTexture.create_from_image(image)
	atlas.texture_region_size = Vector2i(16, 16)
	for kind: int in range(1, 8):
		atlas.create_tile(Vector2i(kind, 0))
	atlas.create_tile(Vector2i(1, 1))
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = Vector2i(16, 16)
	tile_set.add_source(atlas, 0)
	return tile_set


func _refresh_terrain() -> void:
	cave_background.polygon = PackedVector2Array([Vector2(0, 480), Vector2(world.width * 16, 480), Vector2(world.width * 16, world.height * 16), Vector2(0, world.height * 16)])
	cave_detail.configure(world, _tileset)
	fort_background.configure(world, _tileset)
	terrain.clear()
	for y: int in range(world.height):
		for x: int in range(world.width):
			var cell: Vector2i = Vector2i(x, y)
			var kind: int = world.get_cell(cell)
			if kind != 0:
				var variant: int = _tile_variant(cell, kind)
				terrain.set_cell(cell, 0, Vector2i(kind, variant))
	queue_redraw()


func _tile_variant(cell: Vector2i, kind: int) -> int:
	if kind == WorldData.Cell.LADDER:
		return (0 if world.get_cell(cell + Vector2i.UP) == kind else 1) | (0 if world.get_cell(cell + Vector2i.DOWN) == kind else 2)
	if kind == WorldData.Cell.BARRICADE:
		return (0 if world.get_cell(cell + Vector2i.LEFT) == kind else 1) | (0 if world.get_cell(cell + Vector2i.RIGHT) == kind else 2)
	if kind == WorldData.Cell.STONE:
		for rect: Rect2i in world.metadata.get("tower_rects", []):
			if rect.has_point(cell):
				return 2 if world.get_cell(cell + Vector2i.UP) == 0 else 1
	if kind != 1 or world.get_cell(cell + Vector2i.UP) != 0:
		return 0
	var surfaces: Array = world.metadata.get("surface_heights", [])
	return 1 if cell.y <= (int(surfaces[cell.x]) if cell.x >= 0 and cell.x < surfaces.size() else 30) else 0


func _sync_cell(cell: Vector2i) -> void:
	for changed: Vector2i in [cell, cell + Vector2i.UP, cell + Vector2i.DOWN, cell + Vector2i.LEFT, cell + Vector2i.RIGHT]:
		if not world.in_bounds(changed):
			continue
		var kind: int = world.get_cell(changed)
		if kind == 0:
			terrain.erase_cell(changed)
		else:
			terrain.set_cell(changed, 0, Vector2i(kind, _tile_variant(changed, kind)))
	queue_redraw()


func _draw() -> void:
	if world == null:
		return
	_draw_underground_depth()
	_draw_scenery()
	for basin_index: int in range(3):
		var basin_rect: Rect2 = world.metadata["basins"][basin_index]["rect"]
		draw_rect(basin_rect, Color("263c40"))
		var ratio: float = float(water.basins[basin_index]["volume"]) / float(water.basins[basin_index]["capacity"])
		var height: float = floor(basin_rect.size.y * ratio)
		var surface: float = basin_rect.end.y - height
		draw_rect(Rect2(basin_rect.position.x, surface, basin_rect.size.x, height), Color("207a7b"))
		if height > 0:
			draw_rect(Rect2(basin_rect.position.x, surface, basin_rect.size.x, 2), Color("91d4b9"))
			for offset: int in range(0, int(basin_rect.size.x), 28):
				var line_x: float = basin_rect.position.x + offset + fmod(_time * 9, 12)
				draw_rect(Rect2(line_x, surface + 9, 12, 1), Color("439b94"))
	# Authored copper conduits make the hydraulic connections visible in soil.
	var reservoir_rect: Rect2 = world.metadata["basins"][0]["rect"]
	for connection: int in range(2):
		var receiver_rect: Rect2 = world.metadata["basins"][connection + 1]["rect"]
		var start: Vector2 = Vector2(reservoir_rect.end.x, reservoir_rect.position.y + 72 + connection * 12)
		var finish: Vector2 = Vector2(receiver_rect.position.x, receiver_rect.position.y + 72)
		var elbow: Vector2 = Vector2(finish.x - 12, start.y)
		var points: PackedVector2Array = PackedVector2Array([start, elbow, Vector2(elbow.x, finish.y), finish])
		draw_polyline(points, Color("4c3d31"), 7)
		draw_polyline(points, Color("ac8250"), 4)
		if bool(water.valves[connection]["open"]):
			draw_polyline(points, Color("6dd5b6"), 1)
	var valve_points: Array[Vector2] = _valve_positions()
	for index: int in range(2):
		var point: Vector2 = valve_points[index] + Vector2(0, -5)
		var active: bool = bool(water.valves[index]["open"])
		_world_art.draw_prop(self, Vector2i(0, 3), Rect2(point - Vector2(17, 19), Vector2(34, 40)))
		var angle: float = _time * 1.2 if active else 0.4
		for spoke: int in range(4):
			var end: Vector2 = point + Vector2.from_angle(angle + spoke * PI * 0.5) * 8
			draw_line(point, end, Color("e4b56b"), 2)
		draw_circle(point + Vector2(0, -16), 3, Color("7cd6bb") if active else Color("b47b4d"))
		if player.distance_to(valve_points[index]) < 50:
			draw_string(ThemeDB.fallback_font, point + Vector2(-14, -24), "ROATĂ" if index == 0 else "FLOTOR", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("f7e8bf"))
	var gate: Rect2 = _gate_rect()
	if not water.gate_open:
		_world_art.draw_prop(self, Vector2i(2, 3), Rect2(gate.position - Vector2(12, 3), Vector2(40, 53)))
	else:
		draw_rect(Rect2(gate.position.x, gate.position.y - 8, 16, 8), Color("a88850"))
	var floating: Rect2 = _platform_rect()
	draw_rect(floating, Color("b88952"))
	draw_rect(Rect2(floating.position + Vector2(0, 4), Vector2(floating.size.x, 3)), Color("4e3e33"))
	draw_line(Vector2(floating.position.x + 4, floating.end.y), Vector2(floating.position.x + 4, 500), Color("a8a17e"), 1)
	for index: int in range(3):
		if index not in collected:
			var point: Vector2 = _crate_position(index)
			_world_art.draw_prop(self, Vector2i(1, 3), Rect2(point - Vector2(12, 13), Vector2(24, 26)))
	for enemy: Dictionary in enemies:
		if int(enemy["health"]) > 0:
			_draw_person(enemy["position"], Color.WHITE, false, float(enemy["flash"]) > 0, enemy)
			var position: Vector2 = enemy["position"]
			var maximum: float = float(Roles.stats(str(enemy["kind"]))["enemy_health"])
			draw_rect(Rect2(position + Vector2(-11, -33), Vector2(22, 2)), Color("392c2a"))
			draw_rect(Rect2(position + Vector2(-11, -33), Vector2(22 * clampf(float(enemy["health"]) / maximum, 0, 1), 2)), Color("d88063"))
			if str(enemy.get("state", "")) in ["windup", "aim"]:
				draw_circle(position + Vector2(0, -39), 2, Color("f5c071"))
	for arrow: Dictionary in arrows:
		var point: Vector2 = arrow["position"]
		var direction: Vector2 = Vector2(arrow["velocity"]).normalized()
		draw_line(point - direction * 11, point, Color("e8cea1"), 1)
		draw_line(point - direction * 8 + direction.orthogonal() * 2, point - direction * 10, Color("c7d6b6"), 1)
	var render_player: Vector2 = player
	if player.distance_to(_previous_player) < 16.0:
		render_player = _previous_player.lerp(player, clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0))
	_draw_person(render_player, Color("287f79"), true, _hurt_clock > 0 and int(_time * 15) % 2 == 0)
	if mode == "dig":
		draw_arc(render_player, WorldData.DIG_REACH, 0, TAU, 40, Color(0.9, 0.8, 0.58, 0.18), 0.6)
	if role == "archer":
		var crosshair: Vector2 = render_player + _bow_aim * 65.0
		draw_arc(crosshair, 3.0, 0, TAU, 8, Color("ecd8a0"), 0.7)
		if _bow_charging:
			var speed: float = lerpf(220.0, 360.0, _bow_charge / 0.85)
			for step: int in range(1, 13):
				var future: float = step * 0.055
				var point: Vector2 = render_player + Vector2(0, -5) + _bow_aim * speed * future + Vector2(0, 75 * future * future)
				if not _line_clear(render_player - Vector2(0, 5), point):
					break
				draw_circle(point, 0.8, Color(0.9, 0.85, 0.62, 0.65))
	for effect: Dictionary in _effects:
		var color: Color = effect["color"]
		color.a = clampf(float(effect["life"]) / 0.35, 0.0, 1.0)
		draw_rect(Rect2(Vector2(effect["position"]).round(), Vector2.ONE * float(effect["size"])), color)
	for damaged_cell: Vector2i in _structure_hp:
		var maximum: int = _max_structure_hp(world.get_cell(damaged_cell))
		var remaining: int = int(_structure_hp[damaged_cell])
		var point: Vector2 = Vector2(damaged_cell * 16)
		if maximum > 0 and remaining < maximum and player.distance_to(point) < 220:
			draw_rect(Rect2(point + Vector2(1, -4), Vector2(14, 2)), Color("342e28"))
			draw_rect(Rect2(point + Vector2(1, -4), Vector2(14.0 * remaining / maximum, 2)), Color("d5ab68"))
	if has_target and (mode != "explore" or (role == "builder" and _repairing)):
		var valid: bool = false
		if _repairing:
			valid = player.distance_to(Vector2(target_cell * 16) + Vector2(8, 8)) <= 96 and _max_structure_hp(world.get_cell(target_cell)) > 0
		elif mode == "build":
			valid = bool(_placement_result()["valid"])
		else:
			valid = bool(world.removal_preview(target_cell, _body_rect(player))["valid"])
		var color: Color = Color("7ce2bc") if valid else Color("ef9479")
		var target: Rect2 = Rect2(Vector2(target_cell * 16), Vector2(16, 16))
		draw_rect(target, Color(color, 0.2))
		draw_rect(target, color, false, 1)
		draw_line(player, target.get_center(), Color(color, 0.35), 0.6)
		# Offset ghost remains visible above a selecting finger.
		draw_rect(Rect2(target.position - Vector2(0, 18), Vector2(16, 16)), Color(color, 0.5), false, 1)


func _draw_person(point: Vector2, _coat: Color, is_player: bool, flash: bool, actor: Dictionary = {}) -> void:
	var actor_velocity: Vector2 = velocity if is_player else actor.get("velocity", Vector2.ZERO)
	var actor_facing: float = (_attack_facing if _attack_clock > 0.0 else facing) if is_player else signf(player.x - point.x)
	var actor_role: String = role if is_player else Roles.canonical(str(actor.get("kind", "sword")))
	if is_player and actor_role == "archer" and (_bow_charging or _attack_clock > 0.0):
		actor_facing = signf(_bow_aim.x) if absf(_bow_aim.x) > 0.01 else facing
	elif not is_player:
		actor_facing = float(actor.get("facing", actor_facing))
	var state: Dictionary = {
		"velocity": actor_velocity, "facing": actor_facing,
		"grounded": grounded if is_player else bool(actor.get("grounded", absf(actor_velocity.y) < 1.0)),
		"time": _time, "attack": _attack_clock if is_player else float(actor.get("attack_clock", 0.0)), "attack_duration": _attack_duration if is_player else 0.5,
		"landing": _landing_clock / 0.14 if is_player else 0.0,
		"work": _work_clock if is_player else 0.0, "hurt": flash, "is_player": is_player,
		"kind": actor_role, "role": actor_role,
		"aim_direction": _bow_aim if is_player else (player - point).normalized(), "climbing": _climbing if is_player else false,
		"blocking": (_blocking and _attack_clock <= 0.0) if is_player else false,
		"aiming": _bow_charging if is_player else str(actor.get("state", "")) == "aim",
		"arrow_charge": _bow_charge / 0.85 if is_player else clampf(1.0 - float(actor.get("timer", 0.0)) / 0.55, 0, 1),
		"run_phase": _run_phase if is_player else float(actor.get("run_phase", 0.0)),
		"movement_distance": _movement_distance if is_player else float(actor.get("movement_distance", 0.0))}
	if is_player and actor_role == "archer" and _attack_clock > 0:
		state["attack_progress"] = 0.5 + 0.5 * (1.0 - _attack_clock / _attack_duration)
	if not is_player:
		state["tint"] = Color(1.0, 0.78, 0.76)
	var visual: CharacterVisual = _role_visuals.get(actor_role, _character_visual)
	visual.draw_character(self, point, state)


func _draw_underground_depth() -> void:
	var left: float = camera.position.x - get_viewport_rect().size.x * 0.25 - 16
	var width: float = get_viewport_rect().size.x * 0.5 + 32
	for band: int in range(8):
		draw_rect(Rect2(left, 480 + band * 40, width, 40), Color(0.08, 0.12, 0.14, minf(0.68, 0.08 + band * 0.085)))


func _draw_scenery() -> void:
	# Larger foliage frames are static; the player and interactables draw on top.
	for index: int in range(8):
		var tree_x: float = 220.0 + index * 278.0
		if absf(tree_x - camera.position.x) < 490.0:
			var ground: float = _surface_y(tree_x)
			if world.get_cell(Vector2i(floori(tree_x / 16), floori(ground / 16))) != 5:
				_world_art.draw_prop(self, Vector2i(3, 2), Rect2(tree_x - 58, ground - 130, 116, 132), Color(0.80, 0.89, 0.78))
	for landmark: Dictionary in world.metadata.get("landmarks", []):
		var point: Vector2 = landmark["position"]
		if absf(point.x - camera.position.x) > 460:
			continue
		var kind: String = str(landmark["kind"])
		if kind == "archer_tower":
			continue # The tower is playable terrain, never a painting over collision.
		elif kind == "ruin":
			var atlas: TileSetAtlasSource = _tileset.get_source(0)
			var material: Rect2 = Rect2(Vector2(2, 0) * _tileset.tile_size.x, Vector2(_tileset.tile_size))
			for column: int in [-40, 24]:
				for row: int in range(3):
					draw_texture_rect_region(atlas.texture, Rect2(point + Vector2(column, -48 + row * 16), Vector2(16, 16)), material, Color("b6baa0"))
			for brick: int in range(5):
				draw_texture_rect_region(atlas.texture, Rect2(point + Vector2(-40 + brick * 16, -54 + (2 if brick == 2 else 0)), Vector2(16, 12)), material, Color("c7c4a5"))
			_world_art.draw_prop(self, Vector2i(3, 3), Rect2(point + Vector2(-47, -16), Vector2(28, 18)))
		elif kind == "bridge":
			for column: int in [-32, 32]:
				draw_line(point + Vector2(column, -1), point + Vector2(column, 64), Color("68553d"), 3)
	for detail: Dictionary in world.metadata.get("decorations", []):
		var point: Vector2 = detail["position"]
		if absf(point.x - camera.position.x) > 400:
			continue
		match str(detail["kind"]):
			"grass":
				_world_art.draw_prop(self, Vector2i(3, 3), Rect2(point + Vector2(-8, -11), Vector2(20, 13)))
			"shrub":
				_world_art.draw_prop(self, Vector2i(3, 3), Rect2(point + Vector2(-15, -22), Vector2(32, 24)))
			"rock":
				draw_rect(Rect2(point + Vector2(-4, -6), Vector2(12, 6)), Color("aaa688"))
	# Distinct landmarks are decorative; collision uses the explicit grid/gate.
	_draw_mill(Vector2(720, 480))
	var goal: Vector2 = world.metadata["goal"]
	var flag_base: Vector2 = Vector2(goal.x + 29, 368) if int(world.metadata["version"]) >= 3 else goal + Vector2(29, 0)
	draw_rect(Rect2(flag_base - Vector2(0, 48), Vector2(2, 48)), Color("a58d59"))
	var flutter: float = sin(_time * 4.0) * 2
	draw_colored_polygon(PackedVector2Array([flag_base + Vector2(2, -48), flag_base + Vector2(24, -46 + flutter), flag_base + Vector2(22, -33 + flutter), flag_base + Vector2(2, -35)]), Color("63ae92") if bool(quest["complete"]) else Color("b26b49"))
	_draw_expedition_markers()


func _draw_expedition_markers() -> void:
	for objective: Dictionary in _expedition_objectives():
		var point: Vector2 = objective["position"]
		if absf(point.x - camera.position.x) > 490.0:
			continue
		var completed: bool = str(objective["id"]) in explored_objectives
		var accent: Color = Color("78c4a4") if completed else Color("e4bf72")
		var ground: Vector2 = point + Vector2(0, 16)
		if str(objective["id"]) == "mine_archive":
			# A sealed document chest sits on the actual gallery floor.
			draw_rect(Rect2(ground + Vector2(-7, -9), Vector2(14, 9)), Color("665040"))
			draw_rect(Rect2(ground + Vector2(-7, -9), Vector2(14, 2)), accent)
			draw_line(ground + Vector2(0, -7), ground + Vector2(0, -1), accent, 2)
		else:
			draw_line(ground, ground + Vector2(0, -32), Color("a58d59"), 2)
			draw_colored_polygon(PackedVector2Array([ground + Vector2(1, -32), ground + Vector2(16, -29), ground + Vector2(1, -23)]), accent)
		var marker: Vector2 = point + Vector2(0, -28)
		draw_circle(marker, 7, Color(0.04, 0.10, 0.13, 0.88))
		if completed:
			draw_polyline(PackedVector2Array([marker + Vector2(-3, 0), marker + Vector2(-1, 2), marker + Vector2(4, -3)]), accent, 1.5, true)
		else:
			draw_arc(marker, 4, 0, TAU, 16, accent, 1.2, true)
			draw_circle(marker, 1.2, accent)
		var label: String = "ARHIVĂ" if str(objective["id"]) == "mine_archive" else "CREASTĂ"
		draw_string(ThemeDB.fallback_font, marker + Vector2(-19, -10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, accent)


func _surface_y(x: float) -> float:
	var surfaces: Array = world.metadata.get("surface_heights", [])
	var column: int = clampi(floori(x / 16), 0, world.width - 1)
	if column < surfaces.size():
		return float(surfaces[column]) * 16.0
	return 480.0


func _draw_mill(origin: Vector2) -> void:
	_world_art.draw_prop(self, Vector2i(0, 2), Rect2(origin + Vector2(-76, -112), Vector2(112, 114)))
	var angle: float = _time * 0.5 if bool(water.valves[0]["open"]) else 0.0
	_world_art.draw_wheel(self, origin + Vector2(12, -24), 23, angle)


func _capture() -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(_capture_path)
	print("CAPTURE ", error, " ", _capture_path)
	get_tree().quit(0 if error == OK else 1)
