class_name KFPixelViewport
extends SubViewportContainer
## Renders the world into a low-resolution SubViewport and scales it by an
## integer factor, so every art pixel is a crisp square on any phone.
## 720p phones get x3 (240 px tall world), 1080p x5 (216 px), 1440p x6 (240 px).

signal scale_changed(pixel_scale: int)

const TARGET_HEIGHT: float = 228.0

## Art pixels of world height to aim for; trailers zoom in with a smaller value.
var target_height: float = TARGET_HEIGHT

var viewport: SubViewport
var pixel_scale: int = 3


func _init() -> void:
	stretch = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.snap_2d_transforms_to_pixel = true
	viewport.snap_2d_vertices_to_pixel = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.handle_input_locally = false
	add_child(viewport)


func _ready() -> void:
	get_tree().root.size_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var screen: Vector2 = get_tree().root.get_visible_rect().size
	pixel_scale = clampi(roundi(screen.y / target_height), 1, 8)
	stretch_shrink = pixel_scale
	position = Vector2.ZERO
	size = screen
	scale_changed.emit(pixel_scale)


func screen_to_world(screen_pos: Vector2) -> Vector2:
	return viewport.get_canvas_transform().affine_inverse() * (screen_pos / float(pixel_scale))
