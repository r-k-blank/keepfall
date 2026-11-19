class_name PACaveDetail
extends Node2D
## Static decorative cave wall. It deliberately has no gameplay collision.
## Backwall cells also sit behind solid ground, so digging reveals the cached
## wall without rebuilding it. configure() is needed only for a new/loaded world.

const WorldData = preload("res://game/core/world_state.gd")
const CELL: int = 16
const WALL_RESOLUTION: int = 32

var backwall: TileMapLayer
var _wall_tileset: TileSet
var _source_tileset: TileSet
var _strata: Array[PackedVector2Array] = []
var _ceiling_rocks: Array[PackedVector2Array] = []
var _floor_rocks: Array[PackedVector2Array] = []
var _lamps: Array[Vector2] = []
var _mineral_flecks: Array[Vector2] = []


func _init() -> void:
	z_index = -2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)
	set_physics_process(false)
	backwall = TileMapLayer.new()
	backwall.name = "DecorativeBackwall"
	backwall.show_behind_parent = true
	backwall.collision_enabled = false
	backwall.navigation_enabled = false
	backwall.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	backwall.scale = Vector2.ONE * (float(CELL) / WALL_RESOLUTION)
	add_child(backwall)


func configure(world: WorldData, tileset: TileSet) -> void:
	if _source_tileset != tileset or _wall_tileset == null:
		_source_tileset = tileset
		_wall_tileset = _make_wall_tileset(tileset)
	backwall.tile_set = _wall_tileset
	backwall.clear()
	_strata.clear()
	_ceiling_rocks.clear()
	_floor_rocks.clear()
	_lamps.clear()
	_mineral_flecks.clear()
	if world == null or _wall_tileset == null:
		queue_redraw()
		return
	for x: int in range(world.width):
		# A real earth/stone ceiling can begin above the old flat y=480 cut.
		# Timber platforms alone must not create a wall in the open sky.
		var first_wall: int = mini(30, world.height)
		for y: int in range(16, mini(30, world.height)):
			var masonry: bool = false
			for tower: Rect2i in world.metadata.get("tower_rects", []):
				if tower.has_point(Vector2i(x, y)):
					masonry = true
			if masonry:
				continue
			if world.get_cell(Vector2i(x, y)) in [WorldData.Cell.DIRT, WorldData.Cell.STONE, WorldData.Cell.BEDROCK]:
				first_wall = y
				break
		for y: int in range(first_wall, world.height):
			# Broad geological patches, rather than independent noisy tile choices.
			var region: int = _mix(x / 9, y / 3)
			var variant: int = 1 if region % 5 < 3 else 0
			if region % 11 == 0:
				variant = 2
			elif region % 13 == 0:
				variant = 3
			backwall.set_cell(Vector2i(x, y), 0, Vector2i(variant, 0))
	_cache_details(world)
	queue_redraw()


func _make_wall_tileset(front: TileSet) -> TileSet:
	if front == null or front.get_source_count() == 0:
		return null
	var source: TileSetAtlasSource = front.get_source(front.get_source_id(0)) as TileSetAtlasSource
	if source == null or source.texture == null:
		return null
	var image: Image = source.texture.get_image()
	if image == null or image.is_empty():
		return null
	if image.is_compressed() and image.decompress() != OK:
		return null
	var packed: Image = Image.create(WALL_RESOLUTION * 4, WALL_RESOLUTION, false, Image.FORMAT_RGBA8)
	var materials: Array[int] = [2, 1, 2, 3]
	for variant: int in range(4):
		var material: int = materials[variant]
		var region_size: Vector2i = source.texture_region_size
		var source_rect: Rect2i = Rect2i(Vector2i(material * region_size.x, 0), region_size)
		if not Rect2i(Vector2i.ZERO, image.get_size()).encloses(source_rect):
			return null
		var tile: Image = image.get_region(source_rect)
		tile.resize(WALL_RESOLUTION, WALL_RESOLUTION, Image.INTERPOLATE_BILINEAR)
		# Bake the palette once, avoiding a full-screen shader or dynamic lights on
		# low-end Android. Luminance keeps texture but removes foreground colours.
		for y: int in range(WALL_RESOLUTION):
			for x: int in range(WALL_RESOLUTION):
				var color: Color = tile.get_pixel(x, y)
				var light: float = color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
				if color.a < 0.5:
					light = 0.42
				var shade: Color = Color(0.145 + light * 0.22, 0.17 + light * 0.23, 0.175 + light * 0.24, 1.0)
				if variant == 1:
					shade = shade.lerp(Color(0.25, 0.24, 0.215), 0.20)
				elif variant == 2:
					shade = shade.lightened(0.025)
				elif variant == 3:
					shade = shade.darkened(0.10)
				packed.set_pixel(variant * WALL_RESOLUTION + x, y, shade)
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = ImageTexture.create_from_image(packed)
	atlas.texture_region_size = Vector2i(WALL_RESOLUTION, WALL_RESOLUTION)
	for variant: int in range(4):
		atlas.create_tile(Vector2i(variant, 0))
	var result: TileSet = TileSet.new()
	result.tile_size = Vector2i(WALL_RESOLUTION, WALL_RESOLUTION)
	result.add_source(atlas, 0)
	return result


