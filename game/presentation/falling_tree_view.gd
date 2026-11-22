class_name KFFallingTreeView
extends Node2D
## A felled tree toppling around its stump: creaks, speeds up, bounces once on
## the ground and fades. Pure decoration; the session strikes players itself.

const REST: float = 0.8

var dir: float = 1.0
var _cells: Array[Vector3i] = []
var _terrain: Texture2D
var _foliage: Texture2D
var _time: float = 0.0


func setup(cell: Vector2i, cells: Array, toward: int, terrain: Texture2D, foliage: Texture2D) -> void:
	for c: Vector3i in cells:
		_cells.append(c)
	dir = float(toward)
	_terrain = terrain
	_foliage = foliage
	var t: float = KFBlocks.TILE
	position = Vector2(cell.x * t + t * 0.5, (cell.y + 1) * t)
	z_index = 6


func _process(delta: float) -> void:
	_time += delta
	var fall: float = KFSession.TREE_FALL_TIME
	if _time < fall:
		var k: float = _time / fall
		rotation = dir * (PI * 0.5 - 0.04) * pow(k, 3.2)
	else:
		var after: float = _time - fall
		rotation = dir * (PI * 0.5 - 0.04 - 0.09 * absf(sin(after * 14.0)) * exp(-after * 9.0))
		modulate.a = clampf(1.0 - (after - REST * 0.35) / (REST * 0.65), 0.0, 1.0)
		if after > REST:
			queue_free()


func _draw() -> void:
	var t: float = KFBlocks.TILE
	for c: Vector3i in _cells:
		if c.z != KFBlocks.TRUNK:
			continue
		var row: int = KFBlocks.ATLAS_ROW[c.z] * KFBlocks.ATLAS_VARIANTS + (c.y & 7)
		draw_texture_rect_region(_terrain, Rect2(c.x * t - t * 0.5, (c.y - 1) * t, t, t), Rect2(10.0 * t, row * t, t, t))
	var f: float = KFTerrainView.FOLIAGE_SIZE
	for c: Vector3i in _cells:
		if c.z != KFBlocks.LEAVES:
			continue
		var v: int = absi(c.x * 7 + c.y * 13) % KFTerrainView.FOLIAGE_VARIANTS
		var tone: int = 0 if absi(c.x + c.y) % 3 == 0 else 1
		draw_texture_rect_region(_foliage, Rect2(c.x * t - f * 0.5, (c.y - 0.5) * t - f * 0.5, f, f), Rect2(v * f, tone * f, f, f))
