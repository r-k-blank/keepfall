extends Node2D
## One illustrated panorama and a few inexpensive parallax silhouettes.
## Background animation is capped at ten redraws per second on every device.

const PANORAMA_PATH: String = "res://game/assets/valley-backdrop-v2.png"
var camera_x: float = 0.0
var ambient_animation: bool = true
var _panorama: Texture2D
var _clock: float = 0.0
var _time: float = 0.0
var _camera_dirty: bool = true
var _last_size: Vector2 = Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(PANORAMA_PATH):
		_panorama = load(PANORAMA_PATH) as Texture2D
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	if _clock < 0.1:
		return
	_time += _clock
	_clock = fmod(_clock, 0.1)
	var viewport_size: Vector2 = get_viewport_rect().size
	if _camera_dirty or viewport_size != _last_size or ambient_animation:
		_camera_dirty = false
		_last_size = viewport_size
		queue_redraw()


func update_camera(value: float) -> void:
	var snapped: float = floorf(value * 0.5) * 2.0
	if absf(camera_x - snapped) >= 2.0:
		camera_x = snapped
		_camera_dirty = true


func _draw() -> void:
	var size: Vector2 = get_viewport_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return
	if _panorama != null:
		_draw_panorama(size)
	else:
		_draw_fallback(size)
	_draw_forest_edge(size)
	_draw_birds(size)


func _draw_panorama(size: Vector2) -> void:
	var source_size: Vector2 = _panorama.get_size()
	# Overscan permits parallax without repeating castles or exposing seams.
	var scale_factor: float = maxf(size.x / source_size.x, size.y / source_size.y) * 1.1
	var destination_size: Vector2 = source_size * scale_factor
	var margin: float = maxf(0.0, (destination_size.x - size.x) * 0.5)
	var drift: float = clampf((camera_x - 1120.0) * 0.045, -margin, margin)
	var position: Vector2 = Vector2((size.x - destination_size.x) * 0.5 - drift, (size.y - destination_size.y) * 0.45).floor()
	draw_texture_rect(_panorama, Rect2(position, destination_size.ceil()), false)
	for band: int in range(4):
		draw_rect(Rect2(0, size.y * (0.54 + band * 0.055), size.x, size.y * 0.06 + 1), Color(0.78, 0.81, 0.68, 0.018 + band * 0.009))


func _draw_fallback(size: Vector2) -> void:
	for band: int in range(20):
		var color: Color = Color("8fb8ad").lerp(Color("edd4a2"), float(band) / 19.0)
		draw_rect(Rect2(0, floorf(band * size.y / 20.0), size.x, ceilf(size.y / 20.0) + 1), color)
	var sun: Vector2 = Vector2(size.x * 0.73, size.y * 0.27)
	draw_circle(sun, 47, Color(0.97, 0.86, 0.61, 0.09))
	draw_circle(sun, 36, Color("f8dfa2"))
	for layer: int in range(3):
		var color: Color = [Color("a7b9a1"), Color("7f9d8b"), Color("477c73")][layer]
		var points: PackedVector2Array = PackedVector2Array([Vector2(-20, size.y)])
		var parallax: float = camera_x * (0.025 + layer * 0.035)
		for x: int in range(-20, int(size.x) + 41, 20):
			var phase: float = float(x) + parallax
			var ridge: float = sin(phase * 0.006 + layer * 0.9) * 48 + sin(phase * 0.013 + layer) * 18
			points.append(Vector2(x, floorf((size.y * (0.45 + layer * 0.115) + ridge) / 3.0) * 3.0))
		points.append(Vector2(size.x + 40, size.y))
		draw_colored_polygon(points, color)
	var castle: Vector2 = Vector2(size.x * 0.77 - camera_x * 0.018, size.y * 0.46)
	draw_rect(Rect2(castle + Vector2(-22, -42), Vector2(44, 45)), Color("829b8a"))
	draw_rect(Rect2(castle + Vector2(-29, -51), Vector2(14, 54)), Color("829b8a"))
	draw_rect(Rect2(castle + Vector2(15, -64), Vector2(14, 67)), Color("829b8a"))
	for index: int in range(4):
		draw_rect(Rect2(castle + Vector2(-23 + index * 13, -47), Vector2(7, 8)), Color("829b8a"))


func _draw_forest_edge(size: Vector2) -> void:
	# Small silhouettes are behind the playable terrain, never over the hero.
	var spacing: float = 156.0
	var offset: float = fposmod(camera_x * 0.14, spacing)
	var count: int = ceili(size.x / spacing) + 2
	for index: int in range(count):
		var x: float = index * spacing - offset - spacing * 0.3
		var variation: int = (index * 7 + floori(camera_x * 0.14 / spacing)) % 5
		var ground: float = size.y * 0.56 + variation * 8
		var height: float = 53.0 + variation * 9
		_draw_pine(Vector2(floorf(x), floorf(ground)), height)
		if index % 3 == 0:
			_draw_cypress(Vector2(floorf(x + 47), floorf(ground + 12)), height * 1.08)


func _draw_pine(base: Vector2, height: float) -> void:
	var color: Color = Color(0.2, 0.37, 0.34, 0.65)
	draw_rect(Rect2(base + Vector2(-2, -height * 0.7), Vector2(4, height * 0.7)), color)
	for tier: int in range(4):
		var top: float = base.y - height + tier * height * 0.18
		var width: float = height * (0.13 + tier * 0.043)
		var points: PackedVector2Array = PackedVector2Array([Vector2(base.x, top).floor(), Vector2(base.x + width, top + height * 0.39).floor(), Vector2(base.x - width, top + height * 0.39).floor()])
		draw_colored_polygon(points, color)


func _draw_cypress(base: Vector2, height: float) -> void:
	var width: float = height * 0.17
	var points: PackedVector2Array = PackedVector2Array([base + Vector2(0, -height), base + Vector2(width * 0.5, -height * 0.72), base + Vector2(width, -height * 0.28), base + Vector2(width * 0.6, -7), base + Vector2(-width * 0.6, -7), base + Vector2(-width, -height * 0.28), base + Vector2(-width * 0.5, -height * 0.72)])
	draw_colored_polygon(points, Color(0.25, 0.42, 0.36, 0.55))
	draw_rect(Rect2(base + Vector2(-1, -12), Vector2(2, 12)), Color(0.25, 0.42, 0.36, 0.55))


func _draw_birds(size: Vector2) -> void:
	for index: int in range(2):
		var x: float = fposmod(size.x * (0.28 + index * 0.08) + _time * (3 + index) - camera_x * 0.025, size.x + 50) - 25
		var y: float = size.y * (0.22 + index * 0.045) + sin(_time * 0.25 + index) * 4
		var tip: float = -3.0 if int(_time * 3 + index) % 4 < 2 else 1.0
		var center: Vector2 = Vector2(floorf(x), floorf(y))
		draw_line(center + Vector2(-4, tip), center, Color("61766d"), 1)
		draw_line(center, center + Vector2(4, tip), Color("61766d"), 1)
