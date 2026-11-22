class_name KFFloaters
extends Node2D
## Short texts that rise from the world and fade: gathered supplies, damage
## dealt by the focused player.

const LIFE: float = 1.0
const MAX: int = 16
const SUPPLY_COLORS: Dictionary = {
	"wood": Color8(226, 170, 106), "stone": Color8(196, 200, 214), "gold": Color8(255, 215, 94),
	"coal": Color8(150, 150, 176), "iron": Color8(236, 190, 166),
}

var _items: Array[Dictionary] = []


func _ready() -> void:
	z_index = 40


func add(text: String, at: Vector2, color: Color) -> void:
	if _items.size() >= MAX:
		_items.pop_front()
	_items.append({"text": text, "pos": at, "t": 0.0, "color": color})


func _process(delta: float) -> void:
	var i: int = 0
	while i < _items.size():
		_items[i]["t"] = float(_items[i]["t"]) + delta
		if float(_items[i]["t"]) >= LIFE:
			_items.remove_at(i)
		else:
			i += 1
	queue_redraw()


func _draw() -> void:
	for item: Dictionary in _items:
		var t: float = float(item["t"])
		var rise: float = 14.0 * (1.0 - pow(1.0 - t / LIFE, 2.0))
		var at: Vector2 = (item["pos"] as Vector2) - Vector2(KFPixelText.width(String(item["text"])) * 0.5, rise)
		KFPixelText.draw(self, String(item["text"]), at.round(), Color(item["color"] as Color, clampf((LIFE - t) * 2.5, 0.0, 1.0)))
