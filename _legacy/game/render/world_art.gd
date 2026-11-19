class_name PAWorldArt
extends RefCounted
## The source painting supplies natural materials and scenery. Construction
## pieces are authored on a 64 px grid so connected 16-world-pixel cells meet
## exactly, without the transparent padding of isolated prop illustrations.

const TILE_RESOLUTION: int = 64
var texture: Texture2D
var cell_size: Vector2

func configure(source: Texture2D) -> void:
	texture = source
	cell_size = source.get_size() / 4.0 if source != null else Vector2.ZERO

func create_tileset() -> TileSet:
	if texture == null:
		return null
	var original: Image = texture.get_image()
	if original.is_compressed():
		original.decompress()
	var packed: Image = Image.create(TILE_RESOLUTION * 8, TILE_RESOLUTION * 4, false, Image.FORMAT_RGBA8)
	packed.fill(Color.TRANSPARENT)
	var frames: Dictionary = {1: Vector2i(1, 0), 2: Vector2i(2, 0), 3: Vector2i(3, 0), 4: Vector2i(0, 1), 5: Vector2i(1, 1), 6: Vector2i(2, 1), 7: Vector2i(3, 1)}
	for kind: int in range(1, 8):
		_pack_tile(original, packed, frames[kind], Vector2i(kind * TILE_RESOLUTION, 0), kind <= 4)
	_pack_tile(original, packed, Vector2i(0, 0), Vector2i(TILE_RESOLUTION, TILE_RESOLUTION), true)
	# Ladder bits: 1 = exposed top, 2 = exposed bottom. Barrier bits:
	# 1 = exposed left, 2 = exposed right. Zero always means a joining segment.
	for variant: int in range(4):
		packed.blit_rect(_ladder_tile(variant), Rect2i(0, 0, TILE_RESOLUTION, TILE_RESOLUTION), Vector2i(6, variant) * TILE_RESOLUTION)
		packed.blit_rect(_barrier_tile(variant), Rect2i(0, 0, TILE_RESOLUTION, TILE_RESOLUTION), Vector2i(7, variant) * TILE_RESOLUTION)
	var stone_grain: Image = packed.get_region(Rect2i(2 * TILE_RESOLUTION, 0, TILE_RESOLUTION, TILE_RESOLUTION))
	packed.blit_rect(_fort_stone_tile(false, stone_grain), Rect2i(0, 0, TILE_RESOLUTION, TILE_RESOLUTION), Vector2i(2, 1) * TILE_RESOLUTION)
	packed.blit_rect(_fort_stone_tile(true, stone_grain), Rect2i(0, 0, TILE_RESOLUTION, TILE_RESOLUTION), Vector2i(2, 2) * TILE_RESOLUTION)
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = ImageTexture.create_from_image(packed)
	atlas.texture_region_size = Vector2i(TILE_RESOLUTION, TILE_RESOLUTION)
	for kind: int in range(1, 8):
		atlas.create_tile(Vector2i(kind, 0))
	atlas.create_tile(Vector2i(1, 1))
	for variant: int in range(1, 4):
		atlas.create_tile(Vector2i(6, variant))
		atlas.create_tile(Vector2i(7, variant))
	atlas.create_tile(Vector2i(2, 1))
	atlas.create_tile(Vector2i(2, 2))
	var result: TileSet = TileSet.new()
	result.tile_size = Vector2i(TILE_RESOLUTION, TILE_RESOLUTION)
	result.add_source(atlas, 0)
	return result


