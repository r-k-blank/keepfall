class_name KFHud
extends Control
## Resources in the top-left corner, frame time in the top-right (debug).

const UI_DIR: String = "res://game/assets/generated/ui/"
const TEXT: Color = Color(0.98, 0.96, 0.9)

var player: KFPlayerSim
var show_fps: bool = true
var _icons: Array[Texture2D] = []
var _keys: PackedStringArray = ["wood", "stone", "gold"]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key: String in _keys:
		_icons.append(load(UI_DIR + "icon_%s.png" % key))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var x: float = 5.0
	for i: int in _keys.size():
		var icon: Texture2D = _icons[i]
		draw_texture(icon, Vector2(x, 4))
		var value: String = str(int(player.inventory.get(_keys[i], 0)))
		KFPixelText.draw(self, value, Vector2(x + icon.get_width() + 2, 6), TEXT)
		x += icon.get_width() + 6 + KFPixelText.width(value) + 4
	if show_fps:
		var fps: String = "%d FPS" % Engine.get_frames_per_second()
		KFPixelText.draw(self, fps, Vector2(size.x - KFPixelText.width(fps) - 5, 5), Color(0.75, 0.9, 0.75))
