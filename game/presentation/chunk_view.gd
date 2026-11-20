class_name KFChunkView
extends Node2D
## Draws a falling chunk with the same autotiled look as the terrain.

var chunk: KFFallingChunk
var texture: Texture2D
var _tiles: Array[Dictionary] = []


func setup(source: KFFallingChunk, terrain_texture: Texture2D) -> void:
	chunk = source
	texture = terrain_texture
	z_index = 2
	var occupied: Dictionary = {}
	for e: Vector3i in chunk.cells:
		occupied[Vector2i(e.x, e.y)] = e.z
	var t: int = KFBlocks.TILE
	for e: Vector3i in chunk.cells:
		var mask: int = 0
		var sides: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
		for bit: int in 4:
			var n: Vector2i = Vector2i(e.x, e.y) + sides[bit]
			var other: int = int(occupied.get(n, KFBlocks.AIR))
			if not KFBlocks.joins(e.z, other):
				mask |= 1 << bit
		var row: int = KFBlocks.ATLAS_ROW[e.z] * KFBlocks.ATLAS_VARIANTS
		_tiles.append({"dest": Rect2(e.x * t, e.y * t, t, t), "src": Rect2(mask * t, row * t, t, t)})
	sync()


func sync() -> void:
	position = chunk.prev_pos.lerp(chunk.pos, Engine.get_physics_interpolation_fraction()).round()


func _draw() -> void:
	for tile: Dictionary in _tiles:
		draw_texture_rect_region(texture, tile["dest"], tile["src"])
