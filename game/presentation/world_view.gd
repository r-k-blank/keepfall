class_name KFWorldView
extends Node2D
## Presentation root inside the pixel viewport. Reads the session every frame
## and reacts to its events; it never changes simulation state.

var session: KFSession
var terrain: KFTerrainView
var background: KFBackgroundView
var effects: KFEffects
var marker: KFTargetMarker
var light: KFLightMap
var light_view: KFLightView
var camera: KFGameCamera
var characters: Array[KFCharacterView] = []
var _chunk_views: Dictionary = {}


func setup(source: KFSession) -> void:
	session = source
	background = KFBackgroundView.new()
	add_child(background)
	background.setup(session.spawn.y)
	terrain = KFTerrainView.new()
	add_child(terrain)
	terrain.setup(session.world)
	for p: KFPlayerSim in session.players:
		var view: KFCharacterView = KFCharacterView.new()
		add_child(view)
		view.setup(KFTeams.NAMES[p.team])
		characters.append(view)
	effects = KFEffects.new()
	add_child(effects)
	effects.setup(session.world)
	light = KFLightMap.new()
	light.setup(session.world)
	light_view = KFLightView.new()
	add_child(light_view)
	light_view.setup(light)
	marker = KFTargetMarker.new()
	add_child(marker)
	camera = KFGameCamera.new()
	camera.bounds = Rect2(0, 0, session.world.width * KFBlocks.TILE, session.world.height * KFBlocks.TILE)
	add_child(camera)
	camera.snap_to(session.players[0].pos)


func consume(events: Array[Dictionary]) -> void:
	var dirty: Array[Vector2i] = session.world.take_dirty()
	if not dirty.is_empty():
		terrain.apply_dirty(dirty)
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
	if light_changed:
		light_view.refresh(light_rect)


func _process(delta: float) -> void:
	for i: int in characters.size():
		characters[i].sync(session.players[i])
	for chunk: KFFallingChunk in session.chunks:
		var view: KFChunkView = _chunk_views.get(chunk.id)
		if view != null:
			view.sync()
	var player: KFPlayerSim = session.players[0]
	camera.follow(player.pos, player.facing, delta)
	background.update_view(camera.view_rect())
	marker.sync(player, delta)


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
	camera.add_shake(clampf(1.0 + chunk.cells.size() / 5.0, 1.0, 5.0))


static func _grow(current: Rect2i, extra: Rect2i, has_current: bool) -> Rect2i:
	return current.merge(extra) if has_current else extra
