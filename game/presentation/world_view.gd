class_name KFWorldView
extends Node2D
## Presentation root inside the pixel viewport. Reads the session every frame
## and reacts to its events; it never changes simulation state.

const GEN: String = "res://game/assets/generated/"
const SPARK: Array = [Color8(255, 243, 168), Color8(255, 255, 255), Color8(255, 179, 71)]
const BLOCK_SPARK: Array = [Color8(238, 241, 246), Color8(180, 188, 205), Color8(255, 215, 94)]
const SMOKE: Array = [Color8(90, 84, 100), Color8(60, 56, 70), Color8(130, 120, 130)]
const FIRE: Array = [Color8(255, 243, 168), Color8(255, 179, 71), Color8(224, 88, 47)]

var session: KFSession
var terrain: KFTerrainView
var background: KFBackgroundView
var effects: KFEffects
var marker: KFTargetMarker
var light: KFLightMap
var light_view: KFLightView
var camera: KFGameCamera
var props: KFPropsView
var ambient: KFAmbientView
var floaters: KFFloaters
var _machine_views: Dictionary = {}
var _step_dust: Array[float] = []
var _boulder_tex: Texture2D
var _bolt_tex: Texture2D
var characters: Array[KFCharacterView] = []
## Player the camera follows (the human, or a bot when spectating).
var focus_id: int = 0
## When set (x >= 0), the camera holds this world point instead (trailer shots).
var fixed_focus: Vector2 = Vector2(-1, -1)
var _chunk_views: Dictionary = {}
var _projectile_views: Dictionary = {}
var _arrow_tex: Texture2D
var _bomb_frames: Array[AtlasTexture] = []
var _time: float = 0.0


func setup(source: KFSession, focus: int) -> void:
	session = source
	focus_id = focus
	_arrow_tex = load(GEN + "arrow.png")
	_boulder_tex = load(GEN + "boulder.png")
	_bolt_tex = load(GEN + "bolt.png")
	var bomb_sheet: Texture2D = load(GEN + "bomb.png")
	for i: int in 2:
		var region: AtlasTexture = AtlasTexture.new()
		region.atlas = bomb_sheet
		region.region = Rect2(i * 8, 0, 8, 8)
		_bomb_frames.append(region)
	background = KFBackgroundView.new()
	add_child(background)
	var ground_y: float = session.spawn.y
	background.setup(ground_y, session.biome, session.sky)
	terrain = KFTerrainView.new()
	add_child(terrain)
	terrain.setup(session.world, session.biome)
	props = KFPropsView.new()
	add_child(props)
	props.setup(session)
	for p: KFPlayerSim in session.players:
		var view: KFCharacterView = KFCharacterView.new()
		add_child(view)
		view.setup(p)
		characters.append(view)
	effects = KFEffects.new()
	add_child(effects)
	effects.setup(session.world)
	light = KFLightMap.new()
	light.setup(session.world)
	light_view = KFLightView.new()
	add_child(light_view)
	light_view.setup(light, KFBackgroundView.SCENE_TINT.get(session.sky, Color.WHITE))
	ambient = KFAmbientView.new()
	add_child(ambient)
	ambient.setup(session)
	floaters = KFFloaters.new()
	add_child(floaters)
	marker = KFTargetMarker.new()
	add_child(marker)
	marker.session = session
	camera = KFGameCamera.new()
	camera.bounds = Rect2(0, 0, session.world.width * KFBlocks.TILE, session.world.height * KFBlocks.TILE)
	add_child(camera)
	camera.snap_to(focus_player().pos)


func focus_player() -> KFPlayerSim:
	return session.player_by_id(focus_id)


