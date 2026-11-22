class_name KFHotbar
extends Control
## Item slots along the bottom edge, eight per page. Only the slot rectangles
## (and the page button) accept clicks, so the rest of the screen stays free
## for the world. Hidden for classes with a single item. The name and price of
## a newly selected item show above the bar for a moment.

signal slot_pressed(index: int)
signal page_pressed

const SLOT: float = 20.0
const GAP: float = 2.0
const PAGE: int = 8
const PAGE_W: float = 13.0
const LABEL_TIME: float = 2.2
const UI_DIR: String = "res://game/assets/generated/ui/"
const BLUEPRINT_ICONS: PackedStringArray = ["icon_bp_tower", "icon_bp_gate", "icon_bp_wall"]
const MACHINE_ICONS: PackedStringArray = ["icon_catapult", "icon_ballista", "icon_ram"]
const BLOCK_LABELS: Dictionary = {
	KFBlocks.WOOD_BLOCK: "WOOD WALL", KFBlocks.STONE_BLOCK: "STONE WALL", KFBlocks.PLATFORM: "PLATFORM",
	KFBlocks.LADDER: "LADDER", KFBlocks.DOOR_RED: "TEAM DOOR", KFBlocks.DOOR_BLUE: "TEAM DOOR",
	KFBlocks.IRON_BLOCK: "IRON WALL", KFBlocks.SPIKES_RED: "SPIKES", KFBlocks.SPIKES_BLUE: "SPIKES",
	KFBlocks.TORCH: "TORCH", KFBlocks.KEG: "POWDER KEG",
}

var player: KFPlayerSim
var terrain_texture: Texture2D
## Page shown; kept in the touch router so touch and mouse agree.
var page: int = 0
var _slot: Texture2D
var _slot_selected: Texture2D
var _icons: Dictionary = {}
var _last_item: int = 0
var _label_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_slot = load(UI_DIR + "slot.png")
	_slot_selected = load(UI_DIR + "slot_selected.png")
	for key: String in ["icon_pick", "icon_sword", "icon_bow", "icon_bomb", "icon_bp_tower", "icon_bp_gate", "icon_bp_wall",
			"icon_catapult", "icon_ballista", "icon_ram"]:
		_icons[key] = load(UI_DIR + key + ".png")


static func page_count(items: int) -> int:
	return maxi(1, ceili(float(items) / PAGE))


## Slots on a page.
static func slots_on(items: int, on_page: int) -> int:
	return clampi(items - on_page * PAGE, 0, PAGE)


static func slot_rects(ui_size: Vector2, count: int) -> Array[Rect2]:
	var total: float = count * SLOT + (count - 1) * GAP
	var x0: float = floorf((ui_size.x - total) * 0.5)
	var y: float = ui_size.y - SLOT - 3.0
	var rects: Array[Rect2] = []
	for i: int in count:
		rects.append(Rect2(x0 + i * (SLOT + GAP), y, SLOT, SLOT))
	return rects


## Button that flips to the next page, right of the last slot.
static func page_rect(ui_size: Vector2, count: int) -> Rect2:
	var rects: Array[Rect2] = slot_rects(ui_size, count)
	var last: Rect2 = rects[-1] if not rects.is_empty() else Rect2(ui_size.x * 0.5, ui_size.y - SLOT - 3.0, 0, SLOT)
	return Rect2(last.end.x + 3.0, last.position.y + 2.0, PAGE_W, SLOT - 4.0)


func shown() -> bool:
	return player != null and player.alive and player.hotbar.size() > 1 and visible and player.machine < 0


func slot_at(point: Vector2) -> int:
	if not shown():
		return -1
	var rects: Array[Rect2] = slot_rects(size, slots_on(player.hotbar.size(), page))
	for i: int in rects.size():
		if rects[i].has_point(point):
			return page * PAGE + i
	return -1


func _on_page_button(point: Vector2) -> bool:
	return shown() and player.hotbar.size() > PAGE and page_rect(size, slots_on(player.hotbar.size(), page)).has_point(point)


func _has_point(point: Vector2) -> bool:
	return slot_at(point) >= 0 or _on_page_button(point)


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		var index: int = slot_at(button.position)
		if index >= 0:
			slot_pressed.emit(index)
			accept_event()
		elif _on_page_button(button.position):
			page_pressed.emit()
			accept_event()


func _process(delta: float) -> void:
	_label_time = maxf(0.0, _label_time - delta)
	if player != null and player.current_item() != _last_item:
		_last_item = player.current_item()
		_label_time = LABEL_TIME