func _ladder_tile(variant: int) -> Image:
	var image: Image = Image.create(TILE_RESOLUTION, TILE_RESOLUTION, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	# Two rungs per cell retain an even 32 px rhythm across tile boundaries.
	for y: int in [12, 44]:
		image.fill_rect(Rect2i(20, y + 1, 24, 8), Color("49321f"))
		image.fill_rect(Rect2i(20, y, 24, 6), Color("a7753f"))
		image.fill_rect(Rect2i(21, y, 22, 2), Color("d0a366"))
		image.fill_rect(Rect2i(25, y + 4, 11, 1), Color("81552e"))
	for x: int in [16, 41]:
		_timber_plank(image, Rect2i(x, 0, 7, 64), x)
		for y: int in [12, 44]:
			# Rope collars hold the rung to the rail; the open space stays clear.
			for coil: int in range(3):
				image.fill_rect(Rect2i(x - 1, y - 1 + coil * 3, 9, 2), Color("6e512d"))
				image.fill_rect(Rect2i(x, y - 1 + coil * 3, 7, 1), Color("c7a76a"))
		if variant & 1:
			image.fill_rect(Rect2i(x + 1, 0, 5, 2), Color("d1a16a"))
			image.fill_rect(Rect2i(x, 0, 1, 3), Color("674429"))
		if variant & 2:
			image.fill_rect(Rect2i(x, 61, 7, 3), Color("654229"))
			image.fill_rect(Rect2i(x + 1, 61, 5, 1), Color("aa7745"))
	return image


func _barrier_tile(variant: int) -> Image:
	var image: Image = Image.create(TILE_RESOLUTION, TILE_RESOLUTION, false, Image.FORMAT_RGBA8)
	image.fill(Color("68452b"))
	# Four solid boards fill the same volume as their gameplay collision.
	for board: int in range(4):
		_timber_plank(image, Rect2i(board * 16, 0, 16, 64), board * 11 + 3)
	# Low contrast timber braces read as an X rather than a pile of stakes.
	_pixel_beam(image, Vector2i(7, 16), Vector2i(56, 47), 9, Color("49321f"))
	_pixel_beam(image, Vector2i(7, 14), Vector2i(56, 45), 6, Color("aa7540"))
	_pixel_beam(image, Vector2i(7, 13), Vector2i(56, 44), 2, Color("c18c50"))
	_pixel_beam(image, Vector2i(7, 47), Vector2i(56, 16), 9, Color("49321f"))
	_pixel_beam(image, Vector2i(7, 45), Vector2i(56, 14), 6, Color("a16d3b"))
	_pixel_beam(image, Vector2i(7, 44), Vector2i(56, 13), 2, Color("bd884d"))
	# Patinated iron straps continue across every horizontal neighbour.
	for y: int in [8, 50]:
		image.fill_rect(Rect2i(0, y + 1, 64, 7), Color("332e24"))
		image.fill_rect(Rect2i(0, y, 64, 6), Color("58645a"))
		image.fill_rect(Rect2i(0, y, 64, 1), Color("879080"))
		image.fill_rect(Rect2i(0, y + 5, 64, 1), Color("3b453d"))
		for x: int in [7, 23, 40, 56]:
			_rivet(image, Vector2i(x, y + 2))
	if variant & 1:
		_barrier_end(image, 0)
	if variant & 2:
		_barrier_end(image, 57)
	return image


func _timber_plank(image: Image, rect: Rect2i, seed_value: int) -> void:
	# The rails deliberately have no top/bottom stroke: a ladder can continue
	# through the boundary without a repeated dark cap every sixteen world px.
	image.fill_rect(rect, Color("986337"))
	image.fill_rect(Rect2i(rect.position.x, rect.position.y, 1, rect.size.y), Color("503720"))
	image.fill_rect(Rect2i(rect.position.x + 1, rect.position.y, 2, rect.size.y), Color("ba854a"))
	image.fill_rect(Rect2i(rect.end.x - 2, rect.position.y, 2, rect.size.y), Color("6c472a"))
	for index: int in range(7):
		var x: int = rect.position.x + 3 + (index * 7 + seed_value) % maxi(1, rect.size.x - 5)
		var y: int = 3 + (index * 17 + seed_value * 3) % 47
		var length: int = mini(5 + (index * 3 + seed_value) % 11, rect.end.y - y - 2)
		image.fill_rect(Rect2i(x, y, 1, length), Color("7b502c"))
		if rect.size.x > 10:
			image.fill_rect(Rect2i(maxi(rect.position.x + 2, x - 2), y + 2, 1, maxi(1, length - 3)), Color("ae793f"))
	if rect.size.x > 10:
		var knot: Vector2i = Vector2i(rect.position.x + 7, 21 + seed_value % 21)
		image.fill_rect(Rect2i(knot - Vector2i(2, 0), Vector2i(5, 2)), Color("68462b"))
		image.fill_rect(Rect2i(knot - Vector2i(1, 1), Vector2i(3, 4)), Color("80552f"))
		image.set_pixelv(knot, Color("513a25"))


func _pixel_beam(image: Image, start: Vector2i, finish: Vector2i, thickness: int, color: Color) -> void:
	var steps: int = maxi(absi(finish.x - start.x), absi(finish.y - start.y))
	for step: int in range(steps + 1):
		var point: Vector2i = Vector2i(Vector2(start).lerp(Vector2(finish), float(step) / maxi(1, steps)).round())
		image.fill_rect(Rect2i(point - Vector2i.ONE * (thickness / 2), Vector2i.ONE * thickness), color)


func _barrier_end(image: Image, x: int) -> void:
	_timber_plank(image, Rect2i(x, 0, 7, 64), x + 5)
	image.fill_rect(Rect2i(x, 0, 7, 2), Color("c29359"))
	image.fill_rect(Rect2i(x, 62, 7, 2), Color("49321f"))
	for y: int in [10, 52]:
		image.fill_rect(Rect2i(x, y - 2, 7, 7), Color("465348"))
		_rivet(image, Vector2i(x + 3, y))


func _rivet(image: Image, center: Vector2i) -> void:
	image.fill_rect(Rect2i(center - Vector2i.ONE, Vector2i(3, 3)), Color("34372e"))
	image.fill_rect(Rect2i(center - Vector2i.ONE, Vector2i(2, 2)), Color("bba772"))
	image.set_pixelv(center - Vector2i.ONE, Color("e1ce9b"))


func _fort_stone_tile(coping: bool, grain: Image) -> Image:
	var image: Image = Image.create(TILE_RESOLUTION, TILE_RESOLUTION, false, Image.FORMAT_RGBA8)
	image.fill(Color("625f50"))
	# Two broad limestone courses, staggered like load-bearing masonry. Mortar
	# is opaque and reaches tile edges, so a tower has no isolated-block padding.
	var shades: Array[Color] = [Color("b9ad90"), Color("b2a68b"), Color("c1b497")]
	for row: int in range(2):
		for block: int in range(3):
			var x: int = block * 32 - (16 if row == 1 else 0)
			var rect: Rect2i = Rect2i(x + 1, row * 32 + 1, 30, 30)
			var shade: Color = shades[(block + row) % shades.size()]
			image.fill_rect(rect, shade)
			image.fill_rect(Rect2i(rect.position, Vector2i(rect.size.x, 2)), shade.lightened(0.14))
			image.fill_rect(Rect2i(rect.position, Vector2i(2, rect.size.y)), shade.lightened(0.07))
			image.fill_rect(Rect2i(rect.position.x, rect.end.y - 3, rect.size.x, 3), shade.darkened(0.22))
			image.fill_rect(Rect2i(rect.end.x - 2, rect.position.y + 2, 2, rect.size.y - 2), shade.darkened(0.15))
			for chip: int in range(5):
				var chip_x: int = x + 5 + (chip * 7 + row * 5) % 21
				var chip_y: int = row * 32 + 6 + (chip * 11 + block * 3) % 18
				image.fill_rect(Rect2i(chip_x, chip_y, 3 + chip % 3, 2), shade.lightened(0.055) if chip % 2 == 0 else shade.darkened(0.055))
	if coping:
		image.fill_rect(Rect2i(0, 0, 64, 14), Color("a4977d"))
		image.fill_rect(Rect2i(0, 0, 64, 2), Color("ded0ad"))
		image.fill_rect(Rect2i(0, 2, 64, 2), Color("c6b898"))
		image.fill_rect(Rect2i(0, 11, 64, 3), Color("736d5b"))
		for x: int in [0, 32]:
			image.fill_rect(Rect2i(x, 2, 2, 9), Color("8c826b"))
	# Carry the same limestone grain as the ground into the authored masonry.
	# Broad courses remain readable, while surfaces avoid a flat pasted look.
	for y: int in range(14 if coping else 0, TILE_RESOLUTION):
		for x: int in range(TILE_RESOLUTION):
			var sample: Color = grain.get_pixel(x, y)
			var variation: float = (sample.r * 0.3 + sample.g * 0.6 + sample.b * 0.1 - 0.62) * 0.32
			var color: Color = image.get_pixel(x, y)
			image.set_pixel(x, y, color.lightened(variation) if variation > 0 else color.darkened(-variation))
	return image

func _pack_tile(original: Image, packed: Image, frame: Vector2i, destination: Vector2i, solid: bool) -> void:
	var source_rect: Rect2i = Rect2i(_region(frame))
	if solid:
		# Crop isolated-art padding and rounded corners from material tiles.
		var inset: int = floori(cell_size.x * 0.055)
		source_rect = source_rect.grow(-inset)
	var tile: Image = original.get_region(source_rect)
	tile.resize(TILE_RESOLUTION, TILE_RESOLUTION, Image.INTERPOLATE_NEAREST)
	if solid:
		var base: Color = Color("785032")
		if frame == Vector2i(2, 0):
			base = Color("b9aa7d")
		elif frame == Vector2i(3, 0):
			base = Color("3e4b48")
		packed.fill_rect(Rect2i(destination, Vector2i(TILE_RESOLUTION, TILE_RESOLUTION)), base)
		packed.blend_rect(tile, Rect2i(0, 0, TILE_RESOLUTION, TILE_RESOLUTION), destination)
	else:
		packed.blit_rect(tile, Rect2i(0, 0, TILE_RESOLUTION, TILE_RESOLUTION), destination)

func _region(frame: Vector2i) -> Rect2:
	var start: Vector2 = (Vector2(frame) * cell_size).floor()
	var end: Vector2 = (Vector2(frame + Vector2i.ONE) * cell_size).floor()
	return Rect2(start, end - start)

func draw_prop(canvas: CanvasItem, frame: Vector2i, destination: Rect2, tint: Color = Color.WHITE) -> void:
	if texture != null:
		canvas.draw_texture_rect_region(texture, destination, _region(frame), tint)

func draw_wheel(canvas: CanvasItem, center: Vector2, radius: float, angle: float) -> void:
	if texture == null:
		return
	canvas.draw_set_transform(center.round(), angle, Vector2.ONE)
	canvas.draw_texture_rect_region(texture, Rect2(Vector2(-radius, -radius), Vector2.ONE * radius * 2.0), _region(Vector2i(1, 2)))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