func consume(events: Array[Dictionary]) -> void:
	var dirty: Array[Vector2i] = session.world.take_dirty()
	if not dirty.is_empty():
		terrain.apply_dirty(dirty)
		for c: Vector2i in dirty:
			ambient.track(c)
	var light_rect: Rect2i = Rect2i()
	var light_changed: bool = false
	for e: Dictionary in events:
		match String(e["type"]):
			"dig_hit":
				effects.burst(KFWorldGrid.cell_center(e["cell"]), KFBlocks.debris_colors(e["block"]), 3, 45.0)
			"broken":
				effects.burst(KFWorldGrid.cell_center(e["cell"]), KFBlocks.debris_colors(e["block"]), 9, 60.0)
				light_rect = _grow(light_rect, Rect2i(e["cell"], Vector2i.ONE), light_changed)
				light_changed = true
			"placed":
				effects.burst(KFWorldGrid.cell_center(e["cell"]) + Vector2(0, 3), [Color8(200, 190, 175)], 3, 20.0)
				light_rect = _grow(light_rect, Rect2i(e["cell"], Vector2i.ONE), light_changed)
				light_changed = true
			"chunk_spawned":
				var chunk: KFFallingChunk = e["chunk"]
				var view: KFChunkView = KFChunkView.new()
				add_child(view)
				view.setup(chunk, terrain.terrain_texture)
				_chunk_views[chunk.id] = view
				var r: Rect2 = chunk.world_rect()
				var cells: Rect2i = Rect2i(KFWorldGrid.cell_at(r.position), Vector2i(r.size / KFBlocks.TILE))
				light_rect = _grow(light_rect, cells, light_changed)
				light_changed = true
			"chunk_shattered":
				_shatter(e["chunk"])
			"tree_felled":
				var tree: KFFallingTreeView = KFFallingTreeView.new()
				add_child(tree)
				tree.setup(e["cell"], e["cells"], int(e["dir"]), terrain.terrain_texture, terrain.foliage_texture)
				effects.burst(KFWorldGrid.cell_center(e["cell"]), KFBlocks.debris_colors(KFBlocks.TRUNK), 10, 60.0)
			"tree_landed":
				_tree_landed(e)
			"keg_lit":
				effects.spark(KFWorldGrid.cell_center(e["cell"]) + Vector2(0, -4), 3.0)
			"hurt":
				var victim: KFPlayerSim = session.player_by_id(int(e["id"]))
				effects.burst(e["pos"], [Color.WHITE, KFTeams.COLORS[victim.team]], 6 + int(e["amount"]) * 2, 70.0, 2.0)
				effects.spark(e["pos"], 3.0 + int(e["amount"]))
				var stop: float = 0.05 + 0.02 * mini(int(e["amount"]), 4)
				characters[victim.id].freeze(stop)
				var attacker: int = int(e.get("attacker", -1))
				if attacker >= 0 and attacker < characters.size():
					characters[attacker].freeze(stop)
					if attacker == focus_id and attacker != victim.id:
						floaters.add(str(int(e["amount"])), (e["pos"] as Vector2) + Vector2(0, -8), Color8(255, 236, 150))
				if int(e["id"]) == focus_id:
					camera.add_shake(1.5 + int(e["amount"]) * 0.5)
			"blocked":
				effects.burst(e["pos"], BLOCK_SPARK, 7, 80.0, 1.0)
				effects.spark(e["pos"], 4.0)
			"killed":
				var dead: KFPlayerSim = session.player_by_id(int(e["victim"]))
				effects.burst(e["pos"], [KFTeams.COLORS[dead.team], KFTeams.DARK[dead.team], Color8(250, 244, 230)], 24, 90.0, 4.0)
				_spawn_corpse(dead)
			"gathered":
				if int(e["id"]) == focus_id:
					_float_gain(e)
			"machine_built":
				effects.puff(e["pos"], 8, 10.0)
				effects.burst(e["pos"], KFBlocks.debris_colors(KFBlocks.WOOD_BLOCK), 8, 40.0)
			"machine_fired":
				effects.puff(e["pos"], 4, 8.0)
				if (e["pos"] as Vector2).distance_to(focus_player().pos) < 120.0:
					camera.add_shake(1.5)
			"machine_hit":
				effects.burst(e["pos"], KFBlocks.debris_colors(KFBlocks.WOOD_BLOCK), 6, 60.0, 6.0)
			"machine_broken":
				effects.burst(e["pos"], KFBlocks.debris_colors(KFBlocks.WOOD_BLOCK), 30, 110.0, 9.0)
				effects.puff(e["pos"], 10, 12.0)
				camera.add_shake(3.0)
			"explosion":
				var pos: Vector2 = e["pos"]
				if String(e.get("style", "blast")) == "impact":
					effects.burst(pos, KFBlocks.debris_colors(KFBlocks.STONE), 22, 120.0, 5.0)
					effects.puff(pos, 8, 12.0)
					camera.add_shake(4.0 if pos.distance_to(focus_player().pos) < 160.0 else 1.5)
					continue
				effects.burst(pos, FIRE, 30, 140.0, 6.0)
				effects.burst(pos, SMOKE, 18, 60.0, 8.0)
				effects.puff(pos, 10, 14.0)
				props.flash(pos, float(e["radius"]))
				camera.add_shake(5.0 if pos.distance_to(focus_player().pos) < 160.0 else 2.0)
			"arrow_stuck":
				effects.burst(e["pos"], [Color8(200, 190, 175)], 2, 25.0, 1.0)
			"flag_taken", "flag_returned", "flag_captured":
				var team: int = int(e["team"])
				effects.burst(session.mode.flag_pos[team] + Vector2(0, -10), [KFTeams.COLORS[team], Color8(255, 215, 94)], 16, 70.0, 3.0)
			"rush":
				var rusher: KFPlayerSim = session.player_by_id(int(e["id"]))
				effects.burst(rusher.pos + Vector2(-rusher.facing * 4.0, -4.0), [Color8(220, 214, 200)], 8, 40.0, 3.0)
	if light_changed:
		light_view.refresh(light_rect)


