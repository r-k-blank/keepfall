class_name KFTerrainView
extends Node2D
## Draws back walls, blocks, decorations, foliage and crack overlays with
## TileMapLayers. Autotiling: the atlas column is a 4-bit mask of exposed
## sides, computed here from KFBlocks.joins; the row is material * variants +
## the variant of the cell (see variant()).

const GEN: String = "res://game/assets/generated/"
const CRACKS_PATH: String = GEN + "cracks.png"
const FOLIAGE_SHADER: String = "res://game/presentation/foliage.gdshader"
const SWAY_SHADER: String = "res://game/presentation/sway.gdshader"
const SOURCE_TERRAIN: int = 0
const SOURCE_CRACKS: int = 1
const SOURCE_DECO: int = 2
## Decoration sprites (tools/pixelforge/deco.py).
const DECO_TUFTS: Array[int] = [0, 1, 2, 3]
const DECO_FLOWERS: Array[int] = [4, 5, 6, 7]
const DECO_PEBBLE: int = 8
const DECO_MUSHROOM: int = 9
const DECO_STALAGMITE: int = 10
const DECO_RUBBLE: int = 11
const DECO_GLOW: int = 12
const DECO_STALACTITE: int = 13
const DECO_ROOTS: int = 14
const DECO_VINE: int = 15
const DECO_COUNT: int = 16
const FOLIAGE_SIZE: int = 16
const FOLIAGE_VARIANTS: int = 6
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var world: KFWorldGrid
var terrain_texture: Texture2D
var foliage_texture: Texture2D
var back_layer: TileMapLayer
var block_layer: TileMapLayer
var crack_layer: TileMapLayer
var deco_layer: TileMapLayer
var foliage_layer: TileMapLayer
var _foliage_material: ShaderMaterial
var _atlas: TileSetAtlasSource

static var _tilesets: Dictionary = {}


## File suffix of a biome's generated art ("" for Greenvale).
static func biome_suffix(biome: String) -> String:
	return "" if biome == "greenvale" else "_" + biome


static func load_art(art: String, biome: String) -> Texture2D:
	var path: String = GEN + art + biome_suffix(biome) + ".png"
	if not ResourceLoader.exists(path):
		path = GEN + art + ".png"
	return load(path)


func setup(grid: KFWorldGrid, biome: String = "greenvale") -> void:
	world = grid
	terrain_texture = load_art("terrain", biome)
	foliage_texture = load_art("foliage", biome)
	var tileset: TileSet = _tileset(biome)
	_atlas = tileset.get_source(SOURCE_TERRAIN) as TileSetAtlasSource
	back_layer = _layer(tileset, -2)
	deco_layer = _layer(tileset, -1)
	var sway: ShaderMaterial = ShaderMaterial.new()
	sway.shader = load(SWAY_SHADER)
	deco_layer.material = sway
	block_layer = _layer(tileset, 0)
	crack_layer = _layer(tileset, 1)
	_setup_foliage()
	for y: int in world.height:
		for x: int in world.width:
			var wall: int = world.get_wall(x, y)
			# walls behind solid rock are never seen: filled in when dug free
			if wall != KFBlocks.Wall.NONE and not KFBlocks.is_natural(world.get_block(x, y)):
				_set_tile(back_layer, Vector2i(x, y), _wall_coords(x, y, wall))
			_update_block(x, y)
			_update_deco(x, y)