static func item_label(item: int) -> String:
	if KFItems.is_machine(item):
		return KFMachine.LABELS[KFItems.machine_kind(item)]
	if KFItems.is_blueprint(item):
		return "PLAN: " + KFBlueprints.NAMES[KFItems.blueprint_index(item)]
	match item:
		KFItems.PICKAXE:
			return "PICKAXE"
		KFItems.SWORD:
			return "SWORD"
		KFItems.BOW:
			return "BOW"
		KFItems.BOMB:
			return "BOMB"
	return String(BLOCK_LABELS.get(item, ""))


static func item_cost(item: int, team: int) -> Dictionary:
	if KFItems.is_machine(item):
		return KFMachine.COSTS[KFItems.machine_kind(item)]
	if KFItems.is_blueprint(item):
		return KFBlueprints.cost(KFItems.blueprint_index(item), team)
	if KFItems.is_block(item):
		return KFBlocks.cost(item)
	return {}


func _draw() -> void:
	if not shown():
		return
	var count: int = slots_on(player.hotbar.size(), page)
	var rects: Array[Rect2] = slot_rects(size, count)
	for i: int in rects.size():
		var r: Rect2 = rects[i]
		var index: int = page * PAGE + i
		var item: int = player.hotbar[index]
		draw_texture(_slot_selected if index == player.selected else _slot, r.position)
		draw_item_icon(self, item, r.get_center(), terrain_texture, _icons)
		KFPixelText.draw(self, str(i + 1), r.position + Vector2(2, 2), Color(0.85, 0.8, 0.7, 0.9))
		var affordable: bool = player.can_afford(item_cost(item, player.team))
		if item == KFItems.BOMB:
			affordable = player.bombs > 0
			KFPixelText.draw(self, str(player.bombs), r.end - Vector2(5, 7), Color(1, 1, 1))
		if not affordable:
			draw_rect(Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4)), Color(0.1, 0.05, 0.1, 0.55))
	if player.hotbar.size() > PAGE:
		var pr: Rect2 = page_rect(size, count)
		KFUISkin.frame(self, "btn", pr)
		var mid: Vector2 = pr.get_center().round()
		for k: int in page_count(player.hotbar.size()):
			var on: bool = k == page
			draw_rect(Rect2(mid.x - 1.0, mid.y - 5.0 + k * 6.0, 3, 3), Color(1.0, 0.84, 0.37) if on else Color(0.55, 0.5, 0.52))
	if _label_time > 0.0:
		_draw_label(clampf(_label_time * 2.0, 0.0, 1.0))


func _draw_label(alpha: float) -> void:
	var text: String = item_label(_last_item)
	if text == "":
		return
	var cost: Dictionary = item_cost(_last_item, player.team)
	var parts: Array = []
	for key: String in cost:
		parts.append([key, "%d %s" % [int(cost[key]), key.to_upper()]])
	var w: float = KFPixelText.width_big(text)
	for part: Array in parts:
		w += KFPixelText.width(String(part[1])) + 6.0
	var box: Rect2 = Rect2(roundf(size.x * 0.5 - w * 0.5 - 6.0), size.y - SLOT - 19.0, w + 12.0, 13.0)
	KFUISkin.plate(self, box, 0.9 * alpha)
	var x: float = box.position.x + 6.0
	KFPixelText.draw_big(self, text, Vector2(x, box.position.y + 3.0), Color(0.98, 0.96, 0.9, alpha))
	x += KFPixelText.width_big(text) + 6.0
	for part: Array in parts:
		var enough: bool = player.supply(String(part[0])) >= int(cost[part[0]])
		var c: Color = KFFloaters.SUPPLY_COLORS.get(part[0], Color.WHITE) if enough else Color(0.95, 0.4, 0.36)
		KFPixelText.draw(self, String(part[1]), Vector2(x, box.position.y + 4.0), Color(c, alpha))
		x += KFPixelText.width(String(part[1])) + 6.0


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
	elif KFItems.is_machine(item):
		key = MACHINE_ICONS[KFItems.machine_kind(item)]
	if key != "":
		var tex: Texture2D = icons[key]
		canvas.draw_texture(tex, (center - tex.get_size() * 0.5).round())
		return
	if not KFItems.is_block(item) or KFBlocks.ATLAS_ROW[item] < 0:
		return
	var t: float = KFBlocks.TILE
	var src: Rect2 = Rect2(15 * t, KFBlocks.ATLAS_ROW[item] * KFBlocks.ATLAS_VARIANTS * t, t, t)
	canvas.draw_texture_rect_region(terrain, Rect2((center - Vector2(t, t) * 0.5).round(), Vector2(t, t)), src)
