class_name KFHotbar
extends Control
## Item slots along the bottom edge. Only the slot rectangles accept clicks,
## so the rest of the screen stays free for the world. Hidden for classes with
## a single item.

signal slot_pressed(index: int)

const SLOT: float = 20.0
const GAP: float = 2.0
const UI_DIR: String = "res://game/assets/generated/ui/"
const BLUEPRINT_ICONS: PackedStringArray = ["icon_bp_tower", "icon_bp_gate", "icon_bp_wall"]

var player: KFPlayerSim
var terrain_texture: Texture2D
var _slot: Texture2D
var _slot_selected: Texture2D
var _icons: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_slot = load(UI_DIR + "slot.png")
	_slot_selected = load(UI_DIR + "slot_selected.png")
	for key: String in ["icon_pick", "icon_sword", "icon_bow", "icon_bomb", "icon_bp_tower", "icon_bp_gate", "icon_bp_wall"]:
		_icons[key] = load(UI_DIR + key + ".png")


static func slot_rects(ui_size: Vector2, count: int) -> Array[Rect2]:
	var total: float = count * SLOT + (count - 1) * GAP
	var x0: float = floorf((ui_size.x - total) * 0.5)
	var y: float = ui_size.y - SLOT - 3.0
	var rects: Array[Rect2] = []
	for i: int in count:
		rects.append(Rect2(x0 + i * (SLOT + GAP), y, SLOT, SLOT))
	return rects


func shown() -> bool:
	return player != null and player.alive and player.hotbar.size() > 1 and visible


func slot_at(point: Vector2) -> int:
	if not shown():
		return -1
	var rects: Array[Rect2] = slot_rects(size, player.hotbar.size())
	for i: int in rects.size():
		if rects[i].has_point(point):
			return i
	return -1


func _has_point(point: Vector2) -> bool:
	return slot_at(point) >= 0


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		var index: int = slot_at(button.position)
		if index >= 0:
			slot_pressed.emit(index)
			accept_event()


func _draw() -> void:
	if not shown():
		return
	var rects: Array[Rect2] = slot_rects(size, player.hotbar.size())
	for i: int in rects.size():
		var r: Rect2 = rects[i]
		var item: int = player.hotbar[i]
		draw_texture(_slot_selected if i == player.selected else _slot, r.position)
		draw_item_icon(self, item, r.get_center(), terrain_texture, _icons)
		KFPixelText.draw(self, str(i + 1), r.position + Vector2(2, 2), Color(0.85, 0.8, 0.7, 0.9))
		var affordable: bool = true
		if KFItems.is_block(item):
			affordable = player.can_afford(KFBlocks.cost(item))
		elif KFItems.is_blueprint(item):
			affordable = player.can_afford(KFBlueprints.cost(KFItems.blueprint_index(item), player.team))
		elif item == KFItems.BOMB:
			affordable = player.bombs > 0
			KFPixelText.draw(self, str(player.bombs), r.end - Vector2(5, 7), Color(1, 1, 1))
		if not affordable:
			draw_rect(Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4)), Color(0.1, 0.05, 0.1, 0.55))


static func draw_item_icon(canvas: CanvasItem, item: int, center: Vector2, terrain: Texture2D, icons: Dictionary) -> void:
	var key: String = ""
	match item:
		KFItems.PICKAXE:
			key = "icon_pick"
		KFItems.SWORD:
			key = "icon_sword"
		KFItems.BOW:
			key = "icon_bow"
		KFItems.BOMB:
			key = "icon_bomb"
	if KFItems.is_blueprint(item):
		key = BLUEPRINT_ICONS[KFItems.blueprint_index(item)]
	if key != "":
		var tex: Texture2D = icons[key]
		canvas.draw_texture(tex, (center - tex.get_size() * 0.5).round())
		return
	if not KFItems.is_block(item) or KFBlocks.ATLAS_ROW[item] < 0:
		return
	var t: float = KFBlocks.TILE
	var src: Rect2 = Rect2(15 * t, KFBlocks.ATLAS_ROW[item] * KFBlocks.ATLAS_VARIANTS * t, t, t)
	canvas.draw_texture_rect_region(terrain, Rect2((center - Vector2(t, t) * 0.5).round(), Vector2(t, t)), src)