## Tile sets are kept per biome: building one is the slowest part of loading a
## match. Terrain tiles are created on first use (the atlas holds thousands).
func _tileset(biome: String) -> TileSet:
	if _tilesets.has(biome):
		return _tilesets[biome]
	var tileset: TileSet = TileSet.new()
	tileset.tile_size = Vector2i(KFBlocks.TILE, KFBlocks.TILE)
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = terrain_texture
	atlas.texture_region_size = Vector2i(KFBlocks.TILE, KFBlocks.TILE)
	tileset.add_source(atlas, SOURCE_TERRAIN)
	var cracks: TileSetAtlasSource = TileSetAtlasSource.new()
	cracks.texture = load(CRACKS_PATH)
	cracks.texture_region_size = Vector2i(KFBlocks.TILE, KFBlocks.TILE)
	for i: int in 3:
		cracks.create_tile(Vector2i(i, 0))
	tileset.add_source(cracks, SOURCE_CRACKS)
	var deco: TileSetAtlasSource = TileSetAtlasSource.new()
	deco.texture = load_art("deco", biome)
	deco.texture_region_size = Vector2i(KFBlocks.TILE, KFBlocks.TILE)
	for i: int in DECO_COUNT:
		deco.create_tile(Vector2i(i, 0))
	tileset.add_source(deco, SOURCE_DECO)
	_tilesets[biome] = tileset
	return tileset


func _set_tile(layer: TileMapLayer, cell: Vector2i, coords: Vector2i) -> void:
	if not _atlas.has_tile(coords):
		_atlas.create_tile(coords)
	layer.set_cell(cell, SOURCE_TERRAIN, coords)


## Leaf clusters are 16x16 and centred on their cell, so neighbours overlap
## into lush crowns. They sway in the wind and thin out around the player.
func _setup_foliage() -> void:
	var tileset: TileSet = TileSet.new()
	tileset.tile_size = Vector2i(KFBlocks.TILE, KFBlocks.TILE)
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = foliage_texture
	source.texture_region_size = Vector2i(FOLIAGE_SIZE, FOLIAGE_SIZE)
	for tone: int in 3:
		for v: int in FOLIAGE_VARIANTS:
			source.create_tile(Vector2i(v, tone))
	tileset.add_source(source, 0)
	foliage_layer = _layer(tileset, 6)
	_foliage_material = ShaderMaterial.new()
	_foliage_material.shader = load(FOLIAGE_SHADER)
	foliage_layer.material = _foliage_material


## The crown thins around the focused player while they are inside it.
func set_focus(at: Vector2) -> void:
	var c: Vector2i = KFWorldGrid.cell_at(at + Vector2(0, -10))
	var inside: bool = false
	for y: int in range(c.y - 1, c.y + 3):
		inside = inside or world.get_block(c.x, y) == KFBlocks.LEAVES
	_foliage_material.set_shader_parameter("focus", at + Vector2(0, -10) if inside else Vector2(-9999, -9999))


func apply_dirty(cells: Array[Vector2i]) -> void:
	var touched: Dictionary = {}
	for c: Vector2i in cells:
		touched[c] = true
		for d: Vector2i in SIDES:
			touched[c + d] = true
	for c: Vector2i in touched:
		if world.in_bounds(c.x, c.y):
			_update_block(c.x, c.y)
			_update_deco(c.x, c.y)


func _layer(tileset: TileSet, z: int) -> TileMapLayer:
	var layer: TileMapLayer = TileMapLayer.new()
	layer.tile_set = tileset
	layer.z_index = z
	add_child(layer)
	return layer


func _wall_coords(x: int, y: int, wall: int) -> Vector2i:
	return Vector2i(0, KFBlocks.WALL_ATLAS_ROW[wall] * KFBlocks.ATLAS_VARIANTS + variant(x, y))


func _update_block(x: int, y: int) -> void:
	var cell: Vector2i = Vector2i(x, y)
	var id: int = world.get_block(x, y)
	if id == KFBlocks.AIR:
		var wall: int = world.get_wall(x, y)
		if wall != KFBlocks.Wall.NONE and back_layer.get_cell_source_id(cell) < 0:
			_set_tile(back_layer, cell, _wall_coords(x, y, wall))
		block_layer.erase_cell(cell)
		crack_layer.erase_cell(cell)
		foliage_layer.erase_cell(cell)
		return
	_set_tile(block_layer, cell, atlas_coords(world, x, y, id))
	if id == KFBlocks.LEAVES:
		foliage_layer.set_cell(cell, 0, foliage_coords(world, x, y))
	else:
		foliage_layer.erase_cell(cell)
	var dmg: int = world.get_damage(x, y)
	var hp: int = KFBlocks.HP[id]
	if dmg > 0 and hp > 0:
		crack_layer.set_cell(cell, SOURCE_CRACKS, Vector2i(mini(2, (dmg * 3) / hp), 0))
	else:
		crack_layer.erase_cell(cell)


