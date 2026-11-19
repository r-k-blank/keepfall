extends SceneTree
## The cave decoration must stay behind gameplay, survive digging, and keep
## its palette/collision data independent of the foreground terrain tiles.

const CaveDetail = preload("res://game/render/cave_detail.gd")
const Generator = preload("res://game/core/world_generator.gd")
const WorldArt = preload("res://game/render/world_art.gd")

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _run() -> void:
	var world = Generator.generate("MOARA-2026")
	var before: PackedInt32Array = world.cells.duplicate()
	var art = WorldArt.new()
	art.configure(load("res://game/assets/terrain-props-v2.png") as Texture2D)
	var front: TileSet = art.create_tileset()
	var cave = CaveDetail.new()
	root.add_child(cave)
	cave.configure(world, front)
	await process_frame
	_check(world.cells == before, "Decorating the cave must not alter terrain or navigation geometry")
	_check(not cave.is_processing() and not cave.is_physics_processing(), "Cave decoration must not run a per-frame update loop")
	_check(not cave.backwall.collision_enabled and not cave.backwall.navigation_enabled, "The decorative wall must not obstruct movement or navigation")
	_check(cave.backwall.tile_set != front, "The cave palette must not mutate the shared foreground tile set")
	_check(cave.backwall.tile_set.get_physics_layers_count() == 0, "Backwall tiles must have no physics layers")
	_check(cave.backwall.get_cell_source_id(Vector2i(29, 33)) == 0, "The main gallery must contain textured backwall")
	_check(cave.backwall.get_cell_source_id(Vector2i(8, 8)) == -1, "Open sky must remain free of cave backwall")
	_check(cave.backwall.get_cell_source_id(Vector2i(10, 36)) == 0, "Undug ground must already have a background to reveal when excavated")
	_check(cave._lamps.size() == 2, "The cave entrance and resource cache must each receive a lantern accent")
	for point: Vector2 in cave._lamps:
		_check(world.get_cell(Vector2i((point / 16).floor())) == 0, "Lanterns must be placed in visible air rather than inside solid terrain")
	_check(not cave._strata.is_empty() and not cave._ceiling_rocks.is_empty(), "The gallery must include cached geological detail")
	var wall_source: TileSetAtlasSource = cave.backwall.tile_set.get_source(0) as TileSetAtlasSource
	var back_image: Image = wall_source.texture.get_image()
	var maximum_light: float = 0.0
	for y: int in range(back_image.get_height()):
		for x: int in range(back_image.get_width()):
			var color: Color = back_image.get_pixel(x, y)
			maximum_light = maxf(maximum_light, maxf(color.r, maxf(color.g, color.b)))
	_check(maximum_light < 0.5, "The background must stay substantially darker than solid foreground blocks")
	var cached_tileset: TileSet = cave.backwall.tile_set
	var first_lamps: Array = cave._lamps.duplicate()
	var first_cells: Array[Vector2i] = cave.backwall.get_used_cells()
	cave.configure(world, front)
	_check(cave.backwall.tile_set == cached_tileset, "Reloading a world with the same artwork must reuse the baked wall texture")
	_check(cave._lamps == first_lamps and cave.backwall.get_used_cells() == first_cells, "Repeated configuration must produce identical static decoration")
	_check(world.cells == before, "Repeated configuration must also leave gameplay state unchanged")
	cave.queue_free()
	await process_frame
	print("Cave detail: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