func _cache_details(world: WorldData) -> void:
	for band: int in range(6):
		var points: PackedVector2Array = PackedVector2Array()
		for x: int in range(0, world.width * CELL + 49, 48):
			var step: int = _mix(x / 48, band + 17) % 9 - 4
			points.append(Vector2(x, 497 + band * 35 + step))
		_strata.append(points)
	for y: int in range(29, world.height - 1):
		for x: int in range(1, world.width - 1):
			var cell: Vector2i = Vector2i(x, y)
			if world.get_cell(cell) != WorldData.Cell.AIR or world.is_hydraulic(cell):
				continue
			var random: int = _mix(x, y)
			var point: Vector2 = Vector2(cell * CELL)
			var above: int = world.get_cell(cell + Vector2i.UP)
			if above in [WorldData.Cell.DIRT, WorldData.Cell.STONE] and random % 3 == 0:
				var length: float = 4.0 + random % 8
				_ceiling_rocks.append(PackedVector2Array([point + Vector2(1, 0), point + Vector2(13, 0), point + Vector2(9, length + 3), point + Vector2(6, length)]))
			if world.is_solid(cell + Vector2i.DOWN) and random % 4 == 0:
				_floor_rocks.append(PackedVector2Array([point + Vector2(1, 16), point + Vector2(4, 12), point + Vector2(10, 10), point + Vector2(15, 16)]))
	for landmark: Dictionary in world.metadata.get("landmarks", []):
		var kind: String = str(landmark.get("kind", ""))
		if kind not in ["cave_mouth", "resource_cache"]:
			continue
		var ground: Vector2 = landmark["position"]
		var candidate: Vector2 = ground + (Vector2(-35, -30) if kind == "resource_cache" else Vector2(14, -25))
		for offset: Vector2 in [Vector2.ZERO, Vector2(16, 0), Vector2(-16, 0), Vector2(0, -16)]:
			var point: Vector2 = candidate + offset
			if world.get_cell(Vector2i((point / CELL).floor())) == WorldData.Cell.AIR:
				_lamps.append(point.round())
				if kind == "resource_cache":
					_mineral_flecks.append(point + Vector2(38, 14))
					_mineral_flecks.append(point + Vector2(44, 18))
				break


func _draw() -> void:
	# Godot retains these draw commands. No process loop, cell traversal or
	# redraw is performed while the camera/player moves.
	for line: PackedVector2Array in _strata:
		draw_polyline(line, Color(0.11, 0.14, 0.15, 0.34), 2.0)
		draw_polyline(line, Color(0.43, 0.49, 0.45, 0.15), 1.0)
	for rock: PackedVector2Array in _ceiling_rocks:
		draw_colored_polygon(rock, Color("354440"))
	for rock: PackedVector2Array in _floor_rocks:
		draw_colored_polygon(rock, Color("40504b"))
	for point: Vector2 in _lamps:
		for ring: int in range(6, 0, -1):
			draw_circle(point, float(ring * 5), Color(0.95, 0.61, 0.28, 0.016 + (6 - ring) * 0.005))
		draw_rect(Rect2(point + Vector2(-7, -4), Vector2(9, 2)), Color("51412e"))
		draw_rect(Rect2(point + Vector2(-3, -5), Vector2(6, 10)), Color("172527"))
		draw_rect(Rect2(point + Vector2(-2, -3), Vector2(4, 6)), Color("c4954e"))
		draw_rect(Rect2(point + Vector2(-1, -2), Vector2(2, 4)), Color("ffe0a1"))
		draw_rect(Rect2(point + Vector2(-2, 4), Vector2(4, 1)), Color("7b6542"))
	for point: Vector2 in _mineral_flecks:
		draw_rect(Rect2(point, Vector2(2, 3)), Color(0.40, 0.61, 0.57, 0.6))
		draw_rect(Rect2(point + Vector2(2, 1), Vector2(1, 1)), Color(0.63, 0.75, 0.63, 0.5))


static func _mix(x: int, y: int) -> int:
	return absi(((x * 374761393) ^ (y * 668265263)) % 2147483647)