func _process(delta: float) -> void:
	_time += delta
	var flag_tex: Array[Texture2D] = [props.flag_frame(0), props.flag_frame(1)]
	for i: int in characters.size():
		var p: KFPlayerSim = session.players[i]
		var viewer: KFPlayerSim = focus_player()
		characters[i].concealed = p.team != viewer.team and session.hidden_from(viewer, p)
		characters[i].sync(p, delta, flag_tex[p.carrying] if p.carrying >= 0 else null)
		_dust(i, p, delta)
	for chunk: KFFallingChunk in session.chunks:
		var view: KFChunkView = _chunk_views.get(chunk.id)
		if view != null:
			view.sync()
	_sync_machines(delta)
	_sync_projectiles()
	var player: KFPlayerSim = focus_player()
	if fixed_focus.x >= 0.0:
		camera.follow(fixed_focus, 0, delta)
	else:
		camera.follow(player.prev_pos.lerp(player.pos, Engine.get_physics_interpolation_fraction()), player.facing, delta)
	background.update_view(camera.view_rect())
	ambient.update_view(camera.view_rect(), delta)
	terrain.set_focus(player.pos if player.alive else Vector2(-9999, -9999))
	marker.sync(player, delta)


## Dust under running feet and hard landings.
func _dust(i: int, p: KFPlayerSim, delta: float) -> void:
	if not p.alive:
		return
	if characters[i].landed > 170.0:
		effects.puff(p.pos + Vector2(0, -1), 3, 5.0)
	while _step_dust.size() <= i:
		_step_dust.append(0.0)
	if p.grounded and absf(p.vel.x) > 45.0:
		_step_dust[i] -= delta
		if _step_dust[i] <= 0.0:
			_step_dust[i] = 0.27
			effects.step_dust(p.pos + Vector2(-p.facing * 3.0, -1.0))


func _sync_machines(delta: float) -> void:
	var alive: Dictionary = {}
	for m: KFMachine in session.machines:
		alive[m.id] = true
		var view: KFMachineView = _machine_views.get(m.id)
		if view == null or view.machine != m:
			if view != null:
				view.queue_free()
			view = KFMachineView.new()
			add_child(view)
			view.setup(m)
			_machine_views[m.id] = view
		view.sync(delta)
	for id: int in _machine_views.keys():
		if not alive.has(id):
			(_machine_views[id] as KFMachineView).queue_free()
			_machine_views.erase(id)


func _float_gain(e: Dictionary) -> void:
	var gain: Dictionary = e["gain"]
	var y: float = 0.0
	for key: String in gain:
		floaters.add("+%d %s" % [int(gain[key]), key.to_upper()], (e["pos"] as Vector2) + Vector2(0, -6.0 - y), KFFloaters.SUPPLY_COLORS.get(key, Color.WHITE))
		y += 7.0


