class_name PAFortBackground
extends Node2D
## Static cutaway wall behind genuine, editable fort blocks.
var wall: TileMapLayer
var rooms: Array[Rect2] = []

func _init() -> void:
	z_index = -2
	wall = TileMapLayer.new()
	wall.collision_enabled = false
	wall.navigation_enabled = false
	wall.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wall.modulate = Color(0.48, 0.51, 0.48)
	wall.show_behind_parent = true
	add_child(wall)
	set_process(false)

func configure(world, tileset: TileSet) -> void:
	wall.clear()
	wall.tile_set = tileset
	wall.scale = Vector2.ONE * 16.0 / tileset.tile_size.x
	rooms.clear()
	for rect: Rect2 in world.metadata.get("fort_backgrounds", []):
		rooms.append(rect)
		for x: int in range(floori(rect.position.x / 16), ceili(rect.end.x / 16)):
			for y: int in range(floori(rect.position.y / 16), ceili(rect.end.y / 16)):
				wall.set_cell(Vector2i(x, y), 0, Vector2i(2, 1))
	queue_redraw()

func _draw() -> void:
	for room: Rect2 in rooms:
		# Wooden floor beams and recessed arrow slits add depth, without hiding
		# the foreground stone, ladder or its openings.
		for y: int in range(int(room.position.y) + 32, int(room.end.y), 48):
			draw_rect(Rect2(room.position.x + 16, y, room.size.x - 32, 4), Color("514331"))
			draw_line(Vector2(room.position.x + 16, y), Vector2(room.end.x - 16, y), Color("89714c"), 1)
		for x: int in range(int(room.position.x) + 32, int(room.end.x) - 16, 48):
			var top: Vector2 = Vector2(x, room.position.y + 12)
			draw_rect(Rect2(top - Vector2(2, 2), Vector2(8, 21)), Color("605c49"))
			draw_rect(Rect2(top, Vector2(4, 17)), Color("17282c"))
			draw_rect(Rect2(top + Vector2(1, 1), Vector2(2, 13)), Color("79958d"))
