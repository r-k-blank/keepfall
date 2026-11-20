class_name KFUIRoot
extends CanvasLayer
## Pixel UI drawn at the same integer scale as the world, above it.

var root: Control
var hud: KFHud
var hotbar: KFHotbar
var touch: KFTouchControls
var overlay: KFOverlay
var ui_scale: int = 3
var touch_enabled: bool = false


func setup(pixel_view: KFPixelViewport, terrain_texture: Texture2D, with_touch: bool) -> void:
	layer = 10
	touch_enabled = with_touch
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	hud = KFHud.new()
	hud.show_special = not with_touch
	root.add_child(hud)
	hotbar = KFHotbar.new()
	hotbar.terrain_texture = terrain_texture
	root.add_child(hotbar)
	touch = KFTouchControls.new()
	touch.pixel_view = pixel_view
	touch.terrain_texture = terrain_texture
	touch.visible = with_touch
	root.add_child(touch)
	overlay = KFOverlay.new()
	overlay.router = touch.router
	root.add_child(overlay)
	pixel_view.scale_changed.connect(_on_scale_changed)
	_on_scale_changed(pixel_view.pixel_scale)


## Points the UI at the player it shows (the human, or a bot when spectating).
func sync(player: KFPlayerSim, session: KFSession, gameplay: bool) -> void:
	hud.player = player
	hud.session = session
	var results: bool = overlay.screen == KFOverlay.Screen.RESULTS
	hud.visible = gameplay and not results
	hotbar.player = player
	hotbar.visible = gameplay and not results
	touch.player = player
	touch.gameplay_visible = gameplay and player.alive
	overlay.player = player
	overlay.session = session
	var r: KFTouchRouter = touch.router
	r.slot_count = player.hotbar.size()
	r.hotbar_visible = gameplay and player.hotbar.size() > 1
	r.has_secondary = gameplay
	r.has_special = gameplay
	hotbar.queue_redraw()


func _on_scale_changed(pixel_scale: int) -> void:
	ui_scale = pixel_scale
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var ui_size: Vector2 = (screen / float(ui_scale)).floor()
	root.scale = Vector2(ui_scale, ui_scale)
	root.size = ui_size
	for child: Control in [hud, hotbar, touch, overlay]:
		child.position = Vector2.ZERO
		child.size = ui_size
	touch.router.ui_size = ui_size
