class_name KFUIRoot
extends CanvasLayer
## Pixel UI drawn at the same integer scale as the world, above it.

var root: Control
var hud: KFHud
var hotbar: KFHotbar
var touch: KFTouchControls
var ui_scale: int = 3


func setup(pixel_view: KFPixelViewport, terrain_texture: Texture2D, touch_enabled: bool) -> void:
	layer = 10
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	hud = KFHud.new()
	root.add_child(hud)
	hotbar = KFHotbar.new()
	hotbar.terrain_texture = terrain_texture
	root.add_child(hotbar)
	touch = KFTouchControls.new()
	touch.pixel_view = pixel_view
	touch.terrain_texture = terrain_texture
	touch.visible = touch_enabled
	root.add_child(touch)
	pixel_view.scale_changed.connect(_on_scale_changed)
	_on_scale_changed(pixel_view.pixel_scale)


func sync(player: KFPlayerSim) -> void:
	hud.player = player
	hotbar.player = player
	touch.router.slot_count = player.hotbar.size()
	touch.item = player.current_item()
	hotbar.queue_redraw()
	touch.queue_redraw()


func _on_scale_changed(pixel_scale: int) -> void:
	ui_scale = pixel_scale
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var ui_size: Vector2 = (screen / float(ui_scale)).floor()
	root.scale = Vector2(ui_scale, ui_scale)
	root.size = ui_size
	for child: Control in [hud, hotbar, touch]:
		child.position = Vector2.ZERO
		child.size = ui_size
	touch.router.ui_size = ui_size
