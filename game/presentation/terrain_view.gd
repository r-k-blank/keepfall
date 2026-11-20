class_name KFTerrainView
extends Node2D
## Draws back walls, blocks, surface decorations and crack overlays with TileMapLayers.
## Autotiling: the atlas column is a 4-bit mask of exposed sides, computed here
## from KFBlocks.joins; the row is material * variants + a per-cell hash.

const TERRAIN_PATH: String = "res://game/assets/generated/terrain.png"
const CRACKS_PATH: String = "res://game/assets/generated/cracks.png"
const DECO_PATH: String = "res://game/assets/generated/deco.png"
const SOURCE_TERRAIN: int = 0
const SOURCE_CRACKS: int = 1
const SOURCE_DECO: int = 2
## Decoration sprites (tools/pixelforge/deco.py): tufts, flowers, pebble, mushroom.
const DECO_TUFTS: Array[int] = [0, 1, 2]
const DECO_FLOWERS: Array[int] = [3, 4, 5]
const DECO_PEBBLE: int = 6
const DECO_MUSHROOM: int = 7
const DECO_COUNT: int = 8
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var world: KFWorldGrid
var terrain_texture: Texture2D
var back_layer: TileMapLayer
var block_layer: TileMapLayer
var crack_layer: TileMapLayer
var deco_layer: TileMapLayer


func setup(grid: KFWorldGrid, biome: String = "greenvale") -> void:
	world = grid
	var path: String = TERRAIN_PATH.replace("terrain.png", "terrain_frost.png") if biome == "frostpeak" else TERRAIN_PATH
	terrain_texture = load(path)
	var tileset: TileSet = TileSet.new()
	tileset.tile_size = Vector2i(KFBlocks.TILE, KFBlocks.TILE)
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = terrain_texture
	atlas.texture_region_size = Vector2i(KFBlocks.TILE, KFBlocks.TILE)
	for row: int in terrain_texture.get_height() / KFBlocks.TILE:
		for col: int in 16:
			atlas.create_tile(Vector2i(col, row))
	tileset.add_source(atlas, SOURCE_TERRAIN)
	var cracks: TileSetAtlasSource = TileSetAtlasSource.new()
	cracks.texture = load(CRACKS_PATH)
	cracks.texture_region_size = Vector2i(KFBlocks.TILE, KFBlocks.TILE)
	for i: int in 3:
		cracks.create_tile(Vector2i(i, 0))
	tileset.add_source(cracks, SOURCE_CRACKS)
	var deco: TileSetAtlasSource = TileSetAtlasSource.new()
	deco.texture = load(DECO_PATH.replace("deco.png", "deco_frost.png") if biome == "frostpeak" else DECO_PATH)
	deco.texture_region_size = Vector2i(KFBlocks.TILE, KFBlocks.TILE)
	for i: int in DECO_COUNT:
		deco.create_tile(Vector2i(i, 0))
	tileset.add_source(deco, SOURCE_DECO)
	back_layer = _layer(tileset, -2)
	deco_layer = _layer(tileset, -1)
	block_layer = _layer(tileset, 0)
	crack_layer = _layer(tileset, 1)
	for y: int in world.height:
		for x: int in world.width:
			var wall: int = world.get_wall(x, y)
			if wall != KFBlocks.Wall.NONE:
				back_layer.set_cell(Vector2i(x, y), SOURCE_TERRAIN, Vector2i(0, KFBlocks.WALL_ATLAS_ROW[wall] * KFBlocks.ATLAS_VARIANTS + variant(x, y)))
			_update_block(x, y)
			_update_deco(x, y)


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


func _update_block(x: int, y: int) -> void:
	var cell: Vector2i = Vector2i(x, y)
	var id: int = world.get_block(x, y)
	if id == KFBlocks.AIR:
		block_layer.erase_cell(cell)
		crack_layer.erase_cell(cell)
		return
	block_layer.set_cell(cell, SOURCE_TERRAIN, atlas_coords(world, x, y, id))
	var dmg: int = world.get_damage(x, y)
	var hp: int = KFBlocks.HP[id]
	if dmg > 0 and hp > 0:
		crack_layer.set_cell(cell, SOURCE_CRACKS, Vector2i(mini(2, (dmg * 3) / hp), 0))
	else:
		crack_layer.erase_cell(cell)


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


static func variant(x: int, y: int) -> int:
	return (((x * 73856093) ^ (y * 19349663)) & 0x7FFFFFFF) % KFBlocks.ATLAS_VARIANTS


func _update_deco(x: int, y: int) -> void:
	var d: int = deco_for(world, x, y)
	if d < 0:
		deco_layer.erase_cell(Vector2i(x, y))
	else:
		deco_layer.set_cell(Vector2i(x, y), SOURCE_DECO, Vector2i(d, 0))


## Decoration sprite for an open-sky air cell above natural ground, or -1.
## Deterministic per cell, so every client draws the same meadow.
static func deco_for(grid: KFWorldGrid, x: int, y: int) -> int:
	if grid.get_block(x, y) != KFBlocks.AIR or grid.get_wall(x, y) != KFBlocks.Wall.NONE:
		return -1
	var below: int = grid.get_block(x, y + 1)
	var roll: int = (((x * 92837111) ^ (y * 689287499) ^ 0x5bd1e995) & 0x7FFFFFFF) % 100
	if below == KFBlocks.DIRT:
		if roll < 40:
			return DECO_TUFTS[roll % 3]
		if roll < 52:
			return DECO_FLOWERS[roll % 3]
		if roll < 54:
			return DECO_MUSHROOM
		if roll < 57:
			return DECO_PEBBLE
	elif below == KFBlocks.STONE and roll < 12:
		return DECO_PEBBLE
	return -1