func _sync_projectiles() -> void:
	var alive: Dictionary = {}
	for proj: KFProjectile in session.projectiles:
		alive[proj.id] = true
		var sprite: Sprite2D = _projectile_views.get(proj.id)
		if sprite == null:
			sprite = Sprite2D.new()
			sprite.z_index = 5
			sprite.texture = _arrow_tex
			add_child(sprite)
			_projectile_views[proj.id] = sprite
		sprite.position = proj.prev_pos.lerp(proj.pos, Engine.get_physics_interpolation_fraction()).round()
		if proj.kind == KFProjectile.Kind.BOULDER:
			sprite.texture = _boulder_tex
			sprite.rotation = snappedf(proj.angle, PI / 8.0)
			sprite.offset = Vector2.ZERO
		elif proj.kind == KFProjectile.Kind.BOLT:
			sprite.texture = _bolt_tex
			sprite.rotation = snappedf(proj.angle, PI / 24.0)
			sprite.offset = Vector2(-4, 0)
		elif proj.kind == KFProjectile.Kind.BOMB:
			sprite.texture = _bomb_frames[int(_time * (12.0 if proj.fuse < 0.8 else 5.0)) % 2]
			sprite.rotation = 0.0
			sprite.offset = Vector2(0, -3)
		else:
			sprite.texture = _arrow_tex
			sprite.rotation = roundf(proj.angle / (PI / 16.0)) * (PI / 16.0)
			sprite.offset = Vector2(-3, 0)
			sprite.modulate = Color(1.0, 0.95, 0.75) if proj.kind == KFProjectile.Kind.ROPE_ARROW else Color.WHITE
	for id: int in _projectile_views.keys():
		if not alive.has(id):
			(_projectile_views[id] as Sprite2D).queue_free()
			_projectile_views.erase(id)


## The fallen character plays its death animation, lies there and fades.
func _spawn_corpse(p: KFPlayerSim) -> void:
	if p.id >= characters.size():
		return
	var view: KFCharacterView = characters[p.id]
	var frames: SpriteFrames = view.sprite.sprite_frames
	if frames == null or not frames.has_animation("die"):
		return
	var body: AnimatedSprite2D = AnimatedSprite2D.new()
	body.sprite_frames = frames
	body.centered = false
	body.offset = view.sprite.offset
	body.flip_h = view.sprite.flip_h
	body.position = p.pos.round()
	body.z_index = 2
	add_child(body)
	body.play("die")
	var side: float = -1.0 if p.facing > 0 else 1.0
	var ground: Vector2 = Vector2(p.pos.x + side * 5.0, p.pos.y)
	# settle on the slope under the body instead of hanging in the air
	for i: int in 40:
		if session.world.is_solid(floori(ground.x / KFBlocks.TILE), floori(ground.y / KFBlocks.TILE)):
			break
		ground.y += 1.0
	var tween: Tween = body.create_tween()
	tween.tween_property(body, "position", ground, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(body, "modulate:a", 0.0, 0.8).set_delay(1.1)
	tween.tween_callback(body.queue_free)


func _tree_landed(e: Dictionary) -> void:
	var at: Vector2 = e["pos"]
	var length: float = float(e["length"])
	for k: int in 6:
		var spot: Vector2 = at + Vector2((k / 5.0 - 0.5) * length, -4.0)
		effects.burst(spot, KFBlocks.debris_colors(KFBlocks.LEAVES), 5, 70.0, 6.0)
		effects.burst(spot, KFBlocks.debris_colors(KFBlocks.TRUNK), 2, 50.0, 3.0)
		effects.puff(spot, 2, 6.0)
	camera.add_shake(3.0 if at.distance_to(focus_player().pos) < 160.0 else 1.0)


func _shatter(chunk: KFFallingChunk) -> void:
	var view: KFChunkView = _chunk_views.get(chunk.id)
	if view != null:
		view.queue_free()
		_chunk_views.erase(chunk.id)
	var t: float = KFBlocks.TILE
	var per_cell: int = clampi(60 / maxi(1, chunk.cells.size()), 2, 8)
	for e: Vector3i in chunk.cells:
		var center: Vector2 = chunk.pos + Vector2(e.x * t + t * 0.5, e.y * t + t * 0.5)
		effects.burst(center, KFBlocks.debris_colors(e.z), per_cell, 80.0, 4.0)
	var r: Rect2 = chunk.world_rect()
	effects.puff(Vector2(r.get_center().x, r.end.y), clampi(chunk.cells.size(), 4, 16), r.size.x * 0.5 + 4.0)
	camera.add_shake(clampf(1.0 + chunk.cells.size() / 5.0, 1.0, 5.0))


static func _grow(current: Rect2i, extra: Rect2i, has_current: bool) -> Rect2i:
	return current.merge(extra) if has_current else extra