func _update_deco(x: int, y: int) -> void:
	var d: int = deco_for(world, x, y)
	if d < 0:
		deco_layer.erase_cell(Vector2i(x, y))
	else:
		deco_layer.set_cell(Vector2i(x, y), SOURCE_DECO, Vector2i(d, 0))


static func atlas_coords(grid: KFWorldGrid, x: int, y: int, id: int) -> Vector2i:
	var mask: int = 0
	if not KFBlocks.joins(id, grid.get_block(x, y - 1)):
		mask |= 1
	if not KFBlocks.joins(id, grid.get_block(x + 1, y)):
		mask |= 2
	if not KFBlocks.joins(id, grid.get_block(x, y + 1)):
		mask |= 4
	if not KFBlocks.joins(id, grid.get_block(x - 1, y)):
		mask |= 8
	return Vector2i(mask, KFBlocks.ATLAS_ROW[id] * KFBlocks.ATLAS_VARIANTS + variant(x, y))


## Quarter of the 16x16 macro texture, from one of two texture sets.
static func variant(x: int, y: int) -> int:
	var macro_set: int = ((((x >> 1) * 73856093) ^ ((y >> 1) * 19349663)) >> 3) & 1
	return macro_set * 4 + (x & 1) + 2 * (y & 1)


## Cluster (variant, tone): lit where the sky is above, shaded underneath.
static func foliage_coords(grid: KFWorldGrid, x: int, y: int) -> Vector2i:
	var tone: int = 1
	if grid.get_block(x, y - 1) != KFBlocks.LEAVES:
		tone = 0
	elif grid.get_block(x, y + 1) != KFBlocks.LEAVES:
		tone = 2
	return Vector2i((((x * 40503) ^ (y * 60493)) & 0x7FFFFFFF) % FOLIAGE_VARIANTS, tone)


## Decoration sprite for an air cell next to natural ground, or -1: meadows
## under the open sky, rubble, stalactites and roots in caves. Deterministic
## per cell, so every client draws the same world.
static func deco_for(grid: KFWorldGrid, x: int, y: int) -> int:
	if grid.get_block(x, y) != KFBlocks.AIR:
		return -1
	var below: int = grid.get_block(x, y + 1)
	var above: int = grid.get_block(x, y - 1)
	var roll: int = (((x * 92837111) ^ (y * 689287499) ^ 0x5bd1e995) & 0x7FFFFFFF) % 100
	var wall: int = grid.get_wall(x, y)
	if wall == KFBlocks.Wall.DIRT or wall == KFBlocks.Wall.STONE or wall == KFBlocks.Wall.WOOD:
		return _cave_deco(below, above, roll)
	if below == KFBlocks.DIRT:
		if roll < 42:
			return DECO_TUFTS[roll % 4]
		if roll < 54:
			return DECO_FLOWERS[(roll >> 1) % 4]
		if roll < 56:
			return DECO_MUSHROOM
		if roll < 59:
			return DECO_PEBBLE
	elif below == KFBlocks.STONE and roll < 12:
		return DECO_PEBBLE
	return -1


static func _cave_deco(below: int, above: int, roll: int) -> int:
	var on_floor: bool = below == KFBlocks.STONE or below == KFBlocks.DIRT or KFBlocks.is_ore(below)
	if on_floor:
		if roll < 9:
			return DECO_STALAGMITE
		if roll < 18:
			return DECO_RUBBLE
		if roll < 25:
			return DECO_GLOW
		if roll < 30:
			return DECO_PEBBLE
	if above == KFBlocks.STONE or KFBlocks.is_ore(above):
		if roll >= 80:
			return DECO_STALACTITE if roll < 94 else DECO_VINE
	elif above == KFBlocks.DIRT and roll >= 62:
		return DECO_ROOTS if roll < 88 else DECO_VINE
	return -1
